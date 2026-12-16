import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/core/widgets/app_bottom_sheet.dart';
import 'package:sweepfood/features/settings/domain/entities/app_preferences.dart';
import 'package:sweepfood/features/settings/presentation/controllers/preferences_controller.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_list.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_list_item.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_purchase_draft.dart';
import 'package:sweepfood/features/shopping_list/presentation/controllers/shopping_list_controller.dart';
import 'package:sweepfood/features/shopping_list/presentation/screens/shopping_list_screen.dart';
import 'package:sweepfood/features/shopping_list/presentation/widgets/add_shopping_item_sheet.dart';
import 'package:sweepfood/features/shopping_list/presentation/widgets/shopping_item_row.dart';
import 'package:sweepfood/l10n/app_localizations.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';

class _FakeShoppingListController extends ShoppingListController {
  _FakeShoppingListController(this._initialList);

  final ShoppingList? _initialList;

  @override
  Future<ShoppingList?> build() async => _initialList;

  Map<String, double>? received;
  Map<String, ShoppingPurchaseDraft>? stored;
  @override
  Future<bool> setSelection(
    List<String> ids,
    String action, {
    Map<String, ShoppingPurchaseDraft>? purchases,
    Map<String, double>? amounts,
  }) async {
    received = amounts;
    stored = purchases;
    final list = state.requireValue!;
    state = AsyncData(
      list.copyWith(
        items: [
          for (final i in list.items)
            if (ids.contains(i.id))
              i.copyWith(
                checked: true,
                picked: false,
                quantity: amounts![i.id]!,
              )
            else
              i,
        ],
      ),
    );
    return true;
  }

  @override
  Future<bool> removeItem(String itemId) async {
    final list = state.asData?.value;
    if (list != null) {
      state = AsyncData(
        list.copyWith(items: list.items.where((i) => i.id != itemId).toList()),
      );
    }
    return true;
  }
}

class _Prefs extends PreferencesController {
  @override
  AppPreferences build() => const AppPreferences();
}

