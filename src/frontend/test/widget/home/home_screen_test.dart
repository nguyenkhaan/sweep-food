import 'package:fl_chart/fl_chart.dart';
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
import 'package:sweepfood/features/pantry/domain/entities/pantry_summary.dart';
import 'package:sweepfood/l10n/app_localizations.dart';

class _Session extends SessionController {
  @override
  Future<Session?> build() async => const Session(
    user: User(id: 'home-user', phone: '1', name: 'Test'),
    accessToken: 'a', refreshToken: 'r',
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
  testWidgets('rescue card shows measured mass, not fabricated counts', (tester) async {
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
    expect(find.text('1,234 kg'), findsOneWidget);
    expect(find.text('99'), findsNothing);
    expect(find.text('88'), findsNothing);
  });

  testWidgets(
    'renders Wave 2 Personal Kitchen Pulse with fl_chart & Sáng/Trưa/Tối switcher',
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
      expect(find.text('Hôm nay ăn gì?'), findsOneWidget);
      expect(find.text('Bữa ăn sắp tới'), findsOneWidget);
      expect(find.byType(PieChart), findsOneWidget);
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
            (ref) async => const HomeDashboardData(
              summary: PantrySummary(
                totalCount: 0,
                countByTier: {},
                nearExpiry: [],
                wasteReductionCount: 0,
              ),
              nearExpiryItems: [],
              suggestions: [],
              suggestionCount: 0,
            ),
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
