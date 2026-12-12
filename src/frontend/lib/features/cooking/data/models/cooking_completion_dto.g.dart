// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'cooking_completion_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_CookingCompletionDto _$CookingCompletionDtoFromJson(
  Map<String, dynamic> json,
) => _CookingCompletionDto(
  session: CookingSessionDto.fromJson(json['session'] as Map<String, dynamic>),
  consumptions: (json['consumptions'] as List<dynamic>)
      .map((e) => CookingConsumptionDto.fromJson(e as Map<String, dynamic>))
      .toList(),
  balances: (json['updated_batches'] as List<dynamic>)
      .map((e) => CookingBatchBalanceDto.fromJson(e as Map<String, dynamic>))
      .toList(),
);

Map<String, dynamic> _$CookingCompletionDtoToJson(
  _CookingCompletionDto instance,
) => <String, dynamic>{
  'session': instance.session,
  'consumptions': instance.consumptions,
  'updated_batches': instance.balances,
};

_CookingBatchBalanceDto _$CookingBatchBalanceDtoFromJson(
  Map<String, dynamic> json,
) => _CookingBatchBalanceDto(
  batchId: json['inventory_batch_id'] as String,
  quantity: (json['current_quantity'] as num).toDouble(),
  unit: json['unit'] as String,
);

Map<String, dynamic> _$CookingBatchBalanceDtoToJson(
  _CookingBatchBalanceDto instance,
) => <String, dynamic>{
  'inventory_batch_id': instance.batchId,
  'current_quantity': instance.quantity,
  'unit': instance.unit,
};