void main() {
  testWidgets('manual purchase requires name and positive decimal amount', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [preferencesControllerProvider.overrideWith(_Prefs.new)],
        child: MaterialApp(
          theme: AppTheme.light,
          locale: const Locale('vi'),
          supportedLocales: AppL10n.supportedLocales,
          localizationsDelegates: AppL10n.localizationsDelegates,
          home: const Scaffold(body: AddShoppingItemSheet()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final inputs = find.byType(TextField);
    SheetWarmButton button() =>
        tester.widget<SheetWarmButton>(find.byType(SheetWarmButton));
    expect(button().onPressed, isNull);
    await tester.enterText(inputs.first, 'Sữa');
    await tester.enterText(inputs.last, '0');
    await tester.pump();
    expect(find.text('Nhập số lớn hơn 0'), findsOneWidget);
    expect(button().onPressed, isNull);
    await tester.enterText(inputs.last, '0,5');
    await tester.pump();
    expect(button().onPressed, isNotNull);
  });

  testWidgets('separates purchased history from shopping aisles', (
    tester,
  ) async {
    const listWithBought = ShoppingList(
      id: 'sl1',
      items: [
        ShoppingListItem(
          id: 'item-1',
          name: 'Thịt bò',
          quantity: 500,
          unit: MeasurementUnit.gram,
          category: 'Từ công thức',
          checked: false,
          alreadyInPantry: false,
        ),
        ShoppingListItem(
          id: 'item-2',
          name: 'Cà rốt',
          quantity: 2,
          unit: MeasurementUnit.piece,
          category: 'Từ công thức',
          checked: true,
          alreadyInPantry: false,
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          shoppingListControllerProvider.overrideWith(
            () => _FakeShoppingListController(listWithBought),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('vi'),
          supportedLocales: AppL10n.supportedLocales,
          localizationsDelegates: AppL10n.localizationsDelegates,
          theme: AppTheme.light,
          home: const ShoppingListScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Thịt bò (unchecked) is rendered in default To buy tab; transferred items
    // are hidden from the shopping tabs (no "Đã chuyển vào kho" tab).
    expect(find.text('Thịt bò'), findsOneWidget);
    expect(find.text('Cà rốt'), findsNothing);
    expect(find.text('Cần mua (1)'), findsOneWidget);
    expect(find.text('Đã mua (0)'), findsOneWidget);
    expect(find.textContaining('Đã chuyển vào kho'), findsNothing);
    expect(find.byType(ShoppingItemRow), findsOneWidget);
  });

  testWidgets(
    'picked items await explicit transfer and can still be reviewed',
    (tester) async {
      const listAllBought = ShoppingList(
        id: 'sl1',
        items: [
          ShoppingListItem(
            id: 'item-1',
            name: 'Thịt gà ta',
            quantity: 90,
            unit: MeasurementUnit.gram,
            category: 'Thịt',
            storageDays: {'REFRIGERATED': 2, 'FROZEN': 30},
            picked: true,
            alreadyInPantry: false,
          ),
          ShoppingListItem(
            id: 'item-2',
            name: 'Măng chua',
            quantity: 400,
            unit: MeasurementUnit.gram,
            category: 'Rau',
            picked: true,
          ),
        ],
      );

      final controller = _FakeShoppingListController(listAllBought);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            shoppingListControllerProvider.overrideWith(() => controller),
          ],
          child: MaterialApp(
            locale: const Locale('vi'),
            supportedLocales: AppL10n.supportedLocales,
            localizationsDelegates: AppL10n.localizationsDelegates,
            theme: AppTheme.light,
            home: const ShoppingListScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Đã mua (2)'), findsOneWidget);
      await tester.tap(find.text('Chuyển 2 món đã mua vào Kho'));
      await tester.pumpAndSettle();
      final chicken = find.byKey(const ValueKey('item-1'));
      await tester.enterText(
        find.descendant(of: chicken, matching: find.byType(TextFormField)),
        '300',
      );
      await tester.tap(
        find.descendant(of: chicken, matching: find.byTooltip('Mở chỉnh sửa')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Giá (VNĐ, tùy chọn)'), findsNothing);
      await tester.tap(find.text('Ngăn đông'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lưu 2 món vào kho'));
      await tester.pumpAndSettle();
      expect(controller.received, {'item-1': 300.0, 'item-2': 400.0});
      expect(controller.stored!['item-1']!.storageTier.backendWire, 'FROZEN');
      expect(controller.stored!['item-1']!.priceVnd, isNull);
      expect(controller.stored!['item-1']!.expiryDate, isNull);
      expect(controller.stored!['item-2']!.expiryDate, isNull);
      expect(
        controller.stored!['item-2']!.storageTier.backendWire,
        'REFRIGERATED',
      );
      expect(find.text('Đã mua (0)'), findsOneWidget);
      expect(find.text('Đã chuyển vào kho (2)'), findsNothing);
      expect(find.text('Tất cả đã vào Kho!'), findsOneWidget);
    },
  );

  testWidgets('search can be cleared after the list shrinks to six items', (
    tester,
  ) async {
    final controller = _FakeShoppingListController(
      ShoppingList(
        id: 'sl1',
        items: [
          for (var i = 0; i < 7; i++)
            ShoppingListItem(
              id: 'item-$i',
              name: 'Món $i',
              quantity: 100,
              unit: MeasurementUnit.gram,
              category: 'Từ công thức',
              checked: false,
              alreadyInPantry: false,
            ),
        ],
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [shoppingListControllerProvider.overrideWith(() => controller)],
        child: MaterialApp(
          locale: const Locale('vi'),
          supportedLocales: AppL10n.supportedLocales,
          localizationsDelegates: AppL10n.localizationsDelegates,
          theme: AppTheme.light,
          home: const ShoppingListScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Món 0');
    await tester.pumpAndSettle();
    await controller.removeItem('item-0');
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    expect(find.text('Món 1'), findsOneWidget);
  });

  testWidgets('swiping horizontally deletes ingredient from shopping list', (
    tester,
  ) async {
    const initialList = ShoppingList(
      id: 'sl1',
      items: [
        ShoppingListItem(
          id: 'item-1',
          name: 'Thịt bò',
          quantity: 500,
          unit: MeasurementUnit.gram,
          category: 'Từ công thức',
          checked: false,
          alreadyInPantry: false,
          isGenerated: false,
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          shoppingListControllerProvider.overrideWith(
            () => _FakeShoppingListController(initialList),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('vi'),
          supportedLocales: AppL10n.supportedLocales,
          localizationsDelegates: AppL10n.localizationsDelegates,
          theme: AppTheme.light,
          home: const ShoppingListScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();
    expect(find.text('Thịt bò'), findsOneWidget);

    // Swipe horizontally to dismiss
    await tester.drag(find.text('Thịt bò'), const Offset(-500, 0));
    await tester.pumpAndSettle();

    // Item should be gone
    expect(find.text('Thịt bò'), findsNothing);
    // Snackbar should confirm deletion
    expect(find.text('Đã xóa "Thịt bò" khỏi danh sách'), findsOneWidget);
  });
}
