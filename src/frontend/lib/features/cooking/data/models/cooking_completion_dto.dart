import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:sweepfood/features/cooking/data/models/cooking_history_dto.dart';
import 'package:sweepfood/features/cooking/domain/entities/cooking_completion.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';

part 'cooking_completion_dto.freezed.dart';
part 'cooking_completion_dto.g.dart';

@freezed
abstract class CookingCompletionDto with _$CookingCompletionDto {
  const CookingCompletionDto._();
  const factory CookingCompletionDto({
    required CookingSessionDto session,
    required List<CookingConsumptionDto> consumptions,
    @JsonKey(name: 'updated_batches')
    required List<CookingBatchBalanceDto> balances,
  }) = _CookingCompletionDto;

  factory CookingCompletionDto.fromJson(Map<String, dynamic> json) =>
      _$CookingCompletionDtoFromJson(json);

  CookingCompletion toEntity() {
    if (session.status != 'COMPLETED') {
      throw const FormatException('Cooking was not confirmed');
    }
    final ids = balances.map((balance) => balance.batchId).toSet();
    if (ids.length != balances.length ||
        consumptions.any(
          (line) =>
              !ids.contains(line.inventoryBatchId) ||
              !line.quantity.isFinite ||
              line.quantity <= 0 ||
              MeasurementUnit.fromWire(line.unit) == MeasurementUnit.other,
        )) {
      throw const FormatException('Incomplete cooking receipt');
    }
    return CookingCompletion(
      sessionId: session.id,
      consumptions: List.unmodifiable(
        consumptions.map((item) => item.toEntity()),
      ),
      balances: List.unmodifiable(balances.map((item) => item.toEntity())),
    );
  }
}

@freezed
abstract class CookingBatchBalanceDto with _$CookingBatchBalanceDto {
  const CookingBatchBalanceDto._();
  const factory CookingBatchBalanceDto({
    @JsonKey(name: 'inventory_batch_id') required String batchId,
    @JsonKey(name: 'current_quantity') required double quantity,
    required String unit,
  }) = _CookingBatchBalanceDto;

  factory CookingBatchBalanceDto.fromJson(Map<String, dynamic> json) =>
      _$CookingBatchBalanceDtoFromJson(json);

  CookingBatchBalance toEntity() {
    final parsedUnit = MeasurementUnit.fromWire(unit);
    if (!quantity.isFinite ||
        quantity < 0 ||
        parsedUnit == MeasurementUnit.other) {
      throw const FormatException('Invalid cooking balance');
    }
    return CookingBatchBalance(
      batchId: batchId,
      quantity: quantity,
      unit: parsedUnit,
    );
  }
}
