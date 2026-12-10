import 'package:sweepfood/shared/domain/measurement_unit.dart';

/// A minimum shopping quantity, independent of recipe visits or button presses.
class CartTarget {
  CartTarget(String name, double amount, MeasurementUnit source)
    : name = name.trim(),
      unit = source.isWeight
          ? MeasurementUnit.gram
          : source.isVolume
          ? MeasurementUnit.milliliter
          : source,
      quantity = amount * factor(source);

  final String name;
  final double quantity;
  final MeasurementUnit unit;
  (String, MeasurementUnit) get key => (name.toLowerCase(), unit);

  static double factor(MeasurementUnit unit) =>
      unit == MeasurementUnit.kilogram || unit == MeasurementUnit.liter
      ? 1000
      : 1;

  // Preserve mock-only units rather than merging boxes and bunches as OTHER.
  Map<String, dynamic> toJson() => {
    'name': name,
    'quantity': quantity,
    'unit': unit.backendWire == 'OTHER' ? unit.wire : unit.backendWire,
  };

  static Map<(String, MeasurementUnit), CartTarget> totals(
    Iterable<CartTarget> lines,
  ) {
    final result = <(String, MeasurementUnit), CartTarget>{};
    for (final line in lines) {
      final previous = result[line.key];
      result[line.key] = previous == null
          ? line
          : CartTarget(line.name, previous.quantity + line.quantity, line.unit);
    }
    return result;
  }
}
