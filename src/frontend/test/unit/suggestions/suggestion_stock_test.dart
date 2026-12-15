import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/features/dishes/domain/entities/recipe_availability.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_health.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item.dart';
import 'package:sweepfood/features/suggestions/presentation/controllers/suggestion_stock.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';
import 'package:sweepfood/shared/domain/storage_tier.dart';

void main() {
  final today = DateTime.now();
  PantryItem batch(String id, int days) => PantryItem(
    id: id,
    ingredientId: 'herb',
    name: 'Rau ngổ (ngò om)',
    category: 'Rau',
    quantity: 10,
    unit: MeasurementUnit.gram,
    storageTier: StorageTier.fridge,
    addedAt: today,
    expiryDate: DateTime(today.year, today.month, today.day + days),
    source: PantrySource.manual,
    status: PantryItemStatus.active,
  );
  const main = RecipeAvailabilityItem(
    id: 'chicken',
    name: 'Gà',
    requiredQuantity: 50,
    unit: 'GRAM',
    availableQuantity: 10,
    missingQuantity: 40,
    state: AvailabilityState.shortage,
    isOptional: false,
  );
  RecipeAvailability stock(List<String> ids) => RecipeAvailability(
    recipeId: 'dish',
    servings: 2,
    items: const [main],
    proposedDeductions: [
      for (final id in ids)
        RecipeAvailabilityAllocation(
          recipeIngredientId: 'line',
          batchId: id,
          quantity: 1,
          unit: 'GRAM',
        ),
    ],
  );
  test(
    'only allocated, usable batches count; two lots of the same herb count once',
    () {
      final pantry = {
        for (final days in [-1, 0, 2, 3, 4]) '$days': batch('$days', days),
      };
      final used = suggestionStock(stock(['0', '2']), pantry);
      expect(used.readyPercent, 0);
      expect(used.rescueNames, ['Rau ngổ']);
      expect(suggestionStock(stock(['-1', '4']), pantry).rescueNames, isEmpty);
      expect(suggestionStock(stock(['3']), pantry).rescueNames, ['Rau ngổ']);
      expect(
        suggestionStock(stock(['3']), pantry, threshold: 2).rescueNames,
        isEmpty,
      );
      expect(PantryHealth.of(pantry['3']!), PantryHealth.soon);
      expect(PantryHealth.of(pantry['3']!, threshold: 2), PantryHealth.fresh);
      expect(PantryHealth.of(pantry['-1']!), PantryHealth.expired);
      expect(isRescueBatch(pantry['3']!), isTrue);
      expect(isRescueBatch(pantry['-1']!), isFalse);
      expect(isRescueBatch(pantry['0']!.copyWith(quantity: 0)), isFalse);
      expect(suggestionStock(stock([]), pantry).rescueNames, isEmpty);
    },
  );
  test('expired an hour ago and sensory failure with a future date are not rescue stock', () {
    final good = batch('good', 1);
    final past = good.copyWith(id: 'past', expiryDate: today.subtract(const Duration(minutes: 1)));
    final spoiled = good.copyWith(id: 'spoiled', freshCheckSpoiled: true);
    final pantry = {for (final item in [past, spoiled, good]) item.id: item};
    expect(suggestionStock(stock(['past', 'spoiled']), pantry).rescueNames, isEmpty);
    expect(suggestionStock(stock(['spoiled', 'good']), pantry).rescueNames, ['Rau ngổ']);
    expect(PantryHealth.of(spoiled), PantryHealth.expired);
    expect(good.copyWith(expiryDate: today.add(const Duration(minutes: 30))).usable, isTrue);
  });
  test('stale or absent inventory evidence is not a measured zero', () {
    expect(suggestionStock(stock(['gone']), {}).rescueNames, isNull);
    expect(suggestionStock(stock([]), null).rescueNames, isNull);
    final legacy = RecipeAvailability.fromJson({
      'recipe_id': 'dish',
      'servings': 2,
      'items': <Object>[],
    });
    expect(suggestionStock(legacy, {}).rescueNames, isNull);
  });
}
