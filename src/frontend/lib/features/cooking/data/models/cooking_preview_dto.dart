import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:sweepfood/features/cooking/domain/entities/cooking_preview.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';

part 'cooking_preview_dto.freezed.dart';
part 'cooking_preview_dto.g.dart';

@freezed
abstract class ProposedDeductionDto with _$ProposedDeductionDto {
  const ProposedDeductionDto._();

  const factory ProposedDeductionDto({
    @JsonKey(name: 'recipe_ingredient_id') required String recipeIngredientId,
    @JsonKey(name: 'batch_id') required String batchId,
    required double quantity,
    required String unit,
    @JsonKey(name: 'master_ingredient_id') String? masterIngredientId,
  }) = _ProposedDeductionDto;

  factory ProposedDeductionDto.fromJson(Map<String, dynamic> json) =>
      _$ProposedDeductionDtoFromJson(json);

  ProposedDeduction toEntity() => ProposedDeduction(
    recipeIngredientId: recipeIngredientId,
    batchId: batchId,
    quantity: quantity,
    unit: _previewUnit(unit),
    masterIngredientId: masterIngredientId,
  );
}

@freezed
abstract class MissingIngredientPreviewDto with _$MissingIngredientPreviewDto {
  const MissingIngredientPreviewDto._();

  const factory MissingIngredientPreviewDto({
    @JsonKey(name: 'recipe_ingredient_id') required String recipeIngredientId,
    @JsonKey(name: 'ingredient_name') required String ingredientName,
    @JsonKey(name: 'missing_quantity') required double missingQuantity,
    required String unit,
  }) = _MissingIngredientPreviewDto;

  factory MissingIngredientPreviewDto.fromJson(Map<String, dynamic> json) =>
      _$MissingIngredientPreviewDtoFromJson(json);

  MissingIngredientPreview toEntity() => MissingIngredientPreview(
    recipeIngredientId: recipeIngredientId,
    ingredientName: ingredientName,
    missingQuantity: missingQuantity,
    unit: _previewUnit(unit),
  );
}

/// `POST /cooking/preview` response. See `docs/api-contract.md` §6.
@freezed
abstract class CookingPreviewResponseDto with _$CookingPreviewResponseDto {
  const CookingPreviewResponseDto._();

  const factory CookingPreviewResponseDto({
    @JsonKey(name: 'recipe_id') required String recipeId,
    @JsonKey(name: 'recipe_name') required String recipeName,
    required double servings,
    @JsonKey(name: 'scaled_ingredients')
    @Default(<Map<String, dynamic>>[])
    List<Map<String, dynamic>> scaledIngredients,
    @JsonKey(name: 'proposed_deductions')
    @Default(<ProposedDeductionDto>[])
    List<ProposedDeductionDto> proposedDeductions,
    @JsonKey(name: 'missing_ingredients')
    @Default(<MissingIngredientPreviewDto>[])
    List<MissingIngredientPreviewDto> missingIngredients,
  }) = _CookingPreviewResponseDto;

  factory CookingPreviewResponseDto.fromJson(Map<String, dynamic> json) {
    for (final key in ['scaled_ingredients', 'proposed_deductions', 'missing_ingredients']) {
      if (json[key] is! List) throw FormatException('Missing preview field: $key');
    }
    return _$CookingPreviewResponseDtoFromJson(json);
  }

  CookingPreview toEntity(String mealPlanItemId) => CookingPreview(
    mealPlanItemId: mealPlanItemId,
    recipeId: recipeId,
    recipeName: recipeName,
    servings: servings,
    scaledIngredients: [
      for (final ingredient in scaledIngredients)
        ScaledPreviewIngredient(
          recipeIngredientId: ingredient['recipe_ingredient_id'] as String? ?? '',
          ingredientName: ingredient['ingredient_name'] as String? ?? '',
          quantity: _nullableDouble(ingredient['required_quantity']),
          unit: _previewUnit(ingredient['unit'] as String? ?? ''),
          displayQuantity: _nullableDouble(ingredient['display_quantity']),
          displayUnit: ingredient['display_unit'] as String?,
        ),
    ],
    proposedDeductions: [for (final d in proposedDeductions) d.toEntity()],
    missingIngredients: [for (final m in missingIngredients) m.toEntity()],
  );
}

double? _nullableDouble(Object? value) => switch (value) {
  num number => number.toDouble(),
  String text => double.tryParse(text),
  _ => null,
};

MeasurementUnit _previewUnit(String value) {
  final token = value.trim().toUpperCase();
  for (final unit in MeasurementUnit.values) {
    if (unit.wire.toUpperCase() == token || unit.backendWire == token) {
      if (unit == MeasurementUnit.other || token == 'OTHER') break;
      return unit;
    }
  }
  throw const FormatException('Unknown cooking preview unit');
}
