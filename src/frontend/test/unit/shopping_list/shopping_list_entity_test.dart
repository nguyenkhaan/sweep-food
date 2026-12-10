import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_groups.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_list.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_list_item.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';

void main() {
  group('ShoppingList entity', () {
    const itemToBuy = ShoppingListItem(
      id: 'item-1',
      name: 'Thịt bò',
      quantity: 500,
      unit: MeasurementUnit.gram,
      category: 'Từ công thức',
      checked: false,
      alreadyInPantry: false,
      estPriceVnd: 150000,
    );

    const itemBought = ShoppingListItem(
      id: 'item-2',
      name: 'Cà rốt',
      quantity: 2,
      unit: MeasurementUnit.piece,
      category: 'Từ công thức',
      checked: true,
      alreadyInPantry: false,
      estPriceVnd: 10000,
    );

    const itemInPantry = ShoppingListItem(
      id: 'item-3',
      name: 'Hành tây',
      quantity: 0,
      unit: MeasurementUnit.piece,
      category: 'Từ công thức',
      checked: false,
      alreadyInPantry: true,
      estPriceVnd: 5000,
    );

    const list = ShoppingList(
      id: 'list-1',
      items: [itemToBuy, itemBought, itemInPantry],
    );

    test('groups compatible units by catalog ID, not by display name', () {
      final groups = shoppingGroups([
        itemToBuy.copyWith(ingredientId: 'beef'),
        itemToBuy.copyWith(
          id: 'b',
          ingredientId: 'beef',
          name: 'Bò',
          unit: MeasurementUnit.kilogram,
          quantity: .25,
        ),
        itemToBuy.copyWith(id: 'c', ingredientId: 'other-beef'),
        itemToBuy.copyWith(
          id: 'd',
          ingredientId: 'beef',
          unit: MeasurementUnit.piece,
        ),
      ]);
      expect(groups, hasLength(3));
      expect(groups.first.item.quantity, 750);
      expect(groups.first.ids, ['item-1', 'b']);
    });

    test(
      'toBuy and toBuyCount only include unchecked and not-in-pantry items',
      () {
        expect(list.toBuyCount, 1);
        expect(list.toBuy.first.id, 'item-1');
      },
    );

    test('estTotalVnd only sums remaining unbought items', () {
      expect(list.estTotalVnd, 150000);
    });

    test('checkedCount counts checked items', () {
      expect(list.checkedCount, 1);
    });
  });
}
