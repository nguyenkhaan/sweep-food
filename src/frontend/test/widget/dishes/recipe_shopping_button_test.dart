import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/core/utils/result.dart';
import 'package:sweepfood/features/dishes/domain/entities/recipe_availability.dart';
import 'package:sweepfood/features/dishes/presentation/widgets/recipe_shopping_button.dart';
import 'package:sweepfood/features/shopping_list/data/repositories/shopping_list_repository_impl.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/cart_target.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_list.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_list_item.dart';
import 'package:sweepfood/features/shopping_list/domain/repositories/shopping_list_repository.dart';
import 'package:sweepfood/l10n/app_localizations.dart';

class _ListRepo extends Fake implements ShoppingListRepository {
  ShoppingList cart = const ShoppingList(
    id: 'basket',
    items: [
      ShoppingListItem(
        id: 'chicken',
        name: 'Gà',
        quantity: .012,
        unit: MeasurementUnit.kilogram,
        category: '',
      ),
      ShoppingListItem(
        id: 'herb',
        name: 'Lá giang',
        quantity: 100,
        unit: MeasurementUnit.gram,
        category: '',
      ),
    ],
  );
  int writes = 0;
  @override
  Future<Result<ShoppingList?>> current() async => Right(cart);
  @override
  Future<Result<ShoppingList>> coverTargets(List<CartTarget> targets) async {
    writes++;
    expect(targets.singleWhere((t) => t.name == 'Lá giang').quantity, 150);
    cart = cart.copyWith(
      items: [cart.items.first, cart.items.last.copyWith(quantity: 150)],
    );
    return Right(cart);
  }
}

void main() {
  testWidgets(
    'tops up only uncovered ingredients and remembers coverage on revisit',
    (tester) async {
      final repo = _ListRepo();
      Widget page() => ProviderScope(
        overrides: [shoppingListRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp(
          theme: AppTheme.light,
          locale: const Locale('vi'),
          supportedLocales: AppL10n.supportedLocales,
          localizationsDelegates: AppL10n.localizationsDelegates,
          home: const Scaffold(
            body: RecipeShoppingButton(
              missing: [
                RecipeAvailabilityItem(
                  id: 'a',
                  name: 'Gà',
                  requiredQuantity: 312,
                  unit: 'GRAM',
                  availableQuantity: 300,
                  missingQuantity: 12,
                  state: AvailabilityState.shortage,
                  isOptional: false,
                ),
                RecipeAvailabilityItem(
                  id: 'b',
                  name: 'Lá giang',
                  requiredQuantity: 150,
                  unit: 'GRAM',
                  availableQuantity: 0,
                  missingQuantity: 150,
                  state: AvailabilityState.shortage,
                  isOptional: false,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpWidget(page());
      await tester.pumpAndSettle();
      expect(find.text('Bổ sung 1 món vào giỏ'), findsOneWidget);
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(repo.writes, 1);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await tester.pumpWidget(page());
      await tester.pumpAndSettle();
      expect(find.text('Xem giỏ'), findsOneWidget);
      expect(
        find.text('Giỏ đã đủ lượng cần mua cho khẩu phần này.'),
        findsOneWidget,
      );
      expect(repo.writes, 1);
    },
  );
}
