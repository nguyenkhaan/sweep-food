import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/core/utils/formatters/quantity_format.dart';
import 'package:sweepfood/features/cooking/domain/entities/cook_result.dart';
import 'package:sweepfood/features/cooking/domain/entities/cooked_food.dart';
import 'package:sweepfood/features/cooking/domain/entities/cooking_preview.dart';
import 'package:sweepfood/features/cooking/presentation/controllers/custom_usage_controller.dart';
import 'package:sweepfood/features/pantry/data/models/pantry_item_dto.dart';
import 'package:sweepfood/features/reports/data/models/report_dto.dart';
import 'package:sweepfood/shared/domain/expiry_status.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';

void main() {
  final date = DateTime(2027);
  final item = PantryItemDto.fromJson({
    'id': 'lot',
    'master_ingredient_id': 'tomato',
    'ingredient_name': 'Cà chua',
    'created_at': date.toUtc().toIso8601String(),
    'expires_at': date.toUtc().toIso8601String(),
    'current_quantity': 13,
    'unit': 'GRAM',
    'storage_mode': 'REFRIGERATED',
  }).toEntity();

  test('local date survives midnight UTC round trip and year boundary', () {
    expect(item.expiryDate, date);
    expect(
      Expiry.daysUntil(item.expiryDate, now: DateTime(2026, 12, 31, 23, 59)),
      1,
    );
    expect(
      Expiry.daysUntil(item.expiryDate, now: DateTime(2027, 1, 1, 0, 1)),
      0,
    );
  });

  test('only warn when no other usable lot remains', () {
    const result = CookResult(
      changes: [
        PantryChange(
          name: 'Cà chua',
          pantryItemId: 'lot',
          unit: MeasurementUnit.gram,
          before: 13,
          after: 1,
          nearExpiryUsed: true,
        ),
      ],
    );
    final spare = item.copyWith(id: 'other', quantity: 659, expiryDate: null);
    expect(result.lowStockIn([item, spare]), isEmpty);
    expect(result.lowStockIn([item, spare.copyWith(quantity: 0)]), ['Cà chua']);
    expect(
      result.lowStockIn([item, spare.copyWith(expiryDate: DateTime(2000))]),
      ['Cà chua'],
    );
  });

  test('slider end stops are exact and typed values keep precision', () {
    const line = ProposedDeduction(
      recipeIngredientId: 'i',
      batchId: 'lot',
      quantity: 13,
      unit: MeasurementUnit.gram,
    );
    const preview = CookingPreview(
      mealPlanItemId: 'p',
      recipeId: 'r',
      recipeName: 'Soup',
      servings: 1,
      proposedDeductions: [line],
    );
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final edit = container.read(
      customUsageControllerProvider(preview).notifier,
    );
    edit.slide(line, 12.9999);
    expect(edit.usageFor(line), 13);
    edit.slide(line, 0.0001);
    expect(edit.usageFor(line), 0);
    edit.setUsage(line, 12.999);
    expect(edit.usageFor(line), 12.999);
    expect(formatQuantity(0.001, MeasurementUnit.gram), '0,001 g');
    expect(formatQuantity(100, MeasurementUnit.gram), '100 g');
  });

  test('leftover retry preserves the exact expiration instant', () {
    final food = CookedFood(
      sessionId: 'session',
      dishName: 'Soup',
      servings: 1,
      savedAt: date,
      reminderInDays: 1,
    );
    expect(food.toBody(), food.toBody());
    expect(food.toBody()['storage_mode'], 'REFRIGERATED');
    expect(
      food.toBody()['expires_at'],
      date.add(const Duration(days: 1)).toUtc().toIso8601String(),
    );
  });

  test('report preserves cooked count, local date order and small amounts', () {
    final report = WasteReductionSummaryDto.fromJson({
      'dishes_cooked': 6,
      'total_saved_kg': '0.248',
      'weekly_series': ['0.248'],
      'weekly_labels': ['2026-12-07'],
    }).toEntity();
    expect(report.dishesCooked, 6);
    expect(report.weeklyBars.single.label, '07/12');
    expect(formatSavedMass(report.wasteAvoidedKg), '248 g');
    expect(formatSavedMass(1.25), '1,25 kg');
  });
}
