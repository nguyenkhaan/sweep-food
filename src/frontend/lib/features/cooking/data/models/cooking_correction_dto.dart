import 'package:sweepfood/features/cooking/domain/entities/cooking_correction.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';

class CookingCorrectionDto {
  const CookingCorrectionDto(this.json);
  final Map<String, dynamic> json;
  CookingCorrection toEntity() => CookingCorrection(
    original: (json['original_quantity'] as num).toDouble(),
    current: (json['corrected_quantity'] as num).toDouble(),
    stock: (json['current_stock'] as num).toDouble(),
    unit: MeasurementUnit.fromWire(json['unit'] as String),
  );
}
