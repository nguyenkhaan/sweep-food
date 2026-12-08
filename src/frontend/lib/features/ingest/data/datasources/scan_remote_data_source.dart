import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:sweepfood/core/config/app_constants.dart';
import 'package:sweepfood/core/network/api_client.dart';
import 'package:sweepfood/core/network/api_paths.dart';
import 'package:sweepfood/features/ingest/data/models/scan_job_dto.dart';
import 'package:sweepfood/features/ingest/domain/entities/scan_type.dart';

/// Uploads captured media to `/extractions/*` and returns the
/// normalized job. Throws on failure — the repository catches and maps.
class ScanRemoteDataSource {
  ScanRemoteDataSource(this._api);

  final ApiClient _api;

  Future<ScanJobDto> submit(
    ScanType type, {
    String? mediaPath,
    String? transcript,
  }) async {
    final json = await _api.postMultipart(
      type.endpoint,
      fields: {
        if (transcript != null && transcript.isNotEmpty)
          'transcript': transcript,
      },
      files: [
        if (mediaPath != null && mediaPath.isNotEmpty)
          (
            field: 'file',
            path: mediaPath,
            filename: null,
            contentType: _resolveContentType(type, mediaPath),
          ),
      ],
      receiveTimeout: AppConstants.aiUploadReceiveTimeout,
    );
    final payload = json as Map<String, dynamic>;
    if (type == ScanType.voice) {
      final recovered = await _recoverOmittedVoiceItems(payload);
      if (recovered != null) return recovered;
    }
    return ScanJobDto.fromJson(payload, fallbackType: type);
  }

  /// Resolves an explicit backend-accepted MIME type so uploads never fall
  /// back to `application/octet-stream` (which `/extractions/*` rejects with
  /// HTTP 422).
  String? _resolveContentType(ScanType type, String mediaPath) {
    if (type == ScanType.voice) return 'audio/wav';
    final lower = mediaPath.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
    return _sniffImageMimeType(mediaPath);
  }

  String? _sniffImageMimeType(String mediaPath) {
    if (kIsWeb) return null;
    try {
      final file = File(mediaPath);
      if (!file.existsSync()) return null;
      final raf = file.openSync();
      try {
        final header = raf.readSync(12);
        if (header.length >= 8 &&
            header[0] == 0x89 &&
            header[1] == 0x50 &&
            header[2] == 0x4E &&
            header[3] == 0x47) {
          return 'image/png';
        }
        if (header.length >= 3 &&
            header[0] == 0xFF &&
            header[1] == 0xD8 &&
            header[2] == 0xFF) {
          return 'image/jpeg';
        }
        if (header.length >= 12 &&
            header[0] == 0x52 &&
            header[1] == 0x49 &&
            header[2] == 0x46 &&
            header[3] == 0x46 &&
            header[8] == 0x57 &&
            header[9] == 0x45 &&
            header[10] == 0x42 &&
            header[11] == 0x50) {
          return 'image/webp';
        }
      } finally {
        raf.closeSync();
      }
    } on Object {
      // Fall back to Dio's default extension inference if the file cannot be read.
    }
    return null;
  }

  /// The current ASR envelope is backward-compatible and exposes only the
  /// first parsed item, with `ADDITIONAL_ITEMS_OMITTED` in warnings. Recover
  /// the omitted clauses through the existing text extraction endpoint so the
  /// review screen can still present every spoken ingredient.
  Future<ScanJobDto?> _recoverOmittedVoiceItems(
    Map<String, dynamic> payload,
  ) async {
    final warnings = (payload['warnings'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toSet();
    final transcript = payload['raw_text']?.toString().trim() ?? '';
    if (!warnings.contains('ADDITIONAL_ITEMS_OMITTED') || transcript.isEmpty) {
      return null;
    }

    final clauses = transcript
        .split(
          RegExp(
            r'\s*(?:,|;|\bvà\b|\bvới\b|\brồi\b|\bkèm\b|\bthêm\b)\s*',
            caseSensitive: false,
          ),
        )
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (clauses.length < 2) return null;

    final recovered = <ParsedItemDraftDto>[];
    for (final clause in clauses) {
      try {
        final response = await _api.post(
          ApiPaths.extractionText,
          body: {'text': clause},
        );
        final parsed = ScanJobDto.fromJson(
          response as Map<String, dynamic>,
          fallbackType: ScanType.voice,
        );
        if (parsed.item != null && parsed.item!.name.trim().isNotEmpty) {
          recovered.add(parsed.item!);
        } else {
          recovered.addAll(
            parsed.items.where((item) => item.name.trim().isNotEmpty),
          );
        }
      } on Object {
        // Keep the successful clauses. If none succeed, the caller falls back
        // to the original ASR response instead of failing the whole scan.
      }
    }
    if (recovered.isEmpty) return null;

    return ScanJobDto(
      jobId: payload['request_id']?.toString() ?? 'voice_recovered',
      type: ScanType.voice.wire,
      status: payload['status']?.toString() ?? 'PARTIAL',
      rawText: transcript,
      rawTranscript: transcript,
      fieldCount: recovered.length,
      items: recovered,
    );
  }

  Future<ScanJobDto> lookupBarcode(String barcode) async {
    final json = await _api.post(ApiPaths.extractionBarcode(barcode));
    return ScanJobDto.fromJson(
      json as Map<String, dynamic>,
      fallbackType: ScanType.label,
    );
  }
}
