import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sweepfood/core/network/api_client.dart';
import 'package:sweepfood/core/network/api_paths.dart';
import 'package:sweepfood/core/network/api_result.dart';
import 'package:sweepfood/core/network/network_providers.dart';
import 'package:sweepfood/core/utils/result.dart';
import 'package:sweepfood/features/meal_plan/data/datasources/meal_plan_remote_data_source.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_entry.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_proposal.dart';
import 'package:sweepfood/shared/data/safety_diagnostic_dto.dart';

final mealPlanProposalRepositoryProvider = Provider<MealPlanProposalRepository>(
  (ref) => MealPlanProposalRepository(ref.watch(apiClientProvider)),
);

class MealPlanProposalRepository {
  const MealPlanProposalRepository(this._api);
  final ApiClient _api;

  Future<Result<MealPlanProposal>> generate(
    DateTime weekStart,
    int servings, {
    List<String>? slots,
    List<DateTime>? plannedDates,
    String? repeatPreference,
    int? targetDailyKcal,
    int? targetDailyProteinG,
    List<String>? cookingStyles,
    List<String>? lovedIngredients,
    bool? breakfastSelfManaged,
    String? lunchStyle,
    bool slotChoices = false,
    String? replacingItemId,
  }) =>
      runGuarded(() async {
        final response = await _api.post(ApiPaths.mealPlanProposals, body: {
          'starts_on': MealPlanRemoteDataSource.dateOnly(weekStart),
          'days': slotChoices ? 1 : 7,
          if (slotChoices) 'slot_choices': true,
          if (replacingItemId != null) 'replacing_item_id': replacingItemId,
          'slots': slots ?? [MealSlot.breakfast.wire, MealSlot.lunch.wire, MealSlot.dinner.wire],
          'servings': servings,
          if (plannedDates != null && plannedDates.isNotEmpty)
            'planned_dates': [for (final d in plannedDates) MealPlanRemoteDataSource.dateOnly(d)],
          if (repeatPreference != null) 'repeat_preference': repeatPreference,
          if (targetDailyKcal != null) 'target_daily_kcal': targetDailyKcal,
          if (targetDailyProteinG != null) 'target_daily_protein_g': targetDailyProteinG,
          if (cookingStyles != null && cookingStyles.isNotEmpty) 'cooking_styles': cookingStyles,
          if (lovedIngredients != null && lovedIngredients.isNotEmpty) 'loved_ingredients': lovedIngredients,
          if (breakfastSelfManaged != null) 'breakfast_self_managed': breakfastSelfManaged,
          if (lunchStyle != null) 'lunch_style': lunchStyle,
        });
        final json = Map<String, dynamic>.from(response as Map);
        final items = (json['items'] as List).map((raw) {
          final item = Map<String, dynamic>.from(raw as Map);
          final slot = MealSlot.values.firstWhere((s) => s.wire == item['meal_slot']);
          return ProposedMeal(
            recipeId: item['recipe_id'] as String,
            recipeName: item['recipe_name'] as String,
            imageUrl: item['media_url'] as String?,
            date: DateTime.parse(item['planned_for'] as String),
            slot: slot,
            servings: (item['servings'] as num).toDouble(),
            missingIngredients: item['missing_ingredients'] as int?,
          );
        }).toList(growable: false);
        return MealPlanProposal(
          status: json['status'] as String,
          items: items,
          warnings: (json['warnings'] as List).cast<String>(),
          safetyDiagnostic: json['safety_diagnostic'] is Map
              ? SafetyDiagnosticDto.fromJson(Map<String, dynamic>.from(json['safety_diagnostic'] as Map)).toEntity()
              : null,
        );
      });

  Future<Result<void>> confirm(String planId, MealPlanProposal proposal) => guardVoid(() async {
    await _api.post(ApiPaths.mealPlanProposalItems(planId), body: {
      'items': [for (final item in proposal.items) item.toJson()],
    });
  });
}
