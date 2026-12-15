import 'package:sweepfood/core/network/api_client.dart';
import 'package:sweepfood/core/network/api_paths.dart';
import 'package:sweepfood/core/utils/extensions/date_time_x.dart';
import 'package:sweepfood/core/utils/idempotency.dart';
import 'package:sweepfood/features/pantry/data/models/inventory_ledger_dto.dart';
import 'package:sweepfood/features/pantry/data/models/pantry_item_dto.dart';
import 'package:sweepfood/features/pantry/domain/entities/inventory_ledger.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item_draft.dart';
import 'package:sweepfood/features/pantry/domain/repositories/pantry_repository.dart';
import 'package:sweepfood/shared/domain/paginated.dart';
import 'package:sweepfood/shared/domain/storage_tier.dart';

/// Talks to `/inventory/batches`. Throws on failure — the repository catches
/// and maps. See `docs/api-contract.md` §10.
class PantryRemoteDataSource {
  PantryRemoteDataSource(this._api);

  final ApiClient _api;

  /// The backend has no `sort` param and only two meaningful statuses to
  /// query by (`ACTIVE`/`DEPLETED`) — [PantryItemStatus.expired] has no
  /// backend equivalent (expiry is a computed read-time property, not a
  /// stored status), so it falls back to `ACTIVE`.
  Future<Paginated<PantryItemDto>> list({
    StorageTier? tier,
    required PantryItemStatus status,
    required PantrySort sort,
    required int page,
  }) async {
    final json = await _api.get(
      ApiPaths.inventoryBatches,
      query: {
        'status': status == PantryItemStatus.used ? 'DEPLETED' : 'ACTIVE',
        if (tier != null) 'storage_mode': tier.backendWire,
        'page': page,
        'per_page': 100,
      },
    );
    final items = (json as Map<String, dynamic>)['items'] as List<dynamic>;
    final total = json['total'] as int?;
    final perPage = json['per_page'] as int? ?? 100;
    return Paginated(
      items: [for (final item in items) PantryItemDto.fromJson(item as Map<String, dynamic>)],
      page: page, total: total,
      nextPage: items.isNotEmpty && total != null && page * perPage < total ? page + 1 : null,
    );
  }

  Future<PantryItemDto> add(PantryItemDraft draft, {String? idempotencyKey}) async {
    final json = await _api.post(
      ApiPaths.inventoryBatches,
      body: draftToBody(draft),
      headers: {'Idempotency-Key': idempotencyKey ?? Idempotency.newKey()},
    );
    return PantryItemDto.fromJson(json as Map<String, dynamic>);
  }

  /// The backend has no bulk-create endpoint — each row is posted one at a
  /// time (sequentially, so a partial failure doesn't fan out into a burst of
  /// concurrent retries).
  Future<List<PantryItemDto>> addBatch(List<PantryItemDraft> drafts) async {
    final results = <PantryItemDto>[];
    for (final draft in drafts) {
      results.add(await add(draft));
    }
    return results;
  }

  /// Updates mutable metadata (`PATCH`), moves storage tier (`POST /move`),
  /// and applies any quantity delta through `POST /adjustments` so the server
  /// keeps a complete immutable ledger audit.
  Future<PantryItemDto> update(
    String id,
    PantryItemDraft draft, {
    double? previousQuantity,
  }) async {
    final metadataBody = <String, Object?>{
      if (draft.packedDate != null)
        'packaged_at': draft.packedDate!.toUtc().toIso8601String(),
      if (draft.expiryDate != null)
        'expires_at': draft.expiryDate!.normalizedExpiryDeadline
            .toUtc()
            .toIso8601String(),
      if (draft.priceVnd != null) 'unit_cost': draft.priceVnd,
    };
    Map<String, dynamic>? latestJson;
    if (metadataBody.isNotEmpty) {
      final res = await _api.patch(
        ApiPaths.inventoryBatch(id),
        body: {...metadataBody, 'reason': 'Cập nhật từ ứng dụng'},
        headers: _idempotencyHeaders(),
      );
      latestJson = res as Map<String, dynamic>;
    }
    final moved = await _api.post(
      ApiPaths.inventoryBatchMove(id),
      body: {
        'storage_mode': draft.storageTier.backendWire,
        'reason': 'Cập nhật từ ứng dụng',
      },
      headers: _idempotencyHeaders(),
    );
    latestJson = moved as Map<String, dynamic>;

    if (previousQuantity != null) {
      final delta = draft.quantity - previousQuantity;
      if (delta.abs() > 1e-6) {
        return adjustQuantity(
          id,
          delta: delta,
          reason: 'Người dùng chỉnh sửa số lượng',
        );
      }
    }
    return PantryItemDto.fromJson(latestJson);
  }

