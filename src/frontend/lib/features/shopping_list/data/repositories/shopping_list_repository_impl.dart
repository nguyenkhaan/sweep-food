import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:sweepfood/core/network/api_result.dart';
import 'package:sweepfood/core/network/network_providers.dart';
import 'package:sweepfood/core/utils/result.dart';
import 'package:sweepfood/features/shopping_list/data/datasources/shopping_list_remote_data_source.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/cart_target.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_list.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_list_item.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_plan_preview.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_purchase_draft.dart';
import 'package:sweepfood/features/shopping_list/domain/repositories/shopping_list_repository.dart';

part 'shopping_list_repository_impl.g.dart';

@Riverpod(keepAlive: true)
ShoppingListRepository shoppingListRepository(Ref ref) =>
    ShoppingListRepositoryImpl(
      ShoppingListRemoteDataSource(ref.watch(apiClientProvider)),
    );

class ShoppingListRepositoryImpl implements ShoppingListRepository {
  ShoppingListRepositoryImpl(this._remote);

  final ShoppingListRemoteDataSource _remote;

  @override
  Future<Result<ShoppingList?>> current() =>
      runGuarded(() async => (await _remote.active())?.toEntity());

  @override
  Future<Result<ShoppingList>> coverTargets(List<CartTarget> targets) =>
      runGuarded(() async => (await _remote.coverTargets(targets)).toEntity());

  @override
  Future<Result<ShoppingList>> setSelection(
    String listId,
    List<String> ids,
    String action,
    Map<String, ShoppingPurchaseDraft>? purchases, {
    Map<String, double>? amounts,
  }) => runGuarded(
    () async => (await _remote.setSelection(
      listId,
      ids,
      action,
      purchases,
      amounts: amounts,
    )).toEntity(),
  );

  @override
  Future<Result<List<ShoppingPreviewLine>>> preview({
    required String mealPlanId,
    List<ShoppingMealSelection>? scope,
  }) => runGuarded(() => _remote.preview(mealPlanId: mealPlanId, scope: scope));

  @override
  Future<Result<ShoppingList>> generate({
    required String mealPlanId,
    List<ShoppingMealSelection>? scope,
    bool updateScope = false,
  }) => runGuarded(
    () async => (await _remote.generate(
      mealPlanId: mealPlanId,
      scope: scope,
      updateScope: updateScope,
    )).toEntity(),
  );

  @override
  Future<Result<void>> setChecked({
    required String listId,
    required String itemId,
    required bool checked,
    ShoppingPurchaseDraft? purchase,
  }) => guardVoid(() => _remote.setChecked(listId, itemId, checked, purchase));

  @override
  Future<Result<ShoppingListItem>> addItem({
    required String listId,
    required ShoppingListItemDraft draft,
    String? idempotencyKey,
  }) => runGuarded(
    () async => (await _remote.addItem(
      listId,
      draft,
      idempotencyKey: idempotencyKey,
    )).toEntity(),
  );

  @override
  Future<Result<void>> removeItem({
    required String listId,
    required String itemId,
  }) => guardVoid(() => _remote.removeItem(listId, itemId));
}
