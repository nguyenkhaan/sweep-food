import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sweepfood/features/personalization/domain/entities/meal_plan_profile.dart';
import 'package:sweepfood/features/personalization/domain/entities/personalization_enums.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/personalization_controller.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/stage2_meal_plan_wizard_controller.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/safety_sync_controller.dart';
import 'package:sweepfood/shared/domain/dietary_preference.dart';
import 'package:sweepfood/shared/domain/nutrition_profile.dart';

@immutable
class Stage1OnboardingState {
  const Stage1OnboardingState({
    this.step = 0,
    this.direction = StepDirection.forward,
    this.biometrics = const BiometricsProfile(),
    this.diet = DietaryPreference.balanced,
    this.healthConditions = const <HealthCondition>[],
    this.allergies = const <AllergyGroup>[],
    this.isSaving = false,
  });

  static const int totalSteps = 9;

  final int step;
  final StepDirection direction;
  final BiometricsProfile biometrics;
  final DietaryPreference diet;
  final List<HealthCondition> healthConditions;
  final List<AllergyGroup> allergies;
  final bool isSaving;

  PrimaryGoal get goal => switch (diet) {
    DietaryPreference.lowCalorie => PrimaryGoal.loseWeight,
    DietaryPreference.highProtein => PrimaryGoal.buildMuscle,
    _ => PrimaryGoal.reduceWaste,
  };

  Stage1OnboardingState copyWith({
    int? step,
    StepDirection? direction,
    BiometricsProfile? biometrics,
    DietaryPreference? diet,
    List<HealthCondition>? healthConditions,
    List<AllergyGroup>? allergies,
    bool? isSaving,
  }) {
    return Stage1OnboardingState(
      step: step ?? this.step,
      direction: direction ?? this.direction,
      biometrics: biometrics ?? this.biometrics,
      diet: diet ?? this.diet,
      healthConditions: healthConditions ?? this.healthConditions,
      allergies: allergies ?? this.allergies,
      isSaving: isSaving ?? this.isSaving,
    );
  }
}

enum FoodProfileSection {
  health(2),
  allergies(3),
  targets(5),
  ingredients(6),
  schedule(7),
  repeat(8);

  const FoodProfileSection(this.step);
  final int step;
}

final stage1OnboardingControllerProvider =
    NotifierProvider.autoDispose<
      Stage1OnboardingController,
      Stage1OnboardingState
    >(Stage1OnboardingController.new);

class Stage1OnboardingController extends Notifier<Stage1OnboardingState> {
  SafetyEditBase? _base;
  late PersonalizationState _initial;
  bool _skipWeekly = false;
  int _firstStep = 0;
  @override
  Stage1OnboardingState build() {
    _base = ref.read(safetySyncControllerProvider.notifier).captureBase();
    final current = ref.read(personalizationControllerProvider);
    _initial = current;
    final dietaryDone =
        _base != null &&
        NutritionProfile.hasConfirmedReview(_base!.preferences);
    _firstStep = dietaryDone && !current.mealPlan.completed ? 4 : 0;
    _skipWeekly = !dietaryDone && current.mealPlan.completed;
    return Stage1OnboardingState(
      step: _firstStep,
      biometrics: current.mealPlan.biometrics,
      diet: current.nutrition.diet,
      healthConditions: current.nutrition.healthConditions,
      allergies: current.nutrition.allergies,
    );
  }

  void setSex(BiologicalSex sex) =>
      state = state.copyWith(biometrics: state.biometrics.copyWith(sex: sex));

  void setAge(int age) => state = state.copyWith(
    biometrics: state.biometrics.copyWith(
      age: age.clamp(BiometricsProfile.minAge, BiometricsProfile.maxAge),
    ),
  );

  void setHeightCm(int cm) => state = state.copyWith(
    biometrics: state.biometrics.copyWith(
      heightCm: cm.clamp(
        BiometricsProfile.minHeightCm,
        BiometricsProfile.maxHeightCm,
      ),
    ),
  );

  void setWeightKg(int kg) => state = state.copyWith(
    biometrics: state.biometrics.copyWith(
      weightKg: kg.clamp(
        BiometricsProfile.minWeightKg,
        BiometricsProfile.maxWeightKg,
      ),
    ),
  );

  void selectDiet(DietaryPreference diet) {
    state = state.copyWith(diet: diet);
  }

  void toggleHealthCondition(HealthCondition condition) {
    final next = List<HealthCondition>.from(state.healthConditions);
    if (next.contains(condition)) {
      next.remove(condition);
    } else {
      next.add(condition);
    }
    state = state.copyWith(healthConditions: next);
  }

  void toggleAllergy(AllergyGroup allergy) {
    final next = List<AllergyGroup>.from(state.allergies);
    if (next.contains(allergy)) {
      next.remove(allergy);
    } else {
      next.add(allergy);
    }
    state = state.copyWith(allergies: next);
  }

  void clearAllergies() {
    state = state.copyWith(allergies: const <AllergyGroup>[]);
  }

  void nextStep() {
    final last = _skipWeekly ? 3 : Stage1OnboardingState.totalSteps - 1;
    if (state.step >= last) return;
    if (state.step == 3) {
      final weekly = ref.read(stage2MealPlanWizardControllerProvider.notifier);
      weekly.updateBiometrics(state.biometrics, state.goal);
    }
    state = state.copyWith(
      step: state.step + 1,
      direction: StepDirection.forward,
    );
  }

  void prevStep() {
    if (state.step > _firstStep) {
      state = state.copyWith(
        step: state.step - 1,
        direction: StepDirection.backward,
      );
    }
  }

  bool get isLastStep => state.step == (_skipWeekly ? 3 : 8);
  bool get isFirstStep => state.step == _firstStep;
  int get displayedSteps => _skipWeekly ? 4 : Stage1OnboardingState.totalSteps;
  bool get canEditSection =>
      _initial.mealPlan.completed &&
      _base != null &&
      NutritionProfile.hasConfirmedReview(_base!.preferences);

  Future<bool> submit({bool skipped = false}) async {
    if (state.isSaving) return false;
    if (skipped) return true;
    state = state.copyWith(isSaving: true);
    try {
      final weekly = ref.read(stage2MealPlanWizardControllerProvider);
      final goal = state.goal;
      final personalization = _initial.personalization.copyWith(
        primaryGoal: goal,
        cookingStyles: weekly.cookingStyles,
        lovedIngredients: weekly.lovedIngredients,
      );
      final nutrition = _initial.nutrition.copyWith(
        diet: state.diet,
        healthConditions: state.healthConditions,
        allergies: state.allergies,
        dislikedIngredients: weekly.dislikedIngredients,
      );
      final mealPlan = _initial.mealPlan.copyWith(
        biometrics: _skipWeekly ? state.biometrics : weekly.biometrics,
        targets: weekly.targets,
        schedule: weekly.schedule,
      );
      return await ref
          .read(personalizationControllerProvider.notifier)
          .saveProfile(
            base: _base,
            personalization: personalization,
            nutrition: nutrition,
            mealPlan: mealPlan,
          );
    } finally {
      if (ref.mounted) state = state.copyWith(isSaving: false);
    }
  }
}
