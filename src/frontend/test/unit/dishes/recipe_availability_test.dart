import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/features/dishes/domain/entities/recipe_availability.dart';

void main() {
  Map<String, dynamic> item({required String state, String unit = 'GRAM', num? requiredQuantity = 100, num? available = 200, num? missing = 0}) => {
    'recipe_ingredient_id': 'ingredient',
    'ingredient_name': 'Rice',
    'required_quantity': requiredQuantity,
    'unit': unit,
    'available_quantity': available,
    'missing_quantity': missing,
    'state': state,
    'is_optional': false,
  };

  test('uses server quantities and state for sufficient and shortage', () {
    final enough = RecipeAvailabilityItem.fromJson(item(state: 'sufficient'));
    final shortage = RecipeAvailabilityItem.fromJson(item(state: 'shortage', available: 20, missing: 80));
    expect(enough.state, AvailabilityState.sufficient);
    expect(enough.availableQuantity, 200);
    expect(shortage.state, AvailabilityState.shortage);
    expect(shortage.missingQuantity, 80);
  });

  test('unknown units and missing quantities cannot imply readiness', () {
    expect(RecipeAvailabilityItem.fromJson(item(state: 'sufficient', unit: 'UNKNOWN')).state, AvailabilityState.unknown);
    expect(RecipeAvailabilityItem.fromJson(item(state: 'sufficient', available: null)).state, AvailabilityState.unknown);
  });

  test('null required quantity stays unknown even if server claims sufficient', () {
    final result = RecipeAvailabilityItem.fromJson(
      item(state: 'sufficient', requiredQuantity: null),
    );
    expect(result.requiredQuantity, isNull);
    expect(result.state, AvailabilityState.unknown);
  });

  test('meal readiness counts sufficient main lines, not seasonings or ranking weights', () {
    int? percent(List<Map<String, dynamic>> lines) => RecipeAvailability.fromJson({
      'recipe_id': 'recipe', 'servings': 4, 'items': lines,
    }).mainReadyPercent;
    final enough = item(state: 'sufficient');
    final short = item(state: 'shortage', available: 20, missing: 80);
    final unknown = item(state: 'unknown', requiredQuantity: null);
    expect(percent([enough, short, {...unknown, 'is_optional': true},
      {...unknown, 'ingredient_name': 'Rau ngổ (ngò om)'}]), 50);
    expect(percent([short]), 0);
    expect(percent([enough, unknown]), isNull);
    expect(percent([]), isNull);
  });

  test('parses proposed batch allocations without losing batch identity', () {
    final result = RecipeAvailability.fromJson({
      'recipe_id': 'recipe',
      'servings': 2,
      'items': <Object>[],
      'proposed_deductions': [
        {'recipe_ingredient_id': 'line', 'master_ingredient_id': 'master', 'batch_id': 'batch', 'quantity': 2.5, 'unit': 'kg'},
      ],
    });
    final allocation = result.proposedDeductions.single;
    expect(allocation.recipeIngredientId, 'line');
    expect(allocation.masterIngredientId, 'master');
    expect(allocation.batchId, 'batch');
    expect(allocation.quantity, 2.5);
    expect(allocation.unit, 'kg');
  });
}
