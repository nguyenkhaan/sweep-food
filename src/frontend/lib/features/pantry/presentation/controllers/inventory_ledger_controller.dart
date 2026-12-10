import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:sweepfood/core/utils/result.dart';
import 'package:sweepfood/features/pantry/data/repositories/pantry_repository_impl.dart';
import 'package:sweepfood/features/pantry/domain/entities/inventory_ledger.dart';
import 'package:sweepfood/features/pantry/domain/entities/inventory_timeline.dart';
import 'package:sweepfood/shared/domain/paginated.dart';

part 'inventory_ledger_controller.g.dart';

/// K-04 — the inventory ledger (`GET /inventory/ledger`). Pass `batchId` to
/// scope it to one batch, or `null` for the whole pantry. Supports
/// incremental paging via [loadMore].
@riverpod
class InventoryLedgerController extends _$InventoryLedgerController {
  bool _paging = false;
  @override
  Future<Paginated<InventoryLedgerEntry>> build(String? batchId) async {
    final repo = ref.watch(pantryRepositoryProvider);
    final page = (await repo.ledger(batchId: batchId)).valueOrThrow;
    if (page.items.isEmpty) return page;
    return _completeDay(page, ledgerDay(page.items.first.createdAt));
  }

  Future<void> refresh() async {
    ref.invalidateSelf();
    await future;
  }

  Future<Paginated<InventoryLedgerEntry>> _completeDay(
    Paginated<InventoryLedgerEntry> page,
    DateTime day,
  ) async {
    final repo = ref.read(pantryRepositoryProvider);
    while (page.hasMore && ledgerDay(page.items.last.createdAt) == day) {
      final next = (await repo.ledger(
        batchId: batchId,
        page: page.nextPage!,
      )).valueOrThrow;
      page = page.append(next);
    }
    return page;
  }

  Future<void> loadMore() async {
    final current = state.asData?.value;
    if (_paging || current == null || !current.hasMore || current.items.isEmpty) {
      return;
    }
    _paging = true;
    try {
      final next = await _completeDay(
        current,
        ledgerDay(current.items.last.createdAt),
      );
      if (ref.mounted && identical(current, state.asData?.value)) {
        state = AsyncData(next);
      }
    } finally {
      _paging = false;
    }
  }
}
