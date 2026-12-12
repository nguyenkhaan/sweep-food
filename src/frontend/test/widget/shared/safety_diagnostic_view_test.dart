import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/l10n/app_localizations.dart';
import 'package:sweepfood/shared/domain/safety_diagnostic.dart';
import 'package:sweepfood/shared/presentation/safety_diagnostic_view.dart';

void main() {
  testWidgets(
    'SafetyDiagnosticView localizes vegetarian, groups duplicates, and hides cooking-step paragraphs',
    (tester) async {
      const diagnostic = SafetyDiagnostic(
        recipeId: 'r-1',
        decisions: [
          RestrictionDecision(
            restrictionType: 'allergy',
            restriction: 'soy',
            status: 'CONFLICT',
            reason: 'Dòng công thức ghi thành phần xung đột.',
            ingredientField: 'cleaned_name',
            ingredientText: 'nước tương',
          ),
          RestrictionDecision(
            restrictionType: 'diet',
            restriction: 'vegetarian',
            status: 'CONFLICT',
            reason: 'Bước nấu có thành phần động vật.',
            ingredientField: 'instructions',
            ingredientText:
                'Sơ chế nguyên liệu: Thịt ba chỉ và nạm bò Úc rửa sạch, lau khô, cắt thành lát mỏng khoảng 0,5 cm.',
          ),
          RestrictionDecision(
            restrictionType: 'diet',
            restriction: 'vegetarian',
            status: 'CONFLICT',
            reason: 'Dòng nguyên liệu có thành phần động vật.',
            ingredientField: 'raw_text',
            ingredientText: 'Nạm bò Úc : 300g',
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          locale: const Locale('vi'),
          localizationsDelegates: AppL10n.localizationsDelegates,
          supportedLocales: AppL10n.supportedLocales,
          home: const Scaffold(
            body: SingleChildScrollView(
              child: SafetyDiagnosticView(diagnostic: diagnostic),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Friendly empty state title & grouped count.
      expect(find.text('Chưa có món phù hợp từ tủ hiện tại'), findsOneWidget);
      expect(find.text('2 hạn chế'), findsOneWidget);

      // Localized labels (never raw 'vegetarian').
      expect(find.text('Dị ứng Đậu nành'), findsOneWidget);
      expect(find.text('Ăn chay'), findsOneWidget);
      expect(find.textContaining('vegetarian'), findsNothing);

      // Clean short pills, never long cooking step paragraphs.
      expect(find.text('Nước tương'), findsOneWidget);
      expect(find.text('Nạm bò Úc'), findsOneWidget);
      expect(find.textContaining('Sơ chế nguyên liệu'), findsNothing);

      // Collapsible toggle works.
      await tester.tap(find.text('Lý do lọc theo hồ sơ'));
      await tester.pumpAndSettle();
      expect(find.text('Xem chi tiết'), findsOneWidget);
      expect(find.text('Nạm bò Úc'), findsNothing);
    },
  );
}
