import 'package:sweepfood/core/network/api_client.dart';
import 'package:sweepfood/core/network/api_paths.dart';
import 'package:sweepfood/core/utils/idempotency.dart';
import 'package:sweepfood/features/shopping_list/data/models/shopping_list_dto.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/cart_target.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_list_item.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_plan_preview.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_purchase_draft.dart';

/// Talks to `/shopping-lists`. Throws on failure — the repository maps.
/// See `docs/api-contract.md` §8.
class ShoppingListRemoteDataSource {
  ShoppingListRemoteDataSource(this._api);

  final ApiClient _api;

  Future<ShoppingListDto?> active() async {
    final json = await _api.get(ApiPaths.activeShoppingList);
    return json == null
        ? null
        : ShoppingListDto.fromJson(json as Map<String, dynamic>);
  }

  Future<ShoppingListDto> coverTargets(List<CartTarget> targets) async {
    final json = await _api.put(
      ApiPaths.activeShoppingList,
      body: [for (final t in targets) t.toJson()],
    );
    return ShoppingListDto.fromJson(json as Map<String, dynamic>);
  }

  Future<ShoppingListDto> setSelection(
    String listId,
    List<String> ids,
    String action,
    Map<String, ShoppingPurchaseDraft>? purchases, {
    Map<String, double>? amounts,
  }) async {
    final json = await _api.put(
      '${ApiPaths.shoppingList(listId)}/selection',
      body: {
        'item_ids': ids,
        'action': action,
        if (purchases != null)
          'purchases': purchases.map((id, p) => MapEntry(id, p.toBody())),
        if (amounts != null) 'amounts': amounts,
      },
    );
    return ShoppingListDto.fromJson(json as Map<String, dynamic>);
  }

  Future<List<ShoppingPreviewLine>> preview({
    required String mealPlanId,
    List<ShoppingMealSelection>? scope,
  }) async {
    final json =
        await _api.post(
              ApiPaths.shoppingListsPreview,
              body: {
                'meal_plan_id': mealPlanId,
                'meal_scope': scope?.map((item) => item.toJson()).toList(),
              },
            )
            as Map<String, dynamic>;
    return (json['items'] as List)
        .map(
          (item) => ShoppingPreviewLine.fromJson(item as Map<String, dynamic>),
        )
        .toList();
  }

  Future<ShoppingListDto> generate({
    required String mealPlanId,
    List<ShoppingMealSelection>? scope,
    bool updateScope = false,
  }) async {
    final result =
        await _api.post(
              ApiPaths.shoppingListsGenerate,
              body: {
                'meal_plan_id': mealPlanId,
                if (updateScope)
                  'meal_scope': scope?.map((item) => item.toJson()).toList(),
              },
              headers: _idempotencyHeaders(),
            )
            as Map<String, dynamic>;
    // Generation returns metadata only; read the persisted lines separately.
    final listId = result['id'] as String;
    final json = await _api.get(ApiPaths.shoppingList(listId));
    return ShoppingListDto.fromJson(json as Map<String, dynamic>);
  }

  /// `purchase` is required by the backend when [checked] is true and
  /// forbidden when false — the caller only passes [purchase] on the
  /// check-to-true transition (see `ShoppingListController.toggleChecked`).
  Future<void> setChecked(
    String listId,
    String itemId,
    bool checked,
    ShoppingPurchaseDraft? purchase,
  ) => _api.patch(
    ApiPaths.shoppingListItem(listId, itemId),
    body: {
      'checked': checked,
      if (checked && purchase != null) 'purchase': purchase.toBody(),
    },
    headers: _idempotencyHeaders(),
  );

  Future<ShoppingListItemDto> addItem(
    String listId,
    ShoppingListItemDraft draft, {
    String? idempotencyKey,
  }) async {
    final json = await _api.post(
      ApiPaths.shoppingListItems(listId),
      body: draft.toBody(),
      headers: {'Idempotency-Key': idempotencyKey ?? Idempotency.newKey()},
    );
    return ShoppingListItemDto.fromJson(json as Map<String, dynamic>);
  }

  Future<void> removeItem(String listId, String itemId) => _api.delete(
    ApiPaths.shoppingListItem(listId, itemId),
    headers: _idempotencyHeaders(),
  );

  Map<String, String> _idempotencyHeaders() => {
    'Idempotency-Key': Idempotency.newKey(),
  };
}
