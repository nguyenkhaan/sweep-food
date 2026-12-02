import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:sweepfood/core/utils/logger.dart';
import 'package:sweepfood/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/features/home/presentation/controllers/home_controller.dart';
import 'package:sweepfood/features/onboarding/presentation/controllers/onboarding_controller.dart';
import 'package:sweepfood/features/personalization/data/personalization_repository.dart';
import 'package:sweepfood/features/personalization/domain/entities/meal_plan_profile.dart';
import 'package:sweepfood/features/personalization/domain/entities/personalization_profile.dart';
import 'package:sweepfood/features/suggestions/presentation/controllers/suggestion_list_controller.dart';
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

    final repo = ref.read(personalizationRepositoryProvider);
    final cached = repo.readCache(user.id);
    final remotePers = PersonalizationProfile.fromPreferencesMap(
      user.rawPreferences,
    );
    final remoteMeal = MealPlanProfile.fromPreferencesMap(user.rawPreferences);

    final hasRemotePers = user.rawPreferences.containsKey('personalization_v1');
    final hasRemoteMeal = user.rawPreferences.containsKey('meal_plan_profile');

    return PersonalizationState(
      personalization:
          hasRemotePers ? remotePers : (cached?.personalization ?? remotePers),
      mealPlan: hasRemoteMeal ? remoteMeal : (cached?.mealPlan ?? remoteMeal),
      nutrition: user.nutritionProfile,
    );
  }

  /// Saves Stage 1 fast onboarding choices locally and syncs to `PATCH /users/profile`.
  /// Returns `true` if remote sync succeeded, `false` if saved locally (offline fallback).
  Future<bool> saveStage1({
    required PersonalizationProfile personalization,
    required NutritionProfile nutrition,
    BiometricsProfile? biometrics,
    NutritionTargets? targets,
  }) async {
    final updatedPers = personalization.copyWith(
      onboardingCompletedAt:
          personalization.onboardingCompletedAt ?? DateTime.now().toUtc(),
    );
    final updatedMealPlan = state.mealPlan.copyWith(
      biometrics: biometrics ?? state.mealPlan.biometrics,
      targets: targets ?? state.mealPlan.targets,
    );
    state = state.copyWith(
      personalization: updatedPers,
      nutrition: nutrition,
      mealPlan: updatedMealPlan,
    );

    await ref
        .read(dietaryPreferenceControllerProvider.notifier)
        .set(nutrition.diet, syncRemote: false);

    final user = ref.read(sessionControllerProvider).asData?.value?.user;
    if (user == null) return false;

    await ref.read(personalizationRepositoryProvider).writeCache(
      user.id,
      personalization: updatedPers,
      mealPlan: updatedMealPlan,
    );

    final patch = <String, dynamic>{
      ...nutrition.toPreferencesMap(),
      'personalization_v1': updatedPers.toPreferencesMap(),
      if (biometrics != null || targets != null)
        'meal_plan_profile': updatedMealPlan.toPreferencesMap(),
    };

    final result = await ref
        .read(authRepositoryProvider)
        .updateProfile(preferences: patch);
    if (!ref.mounted) return true;

    return result.fold(
      (failure) {
        log.w('Stage 1 remote sync failed (kept locally): ${failure.message}');
        return false;
      },
      (updatedUser) {
        ref
            .read(sessionControllerProvider.notifier)
            .applyUpdatedUser(updatedUser);
        ref
          ..invalidate(suggestionListControllerProvider)
          ..invalidate(homeDashboardProvider);
        return true;
      },
    );
  }

  /// Saves Stage 2 deep weekly meal-plan setup locally and syncs to `PATCH /users/profile`.
  Future<bool> saveStage2({
    required MealPlanProfile mealPlan,
    required PersonalizationProfile personalization,
    required NutritionProfile nutrition,
  }) async {
    final completedMealPlan = mealPlan.copyWith(
      completed: true,
      completedAt: mealPlan.completedAt ?? DateTime.now().toUtc(),
    );
    state = state.copyWith(
      mealPlan: completedMealPlan,
      personalization: personalization,
      nutrition: nutrition,
    );

    final user = ref.read(sessionControllerProvider).asData?.value?.user;
    if (user == null) return false;

    await ref.read(personalizationRepositoryProvider).writeCache(
      user.id,
      personalization: personalization,
      mealPlan: completedMealPlan,
    );

    final patch = <String, dynamic>{
      ...nutrition.toPreferencesMap(),
      'personalization_v1': personalization.toPreferencesMap(),
      'meal_plan_profile': completedMealPlan.toPreferencesMap(),
    };

    final result = await ref
        .read(authRepositoryProvider)
        .updateProfile(preferences: patch);
    if (!ref.mounted) return true;

    return result.fold(
      (failure) {
        log.w('Stage 2 remote sync failed (kept locally): ${failure.message}');
        return false;
      },
      (updatedUser) {
        ref
            .read(sessionControllerProvider.notifier)
            .applyUpdatedUser(updatedUser);
        ref.invalidate(suggestionListControllerProvider);
        return true;
      },
    );
  }
}
