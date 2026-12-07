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

  /// Saves both sections in one conditional preferences update.
  Future<bool> saveProfile({
    required PersonalizationProfile personalization,
    required NutritionProfile nutrition,
    required MealPlanProfile mealPlan,
    required SafetyEditBase? base,
  }) async {
    if (base == null) return false;
    final now = DateTime.now().toUtc();
    final patch = <String, dynamic>{
      ...changedNutritionPreferences(base, nutrition),
      NutritionProfile.reviewConfirmedKey: true,
      'personalization_v1': personalization.copyWith(
        onboardingCompletedAt: personalization.onboardingCompletedAt ?? now,
      ).toPreferencesMap(),
      'meal_plan_profile': mealPlan.copyWith(
        completed: true,
        completedAt: mealPlan.completedAt ?? now,
      ).toPreferencesMap(),
    };
    return ref.read(safetySyncControllerProvider.notifier).submit(base, patch);
  }
}
