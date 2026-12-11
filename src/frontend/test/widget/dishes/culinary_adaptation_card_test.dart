import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/features/dishes/presentation/widgets/culinary_adaptation_card.dart';
import 'package:sweepfood/features/suggestions/domain/entities/dish_suggestion.dart';
import 'package:sweepfood/l10n/app_localizations.dart';

void main() {
  testWidgets('CulinaryAdaptationCard renders localized guidance and read-only hint', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppL10n.localizationsDelegates,
        supportedLocales: AppL10n.supportedLocales,
        locale: const Locale('vi'),
        home: const Scaffold(
          body: CulinaryAdaptationCard(
            adaptations: [
              CulinaryAdaptation(
                condition: 'nguoi_tieu_duong',
                action: 'reduce',
                ingredientName: 'đường',
                guidanceVi: 'Giảm 50% đường khi nêm.',
                guidanceEn: 'Reduce sugar by 50%.',
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Giảm (đường): Giảm 50% đường khi nêm.'), findsOneWidget);
    expect(find.textContaining('tủ lạnh'), findsOneWidget);
  });
}
