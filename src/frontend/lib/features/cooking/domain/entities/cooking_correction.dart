import 'package:sweepfood/shared/domain/measurement_unit.dart';

class CookingCorrection {
  const CookingCorrection({
    required this.original,
    required this.current,
    required this.stock,
    required this.unit,
  });
  final double original;
  final double current;
  final double stock;
  final MeasurementUnit unit;
}
