import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/features/auth/domain/entities/session.dart';
import 'package:sweepfood/features/auth/domain/entities/user.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/safety_sync_controller.dart';
import 'package:sweepfood/features/home/presentation/controllers/home_controller.dart';
import 'package:sweepfood/features/home/presentation/screens/home_screen.dart';
import 'package:sweepfood/features/home/presentation/widgets/food_rescue_impact_card.dart';
import 'package:sweepfood/features/reports/domain/entities/waste_reduction_summary.dart';
import 'package:sweepfood/features/home/presentation/widgets/upcoming_meal_spotlight_card.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_entry.dart';
import 'package:sweepfood/l10n/app_localizations.dart';

class _Session extends SessionController {
  @override
  Future<Session?> build() async => const Session(
    user: User(id: 'home-user', phone: '1', name: 'Test'),
    accessToken: 'a',
    refreshToken: 'r',
  );
}

class _Safety extends SafetySyncController {
  @override
  Future<SafetySyncStatus> build() async => SafetySyncStatus.clear;
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  for (var i = 0; i < 14; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  testWidgets('rescue card shows measured mass, not fabricated counts', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: FoodRescueImpactCard(
            summary: WasteReductionSummary(
              period: ReportPeriod.month,
              periodLabel: 'Tháng này',
              itemsUsedBeforeExpiry: 99,
              wasteAvoidedKg: 1.234,
              dishesCooked: 88,
            ),
          ),
        ),
      ),
    );
    expect(find.text('1,2 kg'), findsOneWidget);
    expect(find.text('99'), findsNothing);
    expect(find.text('88'), findsNothing);
  });

  testWidgets('switching slots keeps one meal visible and the last tap wins', (
    tester,
  ) async {
    final day = DateTime.now();
    final slots = [MealSlot.breakfast, MealSlot.lunch, MealSlot.dinner];
    final names = ['Canh sáng', 'Canh trưa', 'Canh tối'];
    final plan = MealPlan(
      weekStart: MealPlan.weekStartOf(day),
      entries: [
        for (var i = 0; i < slots.length; i++)
          MealPlanEntry(
            id: '$i',
            date: day,
            slot: slots[i],
            dishId: '$i',
            dishName: names[i],
            servings: 2,
            status: i == 2
                ? MealPlanItemStatus.planned
                : MealPlanItemStatus.completed,
          ),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('vi'),
        theme: AppTheme.light,
        supportedLocales: AppL10n.supportedLocales,
        localizationsDelegates: AppL10n.localizationsDelegates,
        home: Scaffold(
          body: UpcomingMealSpotlightCard(
            weeklyPlan: plan,
            suggestions: const [],
            readyPercentByPortion: const {('2', 2): 40, ('1', 2): 0},
          ),
        ),
      ),
    );
    expect(find.text('Canh tối'), findsOneWidget);
    expect(find.textContaining('Đủ 40% nguyên liệu chính'), findsOneWidget);
    final height = tester
        .getSize(find.byType(UpcomingMealSpotlightCard))
        .height;
    await tester.tap(find.text('✓ Sáng'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(find.text('Canh sáng'), findsNothing);
    await tester.tap(find.text('✓ Trưa'));
    await tester.pumpAndSettle();
    expect(find.text('Canh trưa'), findsOneWidget);
    expect(find.text('Canh tối'), findsNothing);
    expect(find.text('Xem lại công thức'), findsOneWidget);
    expect(find.text('Đã nấu'), findsOneWidget);
    expect(find.textContaining('2 phần'), findsNothing);
    expect(find.textContaining('0%'), findsNothing);
    expect(
      tester.getSize(find.byType(UpcomingMealSpotlightCard)).height,
      height,
    );
  });

  testWidgets(
    'renders pantry health, rescue journal and a switchable meal slot',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionControllerProvider.overrideWith(_Session.new),
            safetySyncControllerProvider.overrideWith(_Safety.new),
          ],
          child: MaterialApp(
            locale: const Locale('vi'),
            supportedLocales: AppL10n.supportedLocales,
            localizationsDelegates: AppL10n.localizationsDelegates,
            theme: AppTheme.light,
            home: const HomeScreen(),
          ),
        ),
      );
      await _settle(tester);

      expect(find.textContaining('Chào buổi'), findsOneWidget);
      expect(find.text('Thiết lập hồ sơ ăn uống'), findsOneWidget);
      await tester.tap(find.text('Để sau'));
      await tester.pumpAndSettle();
      expect(find.text('Hoàn thiện gợi ý cho căn bếp'), findsNothing);
      expect(find.text('Hôm nay ăn gì?'), findsOneWidget);
      expect(find.text('Bữa ăn sắp tới'), findsOneWidget);
      expect(find.text('Nhật ký giải cứu'), findsOneWidget);

      // Switch meal slot to Trưa
      await tester.tap(find.text('Trưa'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('shows the add-first-ingredient CTA when the pantry is empty', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionControllerProvider.overrideWith(_Session.new),
          safetySyncControllerProvider.overrideWith(_Safety.new),
          homeDashboardProvider.overrideWith(
            (ref) async =>
                const HomeDashboardData(nearExpiryItems: [], suggestions: []),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('vi'),
          supportedLocales: AppL10n.supportedLocales,
          localizationsDelegates: AppL10n.localizationsDelegates,
          theme: AppTheme.light,
          home: const HomeScreen(),
        ),
      ),
    );
    await _settle(tester);

    expect(find.text('Kho của bạn đang trống'), findsOneWidget);
    expect(find.text('Thêm nguyên liệu đầu tiên'), findsOneWidget);
    expect(find.text('Bữa ăn sắp tới'), findsNothing);
  });
}