  Future<PantryItemDto> adjustQuantity(
    String id, {
    required double delta,
    String reason = 'Người dùng chỉnh sửa số lượng',
  }) async {
    final json = await _api.post(
      ApiPaths.inventoryBatchAdjustments(id),
      body: {
        'event_type': 'MANUAL_ADJUSTMENT',
        'quantity_delta': delta,
        'reason': reason,
      },
      headers: _idempotencyHeaders(),
    );
    return PantryItemDto.fromJson(json as Map<String, dynamic>);
  }

  Future<void> discard(String id) async {
    await _api.post(
      ApiPaths.inventoryBatchAdjustments(id),
      body: {'event_type': 'DISCARDED', 'reason': 'Người dùng bỏ lô thực phẩm'},
      headers: _idempotencyHeaders(),
    );
  }

  Future<void> delete(String id) => _api.delete(
    ApiPaths.inventoryBatch(id),
    headers: {
      'Idempotency-Key': Idempotency.newKey(),
      // HTTP header values must be ASCII — unlike JSON body fields, this
      // can't carry Vietnamese text (a non-ASCII header throws at the Dio
      // layer, surfacing as an unmapped UnknownFailure).
      'X-Reason': 'User deleted from inventory',
    },
  );

  Future<PantryItemDto> consume(String id, double quantityUsed) async {
    final json = await _api.post(
      ApiPaths.inventoryBatchConsume(id),
      body: {'quantity': quantityUsed, 'reason': 'Người dùng ghi nhận đã dùng'},
      headers: _idempotencyHeaders(),
    );
    return PantryItemDto.fromJson(json as Map<String, dynamic>);
  }

  /// `GET /inventory/ledger` — the immutable quantity-change history, newest
  /// first. Filter to one batch with [batchId]. `per_page` is capped at the
  /// backend's max (100).
  Future<InventoryLedgerListDto> ledger({
    String? batchId,
    LedgerEventType? eventType,
    int page = 1,
    int perPage = 30,
  }) async {
    final json = await _api.get(
      ApiPaths.inventoryLedger,
      query: {
        if (batchId != null) 'batch_id': batchId,
        if (eventType != null) 'event_type': eventType.wire,
        'page': page,
        'per_page': perPage,
      },
    );
    return InventoryLedgerListDto.fromJson(json as Map<String, dynamic>);
  }

  Map<String, String> _idempotencyHeaders() => {
    'Idempotency-Key': Idempotency.newKey(),
  };

  static Map<String, dynamic> draftToBody(PantryItemDraft d) => {
    if (d.ingredientId != null)
      'master_ingredient_id': d.ingredientId
    else
      'custom_name': d.name.trim(),
    if (d.mediaUrl != null) 'media_url': d.mediaUrl,
    'quantity': d.quantity,
    'unit': d.unit.inventoryWire,
    'storage_mode': d.storageTier.backendWire,
    if (d.packedDate != null)
      'packaged_at': d.packedDate!.toUtc().toIso8601String(),
    if (d.expiryDate != null)
      'expires_at': d.expiryDate!.normalizedExpiryDeadline
          .toUtc()
          .toIso8601String(),
    if (d.priceVnd != null) 'unit_cost': d.priceVnd,
  };
}
