import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/features/home/presentation/controllers/home_controller.dart';
import 'package:sweepfood/features/home/presentation/screens/home_screen.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_summary.dart';
import 'package:sweepfood/l10n/app_localizations.dart';

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  for (var i = 0; i < 14; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  testWidgets(
    'renders Wave 2 Personal Kitchen Pulse with fl_chart & Sáng/Trưa/Tối switcher',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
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
