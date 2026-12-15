import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:sweepfood/features/cooking/domain/entities/cooking_preview.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';

part 'custom_usage_controller.g.dart';

extension UsageSteps on ProposedDeduction {
  // Reserve the last stop for the exact remainder, e.g. 0 → ¼ → 0.367.
  int? get quarterSteps => switch (unit) {
    MeasurementUnit.piece ||
    MeasurementUnit.fruit ||
    MeasurementUnit.root when quantity > 0 => (quantity * 4).ceil(),
    _ => null,
  };
}

/// D-04 — per-batch "how much did you actually use" sliders, keyed by
/// `recipe_ingredient_id|batch_id` (a recipe ingredient can be split across
/// more than one matched batch). Seeded from the preview's proposed
/// deductions; the sheet edits each entry.
@riverpod
class CustomUsageController extends _$CustomUsageController {
  @override
  Map<String, double> build(CookingPreview preview) => {
    for (final d in preview.proposedDeductions) _key(d): d.quantity,
  };

  static String _key(ProposedDeduction d) =>
      '${d.recipeIngredientId}|${d.batchId}';

  double usageFor(ProposedDeduction d) => state[_key(d)] ?? d.quantity;

  void setUsage(ProposedDeduction d, double quantity) {
    if (!quantity.isFinite) throw ArgumentError.value(quantity);
    state = {...state, _key(d): quantity.clamp(0.0, d.quantity).toDouble()};
  }

  // A continuous slider can land just inside the end stop. Preserve the
  // exact proposed amount there instead of leaving an invisible balance.
  void slide(ProposedDeduction d, double value) {
    if (d.quarterSteps != null) {
      setUsage(d, (value * 4).round() / 4);
      return;
    }
    final amount = value >= d.quantity * .995
        ? d.quantity
        : value <= d.quantity * .005
        ? 0.0
        : double.parse(value.toStringAsFixed(3));
    setUsage(d, amount);
  }
}
