import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:sweepfood/core/utils/formatters/quantity_format.dart';
import 'package:sweepfood/core/utils/recipe_scaling.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';

part 'dish_ingredient.freezed.dart';

/// One line in a recipe's ingredient list (D-01). Quantities are for the dish's
/// current serving count — [Dish.scaledTo] rebuilds these when servings change.
@freezed
abstract class DishIngredient with _$DishIngredient {
  const DishIngredient._();

  const factory DishIngredient({
    required String name,
    String? recipeIngredientId,
    required double quantity,
    required MeasurementUnit unit,
    double? displayQuantity,
    String? displayUnit,
    @Default(true) bool quantityKnown,

    /// Salt / pepper / fish sauce — shown as chips, never "cần mua".
    @Default(false) bool isSeasoning,

    /// The kitchen already has enough of this.
    @Default(false) bool availableInPantry,

    /// How much still needs buying (0 when [availableInPantry]).
    @Default(0) double missingQty,

    /// The matching pantry batch is near its expiry date — drives the "cận hạn"
    /// tag and the `E` term of the suggestion score.
    @Default(false) bool nearExpiry,

    /// The pantry item this maps to, when matched.
    String? pantryItemId,
  }) = _DishIngredient;

  /// "200 g", "1 quả", "1 thìa".
  String get quantityLabel => formatRecipeIngredientQuantity(
    displayQuantity,
    displayUnit,
    quantityKnown ? quantity : null,
    unit,
  );

  /// "cần mua 150 g" for the checklist row.
  String get missingLabel => formatQuantity(missingQty, unit);

  /// This line for [factor] times the base servings: seasonings scale
  /// sub-linearly and quantities round to cookable steps.
  DishIngredient scaledBy(double factor) {
    final scaled = scaleRecipeQuantity(
      quantity,
      unit,
      factor,
      seasoning: isSeasoning,
    );
    return copyWith(
      quantity: scaled,
      displayQuantity: displayUnit == 'quả'
          ? (displayQuantity == null ? null : displayQuantity! * factor)
          : factor == 1 ? displayQuantity : null,
      displayUnit: factor == 1 || displayUnit == 'quả' ? displayUnit : null,
      missingQty: quantity > 0 ? scaled * (missingQty / quantity) : 0,
    );
  }
}

/// Culinary quantities are an inseparable pair and never change stock units.
String formatRecipeIngredientQuantity(
  double? displayQuantity,
  String? displayUnit,
  double? quantity,
  MeasurementUnit unit,
) {
  if (displayQuantity != null &&
      displayQuantity.isFinite &&
      displayQuantity > 0 &&
      displayUnit != null &&
      displayUnit.trim().isNotEmpty) {
    final value = displayQuantity.toStringAsFixed(3)
        .replaceFirst(RegExp(r'\.?0+$'), '')
        .replaceAll('.', ',');
    return '$value ${displayUnit.trim()}';
  }
  return quantity == null ? '' : formatQuantity(quantity, unit);
}
