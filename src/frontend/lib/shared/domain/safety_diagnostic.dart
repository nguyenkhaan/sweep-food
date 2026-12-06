/// Decisions for one evaluated recipe, not a safety certification.
class SafetyDiagnostic {
  const SafetyDiagnostic({required this.recipeId, required this.decisions});

  final String recipeId;
  final List<RestrictionDecision> decisions;
}

class RestrictionDecision {
  const RestrictionDecision({
    required this.restrictionType,
    required this.restriction,
    required this.status,
    required this.reason,
    this.ingredientId,
    this.ingredientField,
    this.ingredientText,
  });

  final String restrictionType;
  final String restriction;
  final String status;
  final String reason;
  final String? ingredientId;
  final String? ingredientField;
  final String? ingredientText;
}
