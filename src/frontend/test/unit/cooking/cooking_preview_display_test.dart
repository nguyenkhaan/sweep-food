import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/features/cooking/data/models/cooking_preview_dto.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';

void main() {
  test('preview keeps culinary requirements separate from stock deductions', () {
    final preview = CookingPreviewResponseDto.fromJson({
      'recipe_id': 'recipe',
      'recipe_name': 'Egg',
      'servings': 2.0,
      'scaled_ingredients': [
        {
          'recipe_ingredient_id': 'ingredient',
          'ingredient_name': 'Egg',
          'required_quantity': 100.0,
          'unit': 'GRAM',
          'display_quantity': 0.25,
          'display_unit': 'quả',
        },
        {
          'recipe_ingredient_id': 'salt',
          'ingredient_name': 'Salt',
          'required_quantity': 5.0,
          'unit': 'GRAM',
          'display_quantity': null,
          'display_unit': 'thìa',
        },
      ],
      'proposed_deductions': [
        {
          'recipe_ingredient_id': 'ingredient',
          'batch_id': 'batch',
          'quantity': 100.0,
          'unit': 'GRAM',
        },
      ],
      'missing_ingredients': [],
    }).toEntity('meal');

    expect(preview.scaledIngredients.first.quantityLabel, '0,25 quả');
    expect(preview.scaledIngredients.first.quantity, 100);
    expect(preview.scaledIngredients.last.quantityLabel, '5 g');
    expect(preview.proposedDeductions.single.quantity, 100);
    expect(preview.proposedDeductions.single.unit, MeasurementUnit.gram);
  });
}
