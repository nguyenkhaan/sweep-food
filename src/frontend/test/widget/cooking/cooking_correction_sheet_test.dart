import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/features/cooking/domain/entities/cooking_correction.dart';
import 'package:sweepfood/features/cooking/domain/entities/cooking_history.dart';
import 'package:sweepfood/features/cooking/presentation/controllers/cooking_history_controller.dart';
import 'package:sweepfood/features/cooking/presentation/widgets/cooking_correction_sheet.dart';
import 'package:sweepfood/l10n/app_localizations.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';

class _CorrectionController extends CookingHistoryController {
  static final calls = <(double, double)>[];
  static bool failNext = false;
  @override
  Future<List<CookingHistoryEntry>> build() async => [];
  @override
  Future<CookingCorrection> correction(
    String sessionId,
    String batchId,
  ) async => const CookingCorrection(
    original: 100,
    current: 100,
    stock: 50,
    unit: MeasurementUnit.gram,
  );
  @override
  Future<void> correct(
    String sessionId,
    String batchId,
    double expected,
    double corrected,
  ) async {
    calls.add((expected, corrected));
    if (failNext) {
      failNext = false;
      throw StateError('network');
    }
  }
}

void main() {
  testWidgets(
    'correction rejects invalid amounts and retries the same request after a failure',
    (tester) async {
      _CorrectionController.calls.clear();
      _CorrectionController.failNext = true;
      bool? saved;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            cookingHistoryControllerProvider.overrideWith(
              _CorrectionController.new,
            ),
          ],
          child: MaterialApp(
            locale: const Locale('vi'),
            localizationsDelegates: AppL10n.localizationsDelegates,
            supportedLocales: AppL10n.supportedLocales,
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () async =>
                      saved = await CookingCorrectionSheet.show(
                        context,
                        'session',
                        'batch',
                      ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), '200');
      await tester.ensureVisible(find.text('Lưu'));
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(_CorrectionController.calls, isEmpty);
      await tester.enterText(find.byType(TextFormField), '80');
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();
      expect(_CorrectionController.calls, [(100, 80)]);
      expect(
        tester.widget<TextFormField>(find.byType(TextFormField)).enabled,
        isFalse,
      );
      await tester.ensureVisible(find.text('Thử lại'));
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();
      expect(_CorrectionController.calls, [(100, 80), (100, 80)]);
      expect(saved, isTrue);
      expect(tester.takeException(), isNull);
    },
  );
}
