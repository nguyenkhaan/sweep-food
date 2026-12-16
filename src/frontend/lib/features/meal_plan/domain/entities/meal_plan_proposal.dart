import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_entry.dart';
import 'package:sweepfood/shared/domain/safety_diagnostic.dart';

class ProposedMeal {
  const ProposedMeal({
    required this.recipeId,
    required this.recipeName,
    required this.date,
    required this.slot,
    required this.servings,
    this.missingIngredients,
    this.imageUrl,
  });

  final String recipeId;
  final String recipeName;
  final String? imageUrl;
  final DateTime date;
  final MealSlot slot;
  final double servings;
  final int? missingIngredients;

  Map<String, Object> toJson() => {
    'recipe_id': recipeId,
    'planned_for': '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}',
    'meal_slot': slot.wire,
    'servings': servings,
  };
}

class MealPlanProposal {
  const MealPlanProposal({required this.status, required this.items, required this.warnings, this.safetyDiagnostic});

  final String status;
  final List<ProposedMeal> items;
  final List<String> warnings;
  final SafetyDiagnostic? safetyDiagnostic;

  bool get canConfirm => (status == 'FEASIBLE' || status == 'OPTIMAL') && items.isNotEmpty;

  bool hasElapsedMeal(DateTime now) =>
      items.any((item) => mealSlotHasPassed(item.date, item.slot, now: now));
}
