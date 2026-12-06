import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/features/dishes/domain/entities/recipe_availability.dart';
import 'package:sweepfood/features/dishes/presentation/widgets/ingredient_checklist.dart';
import 'package:sweepfood/l10n/app_localizations.dart';

void main() {
  testWidgets('unknown required quantity is not shown as zero or sufficient', (tester) async {
    final availability = RecipeAvailability.fromJson({
      'recipe_id': 'recipe',
      'servings': 1,
      'items': [
        {
          'recipe_ingredient_id': 'ingredient',
          'ingredient_name': 'Rice',
          'required_quantity': null,
          'unit': 'GRAM',
          'available_quantity': null,
          'missing_quantity': null,
          'state': 'unknown',
          'is_optional': false,
        },
      ],
    });
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('vi'),
      localizationsDelegates: AppL10n.localizationsDelegates,
      supportedLocales: AppL10n.supportedLocales,
      theme: AppTheme.light,
      home: Scaffold(body: IngredientChecklist(ingredients: const [], availability: availability)),
    ));
    expect(find.text('Rice — Chưa xác định'), findsOneWidget);
    expect(find.textContaining('Cần: Chưa xác định'), findsOneWidget);
    expect(find.textContaining('Cần: 0'), findsNothing);
    expect(find.text('Rice — Đủ'), findsNothing);
  });

  testWidgets('displays scaled quantities with readable localized units', (tester) async {
    final availability = RecipeAvailability.fromJson({
      'recipe_id': 'recipe',
      'servings': 4,
      'items': [{
        'recipe_ingredient_id': 'ingredient',
        'ingredient_name': 'Cà chua',
        'required_quantity': 133.333333333,
        'unit': 'GRAM',
        'available_quantity': 200,
        'missing_quantity': 0,
        'state': 'sufficient',
        'is_optional': false,
      }],
    });
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('vi'),
      localizationsDelegates: AppL10n.localizationsDelegates,
      supportedLocales: AppL10n.supportedLocales,
      theme: AppTheme.light,
      home: Scaffold(body: IngredientChecklist(ingredients: const [], availability: availability)),
    ));
    expect(find.textContaining('Cần: 133,3 g'), findsOneWidget);
    expect(find.textContaining('Trong tủ: 200 g'), findsOneWidget);
  });
}
