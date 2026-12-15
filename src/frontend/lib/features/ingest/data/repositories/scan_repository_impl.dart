import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:sweepfood/core/media/ingredient_photo.dart';
import 'package:sweepfood/core/network/api_result.dart';
import 'package:sweepfood/core/network/network_providers.dart';
import 'package:sweepfood/core/utils/logger.dart';
import 'package:sweepfood/core/utils/result.dart';
import 'package:sweepfood/features/ingest/data/datasources/scan_remote_data_source.dart';
import 'package:sweepfood/features/ingest/domain/entities/scan_job.dart';
import 'package:sweepfood/features/ingest/domain/entities/scan_type.dart';
import 'package:sweepfood/features/ingest/domain/repositories/scan_repository.dart';

part 'scan_repository_impl.g.dart';

@Riverpod(keepAlive: true)
ScanRepository scanRepository(Ref ref) =>
    ScanRepositoryImpl(ScanRemoteDataSource(ref.watch(apiClientProvider)));

class ScanRepositoryImpl implements ScanRepository {
  ScanRepositoryImpl(this._remote);

  final ScanRemoteDataSource _remote;

  @override
  Future<Result<ScanJob>> scanLabel(String imagePath) =>
      _submit(ScanType.label, mediaPath: imagePath);

  @override
  Future<Result<ScanJob>> scanReceipt(String imagePath) =>
      _submit(ScanType.receipt, mediaPath: imagePath);

  @override
  Future<Result<ScanJob>> scanFridge(String imagePath) =>
      _submit(ScanType.fridge, mediaPath: imagePath);

  @override
  Future<Result<ScanJob>> scanVoice({String? audioPath, String? transcript}) =>
      _submit(ScanType.voice, mediaPath: audioPath, transcript: transcript);

  @override
  Future<Result<ScanJob>> lookupBarcode(String barcode) => runGuarded(() async {
    final dto = await _remote.lookupBarcode(barcode);
    return dto.toEntity();
  });

  Future<Result<ScanJob>> _submit(
    ScanType type, {
    String? mediaPath,
    String? transcript,
  }) => runGuarded(() async {
    final dto = await _remote.submit(
      type,
      mediaPath: mediaPath,
      transcript: transcript,
    );
    final job = dto.toEntity().copyWith(sourcePath: mediaPath);
    if (type != ScanType.fridge ||
        mediaPath == null ||
        !job.items.any((item) => item.boundingBox != null)) {
      return job;
    }
    try {
      final photos = await cropIngredients(mediaPath, [
        for (final item in job.items) item.boundingBox,
      ]);
      return job.copyWith(
        items: [
          for (final (index, item) in job.items.indexed)
            item.copyWith(mediaUrl: photos[index]),
        ],
      );
    } on Exception catch (error) {
      // An unreadable local image must not discard a successful server scan.
      log.w('Ingredient thumbnails unavailable: ${error.runtimeType}');
      return job;
    }
  });
}
