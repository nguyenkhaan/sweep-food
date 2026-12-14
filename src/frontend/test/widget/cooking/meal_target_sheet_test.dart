import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/features/cooking/domain/entities/cook_result.dart';
import 'package:sweepfood/features/cooking/presentation/controllers/cooking_controller.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_entry.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_target.dart';
import 'package:sweepfood/features/meal_plan/presentation/controllers/meal_clock.dart';
import 'package:sweepfood/features/meal_plan/presentation/widgets/meal_target_sheet.dart';
import 'package:sweepfood/l10n/app_localizations.dart';

class _Choices extends CookingController {
  @override
  CookResult? build() => null;

  @override
  Future<MealPlan> planForDate(DateTime date) async => MealPlan(
    weekStart: MealPlan.weekStartOf(date),
    entries: [
      for (final slot in MealSlot.values) ...[
        MealPlanEntry(
          id: 'planned-${slot.wire}',
          date: date,
          slot: slot,
          dishId: 'old',
          dishName: 'Chưa nấu',
          servings: 1,
        ),
        MealPlanEntry(
          id: 'cooked-${slot.wire}',
          date: date,
          slot: slot,
          dishId: 'done',
          dishName: 'Đã nấu',
          servings: 1,
          status: MealPlanItemStatus.completed,
        ),
      ],
    ],
  );
}

void main() => registerMealTargetTests();

void registerMealTargetTests({bool simulateNarrowScreen = true}) {
  testWidgets('occupied meals allow add or replace only an uncooked dish', (
    tester,
  ) async {
    if (simulateNarrowScreen) {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(bottom: 45);
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    }
    MealTarget? selected;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cookingControllerProvider.overrideWith(_Choices.new),
          mealClockProvider.overrideWithValue(() => DateTime.utc(2026, 12, 13, 6)),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          locale: const Locale('vi'),
          localizationsDelegates: AppL10n.localizationsDelegates,
          supportedLocales: AppL10n.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  selected = await MealTargetSheet.show(
                    context,
                    dishId: 'new',
                    servings: 4,
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trưa'));
    await tester.pumpAndSettle();
    // Tapping elapsed breakfast must leave the lunch selection unchanged.
    await tester.tap(find.text('Sáng'));
    await tester.pumpAndSettle();
    expect(find.text('Thêm món vào bữa này'), findsOneWidget);
    expect(find.textContaining('Thay món: Đã nấu'), findsNothing);
    await tester.tap(find.textContaining('Thay món: Chưa nấu'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Tiếp tục'));
    if (simulateNarrowScreen) {
      expect(
        tester.getBottomLeft(find.byType(FilledButton)).dy,
        lessThanOrEqualTo(735),
      );
    }
    await tester.tap(find.text('Tiếp tục'));
    await tester.pumpAndSettle();
    expect(selected?.slot, MealSlot.lunch);
    expect(selected?.replaceItemId, 'planned-LUNCH');
    expect(selected?.reuseItemId, isNull);
    expect(tester.takeException(), isNull);
  });
}
