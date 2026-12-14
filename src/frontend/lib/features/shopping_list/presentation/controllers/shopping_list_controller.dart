import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:sweepfood/core/utils/result.dart';
import 'package:sweepfood/features/pantry/presentation/controllers/pantry_list_controller.dart';
import 'package:sweepfood/features/shopping_list/data/repositories/shopping_list_repository_impl.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/cart_target.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_list.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_list_item.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_plan_preview.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_purchase_draft.dart';

part 'shopping_list_controller.g.dart';

/// Current user's active shopping list and its mutations.
@riverpod
class ShoppingListController extends _$ShoppingListController {
  @override
  Future<ShoppingList?> build() async {
    final res = await ref.watch(shoppingListRepositoryProvider).current();
    final list = res.valueOrThrow;
    // A linked shopping list follows the current plan, including cooked/skipped dishes.
    // Fail visibly rather than presenting old quantities as current.
    if (list?.mealPlanId != null) {
      final refreshed = await ref
          .read(shoppingListRepositoryProvider)
          .generate(mealPlanId: list!.mealPlanId!);
      return refreshed.valueOrThrow;
    }
    return list;
  }

  ShoppingList? get _list => state.asData?.value;

  Future<void> refresh() async {
    ref.invalidateSelf();
    await future;
  }

  /// M-01's "Tạo danh sách mua sắm" button.
  Future<Result<ShoppingList>> generateFromWeek(
    String mealPlanId, {
    List<ShoppingMealSelection>? scope,
    bool updateScope = false,
  }) async {
    final keepAlive = ref.keepAlive();
    try {
      // Finish any initial automatic refresh before changing the cart's plan.
      try {
        await future;
      } catch (_) {
        // A failed read must not prevent an explicit retry by the user.
      }
      final res = await ref
          .read(shoppingListRepositoryProvider)
          .generate(
            mealPlanId: mealPlanId,
            scope: scope,
            updateScope: updateScope,
          );
      if (ref.mounted) res.fold((_) {}, (list) => state = AsyncData(list));
      return res;
    } finally {
      keepAlive.close();
    }
  }

  /// Checking an item requires [purchase] (the backend uses it to create the
  /// resulting inventory batch); un-checking must omit it. The caller decides
  /// which applies by checking `item.checked` before calling this.
  Future<bool> toggleChecked(
    String itemId, {
    ShoppingPurchaseDraft? purchase,
  }) async {
    final list = _list;
    if (list == null) return false;
    final item = list.items.firstWhere((i) => i.id == itemId);
    final next = !item.checked;
    state = AsyncData(
      list.copyWith(
        items: [
          for (final i in list.items)
            i.id == itemId ? i.copyWith(checked: next) : i,
        ],
      ),
    );
    final res = await ref
        .read(shoppingListRepositoryProvider)
        .setChecked(
          listId: list.id,
          itemId: itemId,
          checked: next,
          purchase: next ? purchase : null,
        );
    return res.fold(
      (f) {
        ref.invalidateSelf();
        return false;
      },
      (_) {
        if (next) {
          ref.invalidate(pantryListControllerProvider);
        }
        return true;
      },
    );
  }

  Future<void> addManualItem(
    ShoppingListItemDraft draft, {
    String? idempotencyKey,
  }) async {
    final list = _list;
    if (list == null) throw StateError('No active shopping list');
    final res = await ref
        .read(shoppingListRepositoryProvider)
        .addItem(listId: list.id, draft: draft, idempotencyKey: idempotencyKey);
    if (!ref.mounted) return;
    res.fold((failure) => throw failure, (item) {
      final current = _list;
      if (current == null || current.id != list.id) return;
      if (!current.items.any((i) => i.id == item.id)) {
        state = AsyncData(current.copyWith(items: [...current.items, item]));
      }
    });
  }

  Future<bool> removeItem(String itemId) async {
    final list = _list;
    if (list == null) return false;
    state = AsyncData(
      list.copyWith(
        items: [
          for (final i in list.items)
            if (i.id != itemId) i,
        ],
      ),
    );
    final res = await ref
        .read(shoppingListRepositoryProvider)
        .removeItem(listId: list.id, itemId: itemId);
    return res.fold((_) {
      ref.invalidateSelf();
      return false;
    }, (_) => true);
  }

  Future<void> _selectionQueue = Future<void>.value();
  int _pendingMutations = 0;

  Future<bool> setSelection(
    List<String> ids,
    String action, {
    Map<String, ShoppingPurchaseDraft>? purchases,
    Map<String, double>? amounts,
  }) async {
    final list = _list;
    if (list == null || ids.isEmpty) return false;
    final idSet = ids.toSet();
    final isOptimisticPick = action == 'pick' || action == 'unpick';

    if (isOptimisticPick) {
      final pickNext = action == 'pick';
      state = AsyncData(
        list.copyWith(
          items: [
            for (final i in list.items)
              if (idSet.contains(i.id)) i.copyWith(picked: pickNext) else i,
          ],
        ),
      );
    }

    _pendingMutations++;
    final prev = _selectionQueue;
    var ok = false;
    final task = prev.then((_) async {
      final currentListId = _list?.id ?? list.id;
      final result = await ref
          .read(shoppingListRepositoryProvider)
          .setSelection(
            currentListId,
            ids,
            action,
            purchases,
            amounts: amounts,
          );
      if (!ref.mounted) return;
      if (result.isLeft()) {
        ref.invalidateSelf();
        ok = false;
        return;
      }
      ok = true;
      // Only overwrite optimistic state with server response once all queued
      // rapid taps have settled, avoiding UI flicker during fast multi-picking.
      if (_pendingMutations == 1 || !isOptimisticPick) {
        state = AsyncData(result.valueOrThrow);
      }
      if (action == 'transfer') ref.invalidate(pantryListControllerProvider);
    });
    _selectionQueue = task.catchError((_) {});
    try {
      await task;
      return ok;
    } finally {
      _pendingMutations = (_pendingMutations - 1).clamp(0, 9999);
    }
  }

  Future<void> coverTargets(List<CartTarget> targets) async {
    final updated =
        (await ref.read(shoppingListRepositoryProvider).coverTargets(targets))
            .valueOrThrow;
    if (ref.mounted) state = AsyncData(updated);
  }
}
