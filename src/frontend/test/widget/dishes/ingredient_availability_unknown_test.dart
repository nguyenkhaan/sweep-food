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
    expect(find.text('Chưa xác định'), findsOneWidget);
    expect(find.text('0 g'), findsNothing);
    expect(find.text('Đủ 0/1 nguyên liệu chính'), findsOneWidget);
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
    expect(find.text('133,3 g'), findsOneWidget);
    expect(find.text('Có 200 g'), findsOneWidget);
  });

  testWidgets('optional seasonings are not shown as missing from the pantry', (tester) async {
    final availability = RecipeAvailability.fromJson({
      'recipe_id': 'recipe',
      'servings': 4,
      'items': [
        {
          'recipe_ingredient_id': 'sauce',
          'ingredient_name': 'Nước mắm',
          'required_quantity': 10,
          'unit': 'GRAM',
          'available_quantity': 0,
          'missing_quantity': 10,
          'state': 'shortage',
          'is_optional': true,
        },
        {
          'recipe_ingredient_id': 'chicken',
          'ingredient_name': 'Gà',
          'required_quantity': 312,
          'unit': 'GRAM',
          'available_quantity': 300,
          'missing_quantity': 12,
          'state': 'shortage',
          'is_optional': false,
        },
        {
          'recipe_ingredient_id': 'herb', 'ingredient_name': 'Rau ngổ (ngò om)',
          'required_quantity': 15, 'unit': 'GRAM', 'available_quantity': 0,
          'missing_quantity': 15, 'state': 'shortage', 'is_optional': false,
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
    expect(find.textContaining('Nước mắm'), findsNothing);
    expect(find.text('Rau ngổ'), findsNothing);
    expect(find.text('Đủ 0/1 nguyên liệu chính'), findsOneWidget);
    expect(find.text('Gà'), findsOneWidget);
    expect(find.text('Thiếu 12 g'), findsOneWidget);
    await tester.tap(find.byType(ExpansionTile));
    await tester.pumpAndSettle();
    expect(find.text('Nước mắm'), findsOneWidget);
    expect(find.text('Rau ngổ'), findsOneWidget);
    expect(tester.getCenter(find.text('Rau ngổ')).dy,
        lessThan(tester.getCenter(find.text('Nước mắm')).dy));
    expect(find.text('Chưa có'), findsOneWidget); // Herb is still required; sauce is not.
  });
}
