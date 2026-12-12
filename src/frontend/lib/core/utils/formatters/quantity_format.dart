import 'package:sweepfood/shared/domain/measurement_unit.dart';

/// "500 g", "1 bó", "3 quả", "1,5 kg". Drops a trailing `.0`, uses a comma
/// decimal separator (vi convention).
String formatQuantity(num value, MeasurementUnit unit, {int decimals = 1}) {
  final n = value != 0 && value.abs() < 0.001
      ? value.toString()
      : value
            .toStringAsFixed(value.abs() < 0.1 ? 3 : decimals)
            .replaceFirst(RegExp(r'\.?0+$'), '');
  return '${n.replaceAll('.', ',')} ${unit.label}';
}

String formatSavedMass(double kg) => kg < 1
    ? formatQuantity(kg * 1000, MeasurementUnit.gram)
    : formatQuantity(kg, MeasurementUnit.kilogram, decimals: 3);
