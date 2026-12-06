import 'package:sweepfood/shared/domain/safety_diagnostic.dart';

class SafetyDiagnosticDto {
  const SafetyDiagnosticDto(this.json);

  final Map<String, dynamic> json;

  factory SafetyDiagnosticDto.fromJson(Map<String, dynamic> json) =>
      SafetyDiagnosticDto(json);

  SafetyDiagnostic toEntity() => SafetyDiagnostic(
    recipeId: json['recipe_id'] as String,
    decisions: (json['decisions'] as List).map((raw) {
      final decision = Map<String, dynamic>.from(raw as Map);
      return RestrictionDecision(
        restrictionType: decision['restriction_type'] as String,
        restriction: decision['restriction'] as String,
        status: decision['status'] as String,
        reason: decision['reason'] as String,
        ingredientId: decision['ingredient_id'] as String?,
        ingredientField: decision['ingredient_field'] as String?,
        ingredientText: decision['ingredient_text'] as String?,
      );
    }).toList(growable: false),
  );
}
