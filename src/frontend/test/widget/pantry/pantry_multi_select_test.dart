import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item.dart';
import 'package:sweepfood/features/pantry/presentation/controllers/pantry_list_controller.dart';
import 'package:sweepfood/features/pantry/presentation/screens/cookable_recipes_screen.dart';
import 'package:sweepfood/features/pantry/presentation/screens/pantry_screen.dart';
import 'package:sweepfood/features/pantry/presentation/widgets/pantry_group_card.dart';
import 'package:sweepfood/l10n/app_localizations.dart';

import 'package:sweepfood/shared/domain/measurement_unit.dart';
import 'package:sweepfood/shared/domain/storage_tier.dart';

import '../../helpers/test_providers.dart';

class _Batches extends PantryListController {
  @override
  Future<List<PantryItem>> build() async {
    final first = PantryItem(
      id: 'a',
      ingredientId: 'tomato',
      name: 'Cà chua',
      category: '',
      quantity: 13,
      unit: MeasurementUnit.gram,
      storageTier: StorageTier.fridge,
      addedAt: DateTime.now(),
      source: PantrySource.manual,
      status: PantryItemStatus.active,
      expiryDate: DateTime.now().add(const Duration(days: 1)),
    );
    return [first, first.copyWith(id: 'b', quantity: 659, expiryDate: null)];
  }
}

void main() {
  testWidgets('two lots share a total but expand to individual selections', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [pantryListControllerProvider.overrideWith(_Batches.new)],
        child: MaterialApp(
          locale: const Locale('vi'),
          supportedLocales: AppL10n.supportedLocales,
          localizationsDelegates: AppL10n.localizationsDelegates,
          theme: AppTheme.dark,
          home: const PantryScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('1 loại · 2 lô'), findsOneWidget);
    final groupCard = find.byType(PantryGroupCard);
    expect(
      find.descendant(of: groupCard, matching: find.text('2 lô')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: groupCard, matching: find.textContaining('672 g')),
      findsNothing,
    );
    expect(
      find.descendant(of: groupCard, matching: find.textContaining('Ngăn mát')),
      findsNothing,
    );
    await tester.tap(find.text('2 lô'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pantry-row-a')), findsOneWidget);
    expect(find.byKey(const ValueKey('pantry-row-b')), findsOneWidget);
    expect(
      tester.getBottomLeft(find.byKey(const ValueKey('pantry-row-b'))).dy,
      lessThanOrEqualTo(
        tester.getTopLeft(find.byType(FloatingActionButton)).dy,
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'PantryScreen supports multi-selection and navigates to CookableRecipesScreen',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 2000));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final router = GoRouter(
        initialLocation: Routes.pantry,
        routes: [
          GoRoute(
            path: Routes.pantry,
            builder: (context, state) => const PantryScreen(),
            routes: [
              GoRoute(
                path: Routes.cookableRecipes,
                builder: (context, state) {
                  if (state.extra
                      is ({List<PantryItem> items, String prompt})) {
                    final record =
                        state.extra
                            as ({List<PantryItem> items, String prompt});
                    return CookableRecipesScreen(
                      selectedItems: record.items,
                      initialPrompt: record.prompt,
                    );
                  } else if (state.extra is List<PantryItem>) {
                    return CookableRecipesScreen(
                      selectedItems: state.extra as List<PantryItem>,
                    );
                  }
                  return const CookableRecipesScreen(selectedItems: []);
                },
              ),
            ],
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: confirmedSafetyOverrides(),
          child: MaterialApp.router(
            locale: const Locale('vi'),
            supportedLocales: AppL10n.supportedLocales,
            localizationsDelegates: AppL10n.localizationsDelegates,
            theme: AppTheme.light,
            routerConfig: router,
          ),
        ),
      );
      // Wait for mock data
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }

      expect(find.text('Cải bó xôi'), findsOneWidget);
      expect(find.text('Cà chua bi'), findsOneWidget);

      // Initial state: no bottom bar
      expect(find.textContaining('Đã chọn'), findsNothing);

      // Select first item by tapping leading category icon toggle
      final selectToggles = find.byKey(const ValueKey('pantry-select-toggle'));
      expect(selectToggles, findsWidgets);
      await tester.tap(selectToggles.first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Bottom action bar appears with AI button
      expect(find.text('Đã chọn 1'), findsOneWidget);
      expect(find.text('Yêu cầu AI'), findsOneWidget);
      expect(find.text('Xem công thức'), findsOneWidget);

      // Prompt input is hidden initially
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is TextField &&
              w.decoration?.hintText?.contains('Yêu cầu món') == true,
        ),
        findsNothing,
      );

      // Tap Yêu cầu AI to expand prompt input
      await tester.tap(find.text('Yêu cầu AI'));
      await tester.pumpAndSettle();

      final promptField = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            w.decoration?.hintText?.contains('Yêu cầu món') == true,
      );
      expect(promptField, findsOneWidget);

      // Enter prompt "Thanh đạm"
      await tester.enterText(promptField, 'Thanh đạm');
      await tester.pumpAndSettle();

      // Select second item
      await tester.tap(selectToggles.at(1));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Đã chọn 2'), findsOneWidget);

      // Tap Xem công thức
      await tester.tap(find.text('Xem công thức'));
      // Wait for the route transition without waiting on continuous animations.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(CookableRecipesScreen), findsOneWidget);
      expect(find.text('Gợi ý từ tủ'), findsOneWidget);

      // Back to PantryScreen
      router.pop();
      await tester.pumpAndSettle();

      // Tap Bỏ chọn
      await tester.tap(find.text('Bỏ chọn'));
      await tester.pump();

      expect(find.textContaining('Đã chọn'), findsNothing);
    },
  );
}
