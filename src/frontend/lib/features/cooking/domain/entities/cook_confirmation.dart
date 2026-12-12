import 'package:sweepfood/l10n/app_localizations.dart';

/// How much stock to deduct when a dish is marked cooked (D-03). Matches the
/// backend's `CookingConsumptionMode`.
enum CookMode {
  exact('EXACT'),
  half('HALF'),
  all('USE_ALL_MATCHED'),
  custom('CUSTOM');

  const CookMode(this.wire);
  final String wire;

  static CookMode? fromWire(String? v) {
    if (v == null) return null;
    for (final m in CookMode.values) {
      if (m.wire == v) return m;
    }
    return null;
  }

  String label(AppL10n l10n) => switch (this) {
    CookMode.exact => l10n.cookModeExact,
    CookMode.half => l10n.cookModeHalf,
    CookMode.all => l10n.cookModeAll,
    CookMode.custom => l10n.cookModeCustom,
  };

  String description(AppL10n l10n) => switch (this) {
    CookMode.exact => l10n.cookModeExactDesc,
    CookMode.half => l10n.cookModeHalfDesc,
    CookMode.all => l10n.cookModeAllDesc,
    CookMode.custom => l10n.cookModeCustomDesc,
  };
}

/// One line of `POST /cooking/sessions/{id}/complete`'s `consumptions` array —
/// sent for [CookMode.custom] with a quantity, and [CookMode.all] with
/// unique matched batches and no quantity. `EXACT`/`HALF` let the backend
/// compute its own allocations.
class ConsumptionLine {
  const ConsumptionLine({
    required this.recipeIngredientId,
    required this.batchId,
    this.quantity,
  });

  final String recipeIngredientId;
  final String batchId;
  final double? quantity;

  Map<String, dynamic> toBody() => {
    'recipe_ingredient_id': recipeIngredientId,
    'inventory_batch_id': batchId,
    if (quantity != null) 'quantity': quantity,
  };
}
