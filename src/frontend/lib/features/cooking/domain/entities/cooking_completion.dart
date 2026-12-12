import 'package:sweepfood/features/cooking/domain/entities/cooking_history.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';

/// Persisted server receipt. A preview is never evidence of stock consumed.
class CookingCompletion {
  const CookingCompletion({
    required this.sessionId,
    required this.consumptions,
    required this.balances,
  });

  final String sessionId;
  final List<CookingConsumption> consumptions;
  final List<CookingBatchBalance> balances;
}

class CookingBatchBalance {
  const CookingBatchBalance({
    required this.batchId,
    required this.quantity,
    required this.unit,
  });

  final String batchId;
  final double quantity;
  final MeasurementUnit unit;
}
