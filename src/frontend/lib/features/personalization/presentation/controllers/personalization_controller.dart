import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/features/personalization/domain/entities/meal_plan_profile.dart';
import 'package:sweepfood/features/personalization/domain/entities/personalization_profile.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/safety_sync_controller.dart';
import 'package:sweepfood/shared/domain/nutrition_profile.dart';

part 'personalization_controller.g.dart';

@immutable
class PersonalizationState {
  const PersonalizationState({
    this.personalization = const PersonalizationProfile(),
    this.mealPlan = const MealPlanProfile(),
    this.nutrition = const NutritionProfile(),
  });

  final PersonalizationProfile personalization;
  final MealPlanProfile mealPlan;
  final NutritionProfile nutrition;

  PersonalizationState copyWith({
    PersonalizationProfile? personalization,
    MealPlanProfile? mealPlan,
    NutritionProfile? nutrition,
  }) {
    return PersonalizationState(
      personalization: personalization ?? this.personalization,
      mealPlan: mealPlan ?? this.mealPlan,
      nutrition: nutrition ?? this.nutrition,
    );
  }
}

@Riverpod(keepAlive: true)
class PersonalizationController extends _$PersonalizationController {
  @override
  PersonalizationState build() {
    final user = ref.watch(sessionControllerProvider).asData?.value?.user;
    if (user == null) {
      return const PersonalizationState();
    }

    final remotePers = PersonalizationProfile.fromPreferencesMap(user.rawPreferences);
    final remoteMeal = MealPlanProfile.fromPreferencesMap(user.rawPreferences);
    return PersonalizationState(
      personalization: remotePers,
      mealPlan: remoteMeal,
      nutrition: user.nutritionProfile,
    );
  }

  /// Returns true only when the server confirms the conditional update.
  Future<bool> saveStage1({
    required PersonalizationProfile personalization,
    required NutritionProfile nutrition,
    BiometricsProfile? biometrics,
    NutritionTargets? targets,
    required SafetyEditBase? base,
  }) async {
    final updatedPers = personalization.copyWith(
      onboardingCompletedAt:
          personalization.onboardingCompletedAt ?? DateTime.now().toUtc(),
    );
    final updatedMealPlan = state.mealPlan.copyWith(
      biometrics: biometrics ?? state.mealPlan.biometrics,
      targets: targets ?? state.mealPlan.targets,
    );
    if (base == null) return false;
    final patch = <String, dynamic>{
      ...changedNutritionPreferences(base, nutrition),
      'personalization_v1': updatedPers.toPreferencesMap(),
      if (biometrics != null || targets != null)
        'meal_plan_profile': updatedMealPlan.toPreferencesMap(),
    };

    return ref.read(safetySyncControllerProvider.notifier).submit(base, patch);
  }

  /// Conditionally saves the completed weekly meal-plan setup.
  Future<bool> saveStage2({
    required MealPlanProfile mealPlan,
    required PersonalizationProfile personalization,
    required NutritionProfile nutrition,
    required SafetyEditBase? base,
  }) async {
    final completedMealPlan = mealPlan.copyWith(
      completed: true,
      completedAt: mealPlan.completedAt ?? DateTime.now().toUtc(),
    );
    if (base == null) return false;

    final patch = <String, dynamic>{
      ...changedNutritionPreferences(base, nutrition),
      'personalization_v1': personalization.toPreferencesMap(),
      'meal_plan_profile': completedMealPlan.toPreferencesMap(),
    };

    return ref.read(safetySyncControllerProvider.notifier).submit(base, patch);
  }
}
