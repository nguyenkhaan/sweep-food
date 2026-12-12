import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/core/error/failure.dart';
import 'package:sweepfood/core/widgets/pantry_item_card.dart';
import 'package:sweepfood/core/widgets/suggestion_card.dart';
import 'package:sweepfood/features/reports/domain/entities/waste_reduction_summary.dart';
import 'package:sweepfood/features/reports/presentation/controllers/reports_controller.dart';
import 'package:sweepfood/features/reports/presentation/screens/reports_screen.dart';
import 'package:sweepfood/l10n/app_localizations.dart';
import 'package:sweepfood/shared/domain/storage_tier.dart';

class _Report extends ReportsController {
  _Report(this.load);
  final Future<WasteReductionSummary> Function() load;
  @override
  Future<WasteReductionSummary> build() => load();
}

void main() {
  Widget app(Widget screen, {double scale = 1, bool dark = false}) =>
      MaterialApp(
        theme: dark ? AppTheme.dark : AppTheme.light,
        locale: const Locale('vi'),
        supportedLocales: AppL10n.supportedLocales,
        localizationsDelegates: AppL10n.localizationsDelegates,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
            disableAnimations: true,
          ),
          child: child!,
        ),
        home: screen,
      );
  const noMass = WasteReductionSummary(
    period: ReportPeriod.month,
    periodLabel: '12/2026',
    itemsUsedBeforeExpiry: 0,
    wasteAvoidedKg: 0,
    dishesCooked: 7,
  );
  testWidgets(
    'report retry after network loss preserves meals without saved mass',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var attempts = 0;
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            reportsControllerProvider.overrideWith(
              () => _Report(() async {
                if (attempts++ == 0) throw const NetworkFailure();
                return noMass;
              }),
            ),
          ],
          child: app(const ReportsScreen(), scale: 1.4, dark: true),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Thử lại'));
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();
      expect(attempts, 2);
      expect(find.textContaining('Số món đã nấu · 7'), findsOneWidget);
      expect(find.text('Chưa có dữ liệu'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  for (final width in [320.0, 600.0, 900.0]) {
    testWidgets('pantry and recipe cards scale at $width with reduced motion', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(Size(width, 940));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var toggled = false;
      await tester.pumpWidget(
        app(
          Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  PantryItemCard(
                    name: 'Cà chua bi đỏ',
                    subtitle: '0,001 g',
                    tier: StorageTier.fridge,
                    daysUntilExpiry: 3,
                    selected: false,
                    onSelectedChanged: (value) => toggled = value!,
                  ),
                  const SuggestionCard(
                    title: 'Canh cà chua nấu trứng đậu hũ',
                    score: 100,
                    rank: 1,
                    meta: '15 phút',
                    chips: [],
                    fitReasons: ['Tận dụng thực phẩm sắp hết hạn'],
                  ),
                ],
              ),
            ),
          ),
          scale: 2,
          dark: width == 320,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Chọn Cà chua bi đỏ'), findsOneWidget);
      final toggle = find.byKey(const ValueKey('pantry-select-toggle'));
      expect(tester.getSize(toggle).shortestSide, greaterThanOrEqualTo(44));
      await tester.tap(toggle);
      await tester.pump();
      expect(toggled, isTrue);
      expect(tester.takeException(), isNull);
    });
  }
}
