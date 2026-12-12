import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/features/dishes/domain/entities/dish_ingredient.dart';
import 'package:sweepfood/features/dishes/presentation/widgets/culinary_adaptation_card.dart';
import 'package:sweepfood/features/dishes/presentation/widgets/ingredient_checklist.dart';
import 'package:sweepfood/features/suggestions/domain/entities/dish_suggestion.dart';
import 'package:sweepfood/l10n/app_localizations.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';

Widget _wrap(Widget child) => MaterialApp(
  theme: AppTheme.light,
  localizationsDelegates: AppL10n.localizationsDelegates,
  supportedLocales: AppL10n.supportedLocales,
  locale: const Locale('vi'),
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

void main() {
  testWidgets('0 adaptations renders nothing', (tester) async {
    await tester.pumpWidget(_wrap(const CulinaryAdaptationCard(adaptations: [])));
    await tester.pumpAndSettle();
    expect(find.text('Điều chỉnh khi nấu'), findsNothing);
  });

  testWidgets('1-2 adaptations expand by default with smart grouping and footer hint', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const CulinaryAdaptationCard(
          adaptations: [
            CulinaryAdaptation(
              condition: 'nguoi_cao_huyet_ap',
              action: 'reduce',
              ingredientName: 'nước mắm',
              guidanceVi: 'Giảm 50–70% lượng dùng khi nêm hoặc pha nước chấm/sốt.',
              guidanceEn: 'Use 50–70% less when seasoning or mixing sauces.',
            ),
            CulinaryAdaptation(
              condition: 'nguoi_cao_huyet_ap',
              action: 'reduce',
              ingredientName: 'muối',
              guidanceVi: 'Giảm 50–70% lượng dùng khi nêm hoặc pha nước chấm/sốt.',
              guidanceEn: 'Use 50–70% less when seasoning or mixing sauces.',
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Điều chỉnh khi nấu'), findsOneWidget);
    expect(find.text('2 mục'), findsOneWidget);
    expect(find.text('Nước mắm'), findsOneWidget);
    expect(find.text('Muối'), findsOneWidget);
    // Smart grouping renders shared guidance once instead of duplicating.
    expect(
      find.text('Giảm 50–70% lượng dùng khi nêm hoặc pha nước chấm/sốt.'),
      findsOneWidget,
    );
    expect(find.textContaining('Chỉ áp dụng lúc nấu'), findsOneWidget);
  });

  testWidgets('3+ adaptations default to compact pills and expand on tap', (tester) async {
    const items = [
      CulinaryAdaptation(
        condition: 'nguoi_cao_huyet_ap',
        action: 'reduce',
        ingredientName: 'nước mắm',
        guidanceVi: 'Giảm 50–70% lượng dùng khi nêm hoặc pha nước chấm/sốt.',
        guidanceEn: 'Use 50–70% less when seasoning or mixing sauces.',
      ),
      CulinaryAdaptation(
        condition: 'nguoi_tieu_duong',
        action: 'reduce',
        ingredientName: 'đường',
        guidanceVi: 'Giảm 50–70% hoặc bỏ hẳn khi nêm/pha sốt.',
        guidanceEn: 'Reduce by 50–70% or omit when seasoning or making sauce.',
      ),
      CulinaryAdaptation(
        condition: 'nguoi_cao_huyet_ap',
        action: 'reduce',
        ingredientName: 'dầu ăn',
        guidanceVi: 'Dùng ít dầu khi chiên/xào (ưu tiên chảo chống dính hoặc nồi chiên không dầu).',
        guidanceEn: 'Use less oil when frying or stir-frying.',
      ),
    ];

    await tester.pumpWidget(_wrap(const CulinaryAdaptationCard(adaptations: items)));
    await tester.pumpAndSettle();

    // Compact mode shows summary pills, hides long guidance text.
    expect(find.text('3 mục'), findsOneWidget);
    expect(find.text('Xem chi tiết'), findsOneWidget);
    expect(find.text('Nước mắm'), findsOneWidget);
    expect(find.text('Đường'), findsOneWidget);
    expect(find.text('Dầu ăn'), findsOneWidget);
    expect(find.textContaining('chảo chống dính'), findsNothing);

    // Tap header to expand.
    await tester.tap(find.text('Điều chỉnh khi nấu'));
    await tester.pumpAndSettle();
    expect(find.text('Thu gọn'), findsOneWidget);
    expect(find.textContaining('chảo chống dính'), findsOneWidget);
  });

  testWidgets('IngredientChecklist shows inline micro-badge without mutating original quantity', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const IngredientChecklist(
          ingredients: [
            DishIngredient(name: 'Thịt bò', quantity: 300, unit: MeasurementUnit.gram),
            DishIngredient(name: 'Nước mắm', quantity: 70, unit: MeasurementUnit.gram),
          ],
          adaptations: [
            CulinaryAdaptation(
              condition: 'nguoi_cao_huyet_ap',
              action: 'reduce',
              ingredientName: 'nước mắm',
              guidanceVi: 'Giảm 50–70% lượng dùng khi nêm hoặc pha nước chấm/sốt.',
              guidanceEn: 'Use 50–70% less when seasoning or mixing sauces.',
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('↓ Giảm 50–70%'), findsOneWidget);
    // Original quantity remains untouched.
    expect(find.text('70 g'), findsOneWidget);
    expect(find.text('300 g'), findsOneWidget);
  });
}
