import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/features/dishes/domain/entities/recipe_availability.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item.dart';
import 'package:sweepfood/features/suggestions/presentation/controllers/suggestion_stock.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';
import 'package:sweepfood/shared/domain/storage_tier.dart';

void main() {
  final today = DateTime.now();
  PantryItem batch(String id, int days) => PantryItem(id: id, ingredientId: 'herb', name: 'Rau ngổ (ngò om)', category: 'Rau', quantity: 10, unit: MeasurementUnit.gram, storageTier: StorageTier.fridge, addedAt: today, expiryDate: DateTime(today.year,today.month,today.day + days), source: PantrySource.manual, status: PantryItemStatus.active);
  const main = RecipeAvailabilityItem(id: 'chicken', name: 'Gà', requiredQuantity: 50, unit: 'GRAM', availableQuantity: 10, missingQuantity: 40, state: AvailabilityState.shortage, isOptional: false);
  RecipeAvailability stock(List<String> ids) => RecipeAvailability(recipeId: 'dish', servings: 2, items: const [main], proposedDeductions: [for (final id in ids) RecipeAvailabilityAllocation(recipeIngredientId: 'line', batchId: id, quantity: 1, unit: 'GRAM')]);
  test('only allocated, usable batches count; two lots of the same herb count once', () {
    final pantry = {for (final days in [-1, 0, 2, 3]) '$days': batch('$days', days)};
    final used = suggestionStock(stock(['0', '2']), pantry);
    expect(used.readyPercent, 0);
    expect(used.rescueNames, ['Rau ngổ']);
    expect(suggestionStock(stock(['-1', '3']), pantry).rescueNames, isEmpty);
    expect(suggestionStock(stock([]), pantry).rescueNames, isEmpty);
  });
  test('stale or absent inventory evidence is not a measured zero', () {
    expect(suggestionStock(stock(['gone']), {}).rescueNames, isNull);
    expect(suggestionStock(stock([]), null).rescueNames, isNull);
    final legacy = RecipeAvailability.fromJson({'recipe_id': 'dish', 'servings': 2, 'items': <Object>[]});
    expect(suggestionStock(legacy, {}).rescueNames, isNull);
  });
}
