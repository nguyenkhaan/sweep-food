import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_entry.dart';

class ShoppingMealSelection {
  const ShoppingMealSelection(this.date, this.slot);
  final DateTime date;
  final MealSlot slot;

  Map<String, String> toJson() => {
    'planned_for':
        '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}',
    'meal_slot': slot.wire,
  };
}

class ShoppingPreviewLine {
  const ShoppingPreviewLine({
    required this.name,
    required this.requiredQuantity,
    required this.availableQuantity,
    required this.coveredByCart,
    required this.missingQuantity,
    required this.unit,
  });

  factory ShoppingPreviewLine.fromJson(Map<String, dynamic> json) =>
      ShoppingPreviewLine(
        name: json['name'] as String,
        requiredQuantity: (json['required_quantity'] as num).toDouble(),
        availableQuantity: (json['available_quantity'] as num).toDouble(),
        coveredByCart: (json['covered_by_cart'] as num).toDouble(),
        missingQuantity: (json['missing_quantity'] as num).toDouble(),
        unit: json['unit'] as String,
      );
  final String name;
  final double requiredQuantity,
      availableQuantity,
      coveredByCart,
      missingQuantity;
  final String unit;
}
