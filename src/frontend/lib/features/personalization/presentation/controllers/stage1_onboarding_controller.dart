import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sweepfood/features/personalization/domain/entities/meal_plan_profile.dart';
import 'package:sweepfood/features/personalization/domain/entities/personalization_enums.dart';
import 'package:sweepfood/features/personalization/domain/services/nutrition_calculator.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/personalization_controller.dart';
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

  static const int totalSteps = 4;

  final int step;
  final StepDirection direction;
  final BiometricsProfile biometrics;
  final DietaryPreference diet;
  final List<HealthCondition> healthConditions;
  final List<AllergyGroup> allergies;
  final bool isSaving;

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

final stage1OnboardingControllerProvider =
    NotifierProvider.autoDispose<Stage1OnboardingController, Stage1OnboardingState>(
      Stage1OnboardingController.new,
    );

class Stage1OnboardingController extends Notifier<Stage1OnboardingState> {
  SafetyEditBase? _base;
  late PersonalizationState _initial;
  @override
  Stage1OnboardingState build() {
    _base = ref.read(safetySyncControllerProvider.notifier).captureBase();
    final current = ref.read(personalizationControllerProvider);
    _initial = current;
    return Stage1OnboardingState(
      biometrics: current.mealPlan.biometrics,
      diet: current.nutrition.diet,
      healthConditions: current.nutrition.healthConditions,
      allergies: current.nutrition.allergies,
    );
  }

  void setSex(BiologicalSex sex) => state = state.copyWith(
    biometrics: state.biometrics.copyWith(sex: sex),
  );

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
    if (state.step < Stage1OnboardingState.totalSteps - 1) {
      state = state.copyWith(
        step: state.step + 1,
        direction: StepDirection.forward,
      );
    }
  }

  void prevStep() {
    if (state.step > 0) {
      state = state.copyWith(
        step: state.step - 1,
        direction: StepDirection.backward,
      );
    }
  }

  Future<bool> submit({bool skipped = false}) async {
    if (state.isSaving) return false;
    state = state.copyWith(isSaving: true);
    try {

    final base = _initial;
    if (skipped) {
      final synced = await ref
          .read(personalizationControllerProvider.notifier)
          .saveStage1(
            base: _base,
            personalization: base.personalization,
            nutrition: base.nutrition,
          );
      return synced;
    }
    final chosenDiet = state.diet;
    final derivedGoal = switch (chosenDiet) {
      DietaryPreference.lowCalorie => PrimaryGoal.loseWeight,
      DietaryPreference.highProtein => PrimaryGoal.buildMuscle,
      _ => PrimaryGoal.reduceWaste,
    };

    final pers = base.personalization.copyWith(primaryGoal: derivedGoal);
    final nutrition = base.nutrition.copyWith(
      diet: chosenDiet,
      healthConditions: state.healthConditions,
      allergies: state.allergies,
    );

    final computed = NutritionCalculator.computeTargets(
      sex: state.biometrics.sex,
      age: state.biometrics.age,
      heightCm: state.biometrics.heightCm,
      weightKg: state.biometrics.weightKg,
      activity: state.biometrics.activityLevel,
      goal: derivedGoal,
    );
    final initialTargets = NutritionTargets(
      dailyKcal: computed.dailyKcal,
      dailyProteinG: computed.dailyProteinG,
    );

    final synced = await ref
        .read(personalizationControllerProvider.notifier)
        .saveStage1(
          base: _base,
          personalization: pers,
          nutrition: nutrition,
          biometrics: state.biometrics,
          targets: initialTargets,
        );
    return synced;
    } finally {
      if (ref.mounted) state = state.copyWith(isSaving: false);
    }
  }
}
