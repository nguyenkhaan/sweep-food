import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:sweepfood/core/utils/formatters/quantity_format.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';

part 'cook_result.freezed.dart';

/// One "trước → sau" line on the cook-result screen (D-05).
@freezed
abstract class PantryChange with _$PantryChange {
  const PantryChange._();

  const factory PantryChange({
    required String name,
    required MeasurementUnit unit,
    required double before,
    required double after,
    @Default(false) bool nearExpiryUsed,
    String? pantryItemId,
  }) = _PantryChange;

  bool get depleted => after <= 0;

  /// After cooking there's a small amount left of a near-expiry ingredient.
  bool get lowAndUrgent => !depleted && nearExpiryUsed && after < before / 2;

  String get beforeLabel => formatQuantity(before, unit, decimals: 3);
  String get afterLabel => formatQuantity(after, unit, decimals: 3);
}

/// Result of completing a cooking session (D-05 / D-07): what changed in the
/// pantry plus the waste-avoided feedback. No money figure (spec: no price
/// data).
///
/// Quantities come from the persisted completion receipt. Pantry metadata is
/// used only for display labels and expiry context, then refreshed from server.
@freezed
abstract class CookResult with _$CookResult {
  const CookResult._();

  const factory CookResult({
    @Default('') String dishId,
    @Default('') String dishName,
    @Default('') String sessionId,
    @Default(1.0) double servings,
    @Default(<PantryChange>[]) List<PantryChange> changes,

    /// Post-cook state of the touched pantry items, for the list to splice in.
    @Default(<PantryItem>[]) List<PantryItem> updatedPantryItems,

    /// Ids of pantry items that dropped to zero and were marked used.
    @Default(<String>[]) List<String> depletedItemIds,

    @Default(0) int nearExpiryUsedCount,
    @Default(0) double wasteAvoidedGrams,
  }) = _CookResult;

  double get wasteAvoidedKg => wasteAvoidedGrams / 1000;

  List<String> get depletedNames => [
    for (final c in changes)
      if (c.depleted) c.name,
  ];

  /// A low batch alone is insufficient when another usable lot remains.
  List<String> lowStockIn(List<PantryItem> items) {
    final byId = {for (final i in items) i.id: i};
    final balances = {
      for (final change in changes) change.pantryItemId: change.after,
    };
    final names = <String>{};
    for (final change in changes.where((c) => c.lowAndUrgent)) {
      final batch = byId[change.pantryItemId];
      if (batch == null) continue;
      final hasReserve = items.any(
        (i) =>
            i.id != batch.id &&
            i.status == PantryItemStatus.active &&
            (i.daysUntilExpiry ?? 0) >= 0 &&
            (balances[i.id] ?? i.quantity) > 0 &&
            (batch.ingredientId != null && i.ingredientId != null
                ? i.ingredientId == batch.ingredientId
                : i.name.trim().toLowerCase() ==
                      batch.name.trim().toLowerCase()),
      );
      if (!hasReserve) names.add(change.name);
    }
    return names.toList();
  }

  List<String> get lowStockNames => lowStockIn(updatedPantryItems);
}
