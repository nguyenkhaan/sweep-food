import 'package:sweepfood/core/utils/result.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/cart_target.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_list.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_list_item.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_plan_preview.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_purchase_draft.dart';

abstract interface class ShoppingListRepository {
  /// Read the current list, without creating one just by visiting the tab.
  Future<Result<ShoppingList?>> current();

  /// Set a lower bound on unpaid quantities; never increment blindly.
  Future<Result<ShoppingList>> coverTargets(List<CartTarget> targets);

  Future<Result<ShoppingList>> setSelection(
    String listId,
    List<String> ids,
    String action,
    Map<String, ShoppingPurchaseDraft>? purchases, {
    Map<String, double>? amounts,
  });

  /// Generate the shopping list for a weekly plan.
  Future<Result<List<ShoppingPreviewLine>>> preview({
    required String mealPlanId,
    List<ShoppingMealSelection>? scope,
  });
  Future<Result<ShoppingList>> generate({
    required String mealPlanId,
    List<ShoppingMealSelection>? scope,
    bool updateScope = false,
  });

  /// `PATCH /shopping-lists/{listId}/items/{itemId} {checked, purchase?}`.
  /// [purchase] is required by the backend when checking an item (creates the
  /// resulting inventory batch) and must be omitted when un-checking.
  Future<Result<void>> setChecked({
    required String listId,
    required String itemId,
    required bool checked,
    ShoppingPurchaseDraft? purchase,
  });

  /// Add a manual line (B-02).
  Future<Result<ShoppingListItem>> addItem({
    required String listId,
    required ShoppingListItemDraft draft,
    String? idempotencyKey,
  });

  Future<Result<void>> removeItem({
    required String listId,
    required String itemId,
  });
}
