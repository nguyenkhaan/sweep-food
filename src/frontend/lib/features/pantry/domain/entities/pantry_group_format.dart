import 'package:sweepfood/core/utils/formatters/quantity_format.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item.dart';
import 'package:sweepfood/l10n/app_localizations.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';

/// Formats combined quantities across one or more [lots] of the same
/// ingredient, even when stored in different units (e.g. `1 kg` + `3000 g` ->
/// `4 kg`, `500 ml` + `1 lít` -> `1,5 lít`, or `600 g` + `2 cái` -> `600 g + 2 cái`).
String formatGroupedQuantities(List<PantryItem> lots, AppL10n l10n) {
  var hasMass = false;
  var massGrams = 0.0;
  var hasVolume = false;
  var volumeMl = 0.0;
  final otherTotals = <MeasurementUnit, double>{};
  final otherAllCooked = <MeasurementUnit, bool>{};

  for (final item in lots) {
    switch (item.unit) {
      case MeasurementUnit.gram:
        hasMass = true;
        massGrams += item.quantity;
      case MeasurementUnit.kilogram:
        hasMass = true;
        massGrams += item.quantity * 1000;
      case MeasurementUnit.milliliter:
        hasVolume = true;
        volumeMl += item.quantity;
      case MeasurementUnit.liter:
        hasVolume = true;
        volumeMl += item.quantity * 1000;
      default:
        otherTotals[item.unit] = (otherTotals[item.unit] ?? 0) + item.quantity;
        otherAllCooked[item.unit] =
            (otherAllCooked[item.unit] ?? true) &&
            item.source == PantrySource.cooked;
    }
  }

  final parts = <String>[];
  if (hasMass) {
    parts.add(
      massGrams >= 1000
          ? formatQuantity(massGrams / 1000, MeasurementUnit.kilogram, decimals: 3)
          : formatQuantity(massGrams, MeasurementUnit.gram, decimals: 3),
    );
  }
  if (hasVolume) {
    parts.add(
      volumeMl >= 1000
          ? formatQuantity(volumeMl / 1000, MeasurementUnit.liter, decimals: 3)
          : formatQuantity(volumeMl, MeasurementUnit.milliliter, decimals: 3),
    );
  }
  for (final entry in otherTotals.entries) {
    if (entry.key == MeasurementUnit.piece &&
        (otherAllCooked[entry.key] ?? false) &&
        entry.value % 1 == 0) {
      parts.add(l10n.servingsCount(entry.value.toInt()));
    } else {
      parts.add(formatQuantity(entry.value, entry.key, decimals: 3));
    }
  }

  return parts.join(' + ');
}
