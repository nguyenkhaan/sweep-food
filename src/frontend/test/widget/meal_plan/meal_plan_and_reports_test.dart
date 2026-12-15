import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_entry.dart';
import 'package:sweepfood/features/meal_plan/presentation/controllers/meal_clock.dart';
import 'package:sweepfood/features/meal_plan/presentation/controllers/meal_plan_controller.dart';
import 'package:sweepfood/features/meal_plan/presentation/screens/meal_plan_screen.dart';
import 'package:sweepfood/features/personalization/domain/entities/meal_plan_profile.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/personalization_controller.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/safety_action_guard.dart';
import 'package:sweepfood/features/reports/presentation/screens/reports_screen.dart';
import 'package:sweepfood/l10n/app_localizations.dart';

class _MealPlan extends MealPlanController {
  @override
  Future<MealPlan> build() async {
    final weekStart = MealPlan.weekStartOf(vietnamMealDate(ref.read(mealClockProvider)()));
    return MealPlan(
      id: 'plan',
      weekStart: weekStart,
      entries: [
        MealPlanEntry(
          id: 'thursday-lunch',
          date: weekStart.add(const Duration(days: 3)),
          slot: MealSlot.lunch,
          dishId: 'dish',
          dishName: 'Canh rau thứ năm',
          servings: 1,
        ),
      ],
    );
  }
}

class _SkippedThursday extends PersonalizationController {
  @override
  PersonalizationState build() => const PersonalizationState(
    mealPlan: MealPlanProfile(completed: true, schedule: MealPlanSchedule(
      skippedSlotsByWeekday: {'4': ['LUNCH', 'DINNER']},
    )),
  );
}

class _RecordingMealPlan extends _MealPlan {
  final removed = <String?>[];

  @override
  Future<void> clear(DateTime date, MealSlot slot, {String? itemId, Future<bool>? undo}) async {
    if (undo != null && await undo) return;
    removed.add(itemId);
  }
}

void main() {
  testWidgets('removing a dish requires confirmation and passes its item ID', (tester) async {
    final controller = _RecordingMealPlan();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        mealPlanControllerProvider.overrideWith(() => controller),
        mealClockProvider.overrideWithValue(() => DateTime.utc(2026, 12, 17)),
        safetyActionsAllowedProvider.overrideWithValue(true),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        locale: const Locale('vi'),
        supportedLocales: AppL10n.supportedLocales,
        localizationsDelegates: AppL10n.localizationsDelegates,
        home: const MealPlanScreen(),
      ),
    ));
    await tester.pumpAndSettle();

    for (final choice in ['Hủy', 'Hoàn tác', 'Xoá']) {
      final options = find.byTooltip('Tùy chọn bữa ăn');
      await tester.ensureVisible(options);
      await tester.tap(options);
      await tester.pumpAndSettle();
      final remove = find.text('Xóa khỏi thực đơn');
      await tester.ensureVisible(remove);
      await tester.tap(remove);
      await tester.pumpAndSettle();
      expect(find.text('Xóa “Canh rau thứ năm” khỏi bữa này?'), findsOneWidget);
      expect(controller.removed, isEmpty);
      await tester.tap(find.text(choice == 'Hủy' ? choice : 'Xoá'));
      await tester.pumpAndSettle();
      if (choice == 'Hủy') continue;
      expect(find.text('Canh rau thứ năm'), findsNothing);
      expect(controller.removed, isEmpty);
      if (choice == 'Hoàn tác') {
        await tester.tap(find.text('Hoàn tác'));
        await tester.pumpAndSettle();
        expect(find.text('Canh rau thứ năm'), findsOneWidget);
        continue;
      }
      await tester.pump(const Duration(seconds: 4));
      expect(controller.removed, isEmpty);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
    }
    expect(controller.removed, ['thursday-lunch']);
  });

  testWidgets('a disabled day preserves the skipped row as history but not as a planned meal', (tester) async {
    final day = DateTime(2026, 12, 17);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        mealClockProvider.overrideWithValue(() => DateTime.utc(2026, 12, 17)),
        personalizationControllerProvider.overrideWith(_SkippedThursday.new),
        mealPlanForWeekProvider(MealPlan.weekStartOf(day)).overrideWith((ref) async => MealPlan(
          id: 'plan', weekStart: MealPlan.weekStartOf(day), entries: [
            MealPlanEntry(id: 'old', date: day, slot: MealSlot.lunch, dishId: 'dish',
              dishName: 'Món cũ', servings: 2, status: MealPlanItemStatus.skipped),
          ],
        )),
      ],
      child: MaterialApp(theme: AppTheme.light, locale: const Locale('vi'),
        supportedLocales: AppL10n.supportedLocales, localizationsDelegates: AppL10n.localizationsDelegates,
        home: const MealPlanScreen()),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Món cũ'), findsOneWidget);
    expect(find.text('Bỏ qua theo lịch cá nhân'), findsOneWidget);
    expect(find.text('Chưa chọn món'), findsNothing);
    await tester.tap(find.text('T6'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa chọn món'), findsNWidgets(2));
  });

  testWidgets(
    'MealPlanScreen day-strip switches days in dark mode without overflow',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(375, 812));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            mealPlanControllerProvider.overrideWith(_MealPlan.new),
            mealClockProvider.overrideWithValue(() => DateTime.utc(2026, 12, 13, 12)),
          ],
          child: MaterialApp(
            locale: const Locale('vi'),
            supportedLocales: AppL10n.supportedLocales,
            localizationsDelegates: AppL10n.localizationsDelegates,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: ThemeMode.dark,
            home: const MealPlanScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Thực đơn tuần'), findsOneWidget);
      expect(find.text('Tạo danh sách mua sắm'), findsOneWidget);
      final shoppingButton = tester.widget<FilledButton>(
        find.ancestor(
          of: find.text('Tạo danh sách mua sắm'),
          matching: find.byType(FilledButton),
        ),
      );
      expect(shoppingButton.onPressed, isNotNull);

      await tester.tap(find.text('T5'));
      await tester.pumpAndSettle();
      expect(find.text('Canh rau thứ năm'), findsOneWidget);
      expect(find.text('Bữa đã qua'), findsWidgets);
      await tester.tap(find.text('Canh rau thứ năm'));
      await tester.pumpAndSettle();
      expect(find.text('Thay món'), findsNothing);
      expect(find.text('Canh rau thứ năm'), findsOneWidget);

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ReportsScreen renders hero counter and bar chart cleanly in dark mode',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(375, 812));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            locale: const Locale('vi'),
            supportedLocales: AppL10n.supportedLocales,
            localizationsDelegates: AppL10n.localizationsDelegates,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: ThemeMode.dark,
            home: const ReportsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Chống lãng phí'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
