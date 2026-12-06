// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'shopping_list_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Current user's active shopping list and its mutations.

@ProviderFor(ShoppingListController)
final shoppingListControllerProvider = ShoppingListControllerProvider._();

/// Current user's active shopping list and its mutations.
final class ShoppingListControllerProvider
    extends $AsyncNotifierProvider<ShoppingListController, ShoppingList?> {
  /// Current user's active shopping list and its mutations.
  ShoppingListControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'shoppingListControllerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$shoppingListControllerHash();

  @$internal
  @override
  ShoppingListController create() => ShoppingListController();
}

String _$shoppingListControllerHash() =>
    r'5b57b846effbd439441b336796467b9c4e07ad03';

/// Current user's active shopping list and its mutations.

abstract class _$ShoppingListController extends $AsyncNotifier<ShoppingList?> {
  FutureOr<ShoppingList?> build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<AsyncValue<ShoppingList?>, ShoppingList?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<ShoppingList?>, ShoppingList?>,
              AsyncValue<ShoppingList?>,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}
