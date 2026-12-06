import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sweepfood/features/personalization/domain/entities/meal_plan_profile.dart';
import 'package:sweepfood/features/personalization/domain/entities/personalization_enums.dart';
import 'package:sweepfood/features/personalization/domain/entities/personalization_profile.dart';
import 'package:sweepfood/features/personalization/domain/services/nutrition_calculator.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/personalization_controller.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/safety_sync_controller.dart';

@immutable
class Stage2WizardState {
  const Stage2WizardState({
    this.step = 0,
    this.direction = StepDirection.forward,
    this.usedNumbersShortcut = false,
    this.biometrics = const BiometricsProfile(),
    this.targets = const NutritionTargets(),
    this.cookingStyles = const <CookingStyle>[],
    this.lovedIngredients = const <String>[],
    this.dislikedIngredients = const <String>[],
    this.schedule = const MealPlanSchedule(),
    this.isSaving = false,
  });

  // Steps 0..4 are the 5 input steps; step 5 is Milestone Celebration (~~14~~ -> 1).
  static const int totalInputSteps = 5;
  static const int celebrationStep = 5;

  final int step;
  final StepDirection direction;
  final bool usedNumbersShortcut;
  final BiometricsProfile biometrics;
  final NutritionTargets targets;
  final List<CookingStyle> cookingStyles;
  final List<String> lovedIngredients;
  final List<String> dislikedIngredients;
  final MealPlanSchedule schedule;
  final bool isSaving;

  bool get isCelebration => step == celebrationStep;

  bool get canContinue => switch (step) {
    3 => schedule.activeMainSlotCount >= 1 && schedule.plannedWeekdays.isNotEmpty,
    _ => true,
  };

  Stage2WizardState copyWith({
    int? step,
    StepDirection? direction,
    bool? usedNumbersShortcut,
    BiometricsProfile? biometrics,
    NutritionTargets? targets,
    List<CookingStyle>? cookingStyles,
    List<String>? lovedIngredients,
    List<String>? dislikedIngredients,
    MealPlanSchedule? schedule,
    bool? isSaving,
  }) {
    return Stage2WizardState(
      step: step ?? this.step,
      direction: direction ?? this.direction,
      usedNumbersShortcut: usedNumbersShortcut ?? this.usedNumbersShortcut,
      biometrics: biometrics ?? this.biometrics,
      targets: targets ?? this.targets,
      cookingStyles: cookingStyles ?? this.cookingStyles,
      lovedIngredients: lovedIngredients ?? this.lovedIngredients,
      dislikedIngredients: dislikedIngredients ?? this.dislikedIngredients,
      schedule: schedule ?? this.schedule,
      isSaving: isSaving ?? this.isSaving,
    );
  }
}

final stage2MealPlanWizardControllerProvider = NotifierProvider.autoDispose<
  Stage2MealPlanWizardController,
  Stage2WizardState
>(Stage2MealPlanWizardController.new);

class Stage2MealPlanWizardController extends Notifier<Stage2WizardState> {
  SafetyEditBase? _base;
  late PersonalizationState _initial;
  @override
  Stage2WizardState build() {
    _base = ref.read(safetySyncControllerProvider.notifier).captureBase();
    final current = ref.read(personalizationControllerProvider);
    _initial = current;
    final bio = current.mealPlan.biometrics;
    final goal = current.personalization.primaryGoal;
    final computed = NutritionCalculator.computeTargets(
      sex: bio.sex,
      age: bio.age,
      heightCm: bio.heightCm,
      weightKg: bio.weightKg,
      activity: bio.activityLevel,
      goal: goal,
    );
    final initialTargets = current.mealPlan.completed
        ? current.mealPlan.targets
        : NutritionTargets(
            dailyKcal: computed.dailyKcal,
            dailyProteinG: computed.dailyProteinG,
          );

    return Stage2WizardState(
      biometrics: bio,
      targets: initialTargets,
      cookingStyles: current.personalization.cookingStyles,
      lovedIngredients: current.personalization.lovedIngredients,
      dislikedIngredients: current.nutrition.dislikedIngredients,
      schedule: current.mealPlan.schedule,
    );
  }

  void _recalculateTargetsIfAuto(BiometricsProfile nextBio) {
    if (state.targets.isCustomOverride) {
      state = state.copyWith(biometrics: nextBio);
      return;
    }
    final goal = ref.read(personalizationControllerProvider).personalization.primaryGoal;
    final computed = NutritionCalculator.computeTargets(
      sex: nextBio.sex,
      age: nextBio.age,
      heightCm: nextBio.heightCm,
      weightKg: nextBio.weightKg,
      activity: nextBio.activityLevel,
      goal: goal,
    );
    state = state.copyWith(
      biometrics: nextBio,
      targets: NutritionTargets(
        dailyKcal: computed.dailyKcal,
        dailyProteinG: computed.dailyProteinG,
        isCustomOverride: false,
      ),
    );
  }

  void setSex(BiologicalSex sex) =>
      _recalculateTargetsIfAuto(state.biometrics.copyWith(sex: sex));

  void setAge(int age) => _recalculateTargetsIfAuto(
    state.biometrics.copyWith(
      age: age.clamp(BiometricsProfile.minAge, BiometricsProfile.maxAge),
    ),
  );

  void setHeightCm(int cm) => _recalculateTargetsIfAuto(
    state.biometrics.copyWith(
      heightCm: cm.clamp(
        BiometricsProfile.minHeightCm,
        BiometricsProfile.maxHeightCm,
      ),
    ),
  );

  void setWeightKg(int kg) => _recalculateTargetsIfAuto(
    state.biometrics.copyWith(
      weightKg: kg.clamp(
        BiometricsProfile.minWeightKg,
        BiometricsProfile.maxWeightKg,
      ),
    ),
  );

  void setActivityLevel(ActivityLevel level) =>
      _recalculateTargetsIfAuto(state.biometrics.copyWith(activityLevel: level));

  void setCustomTargets({int? kcal, int? proteinG}) {
    state = state.copyWith(
      targets: state.targets.copyWith(
        dailyKcal: (kcal ?? state.targets.dailyKcal).clamp(
          NutritionTargets.minDailyKcal,
          NutritionTargets.maxDailyKcal,
        ),
        dailyProteinG: (proteinG ?? state.targets.dailyProteinG).clamp(
          NutritionTargets.minDailyProteinG,
          NutritionTargets.maxDailyProteinG,
        ),
        isCustomOverride: true,
      ),
    );
  }

  void resetTargetsToFormula() {
    final goal = ref.read(personalizationControllerProvider).personalization.primaryGoal;
    final computed = NutritionCalculator.computeTargets(
      sex: state.biometrics.sex,
      age: state.biometrics.age,
      heightCm: state.biometrics.heightCm,
      weightKg: state.biometrics.weightKg,
      activity: state.biometrics.activityLevel,
      goal: goal,
    );
    state = state.copyWith(
      usedNumbersShortcut: false,
      targets: NutritionTargets(
        dailyKcal: computed.dailyKcal,
        dailyProteinG: computed.dailyProteinG,
        isCustomOverride: false,
      ),
    );
  }

  void jumpToCustomTargets() {
    state = state.copyWith(
      step: 1,
      direction: StepDirection.forward,
      usedNumbersShortcut: true,
      targets: state.targets.copyWith(isCustomOverride: true),
    );
  }

  void toggleCookingStyle(CookingStyle style) {
    final next = List<CookingStyle>.from(state.cookingStyles);
    if (next.contains(style)) {
      next.remove(style);
    } else if (next.length < PersonalizationProfile.maxCookingStyles) {
      next.add(style);
    }
    state = state.copyWith(cookingStyles: next);
  }

  void addLovedIngredient(String raw) {
    final cleaned = raw.trim();
    if (cleaned.isEmpty) return;
    if (state.lovedIngredients.length >=
        PersonalizationProfile.maxLovedIngredients) {
      return;
    }
    if (state.lovedIngredients.any(
      (e) => e.toLowerCase() == cleaned.toLowerCase(),
    )) {
      return;
    }
    state = state.copyWith(
      lovedIngredients: [...state.lovedIngredients, cleaned],
    );
  }

  void removeLovedIngredient(String item) {
    state = state.copyWith(
      lovedIngredients:
          state.lovedIngredients.where((e) => e != item).toList(),
    );
  }

  void addDislikedIngredient(String raw) {
    final cleaned = raw.trim();
    if (cleaned.isEmpty || state.dislikedIngredients.length >= 50) return;
    if (state.dislikedIngredients.any(
      (e) => e.toLowerCase() == cleaned.toLowerCase(),
    )) {
      return;
    }
    state = state.copyWith(
      dislikedIngredients: [...state.dislikedIngredients, cleaned],
    );
  }

  void removeDislikedIngredient(String item) {
    state = state.copyWith(
      dislikedIngredients:
          state.dislikedIngredients.where((e) => e != item).toList(),
    );
  }

  void toggleMainMealSlot(String slotWire) {
    final next = List<String>.from(state.schedule.mealSlots);
    if (next.contains(slotWire)) {
      if (next.length <= 1) return; // keep at least 1 main meal
      next.remove(slotWire);
    } else {
      next.add(slotWire);
    }
    state = state.copyWith(
      schedule: state.schedule.copyWith(mealSlots: next),
    );
  }

  void setBreakfastOffReason(BreakfastOffReason reason) => state = state.copyWith(
    schedule: state.schedule.copyWith(breakfastOffReason: reason),
  );

  void setLunchStyle(LunchStyle style) => state = state.copyWith(
    schedule: state.schedule.copyWith(lunchStyle: style),
  );

  void setMorningSnack(bool value) => state = state.copyWith(
    schedule: state.schedule.copyWith(includeMorningSnack: value),
  );

  void setAfternoonSnack(bool value) => state = state.copyWith(
    schedule: state.schedule.copyWith(includeAfternoonSnack: value),
  );

  void toggleWeekday(int weekday) {
    final next = List<int>.from(state.schedule.plannedWeekdays);
    if (next.contains(weekday)) {
      if (next.length <= 1) return; // at least 1 day
      next.remove(weekday);
    } else {
      next.add(weekday);
      next.sort();
    }
    state = state.copyWith(
      schedule: state.schedule.copyWith(plannedWeekdays: next),
    );
  }

  void setStartOffsetDays(int offset) => state = state.copyWith(
    schedule: state.schedule.copyWith(startOffsetDays: offset.clamp(0, 6)),
  );

  void setRepeatPreference(RepeatPreference pref) => state = state.copyWith(
    schedule: state.schedule.copyWith(repeatPreference: pref),
  );

  void nextStep() {
    if (!state.canContinue) return;
    if (state.step < Stage2WizardState.celebrationStep) {
      state = state.copyWith(
        step: state.step + 1,
        direction: StepDirection.forward,
      );
    }
  }

  void prevStep() {
    if (state.step == 1 && state.usedNumbersShortcut) {
      state = state.copyWith(
        step: 0,
        direction: StepDirection.backward,
        usedNumbersShortcut: false,
      );
      return;
    }
    if (state.step > 0) {
      state = state.copyWith(
        step: state.step - 1,
        direction: StepDirection.backward,
      );
    }
  }

  Future<bool> submit() async {
    if (state.isSaving) return false;
    state = state.copyWith(isSaving: true);
    try {

    final base = _initial;
    final updatedPers = base.personalization.copyWith(
      cookingStyles: state.cookingStyles,
      lovedIngredients: state.lovedIngredients,
    );
    final updatedNutrition = base.nutrition.copyWith(
      dislikedIngredients: state.dislikedIngredients,
    );
    final mealPlan = MealPlanProfile(
      completed: true,
      completedAt: DateTime.now().toUtc(),
      mode: 'solo',
      biometrics: state.biometrics,
      targets: state.targets,
      schedule: state.schedule,
    );

    final synced = await ref
        .read(personalizationControllerProvider.notifier)
        .saveStage2(
          base: _base,
          mealPlan: mealPlan,
          personalization: updatedPers,
          nutrition: updatedNutrition,
        );
    return synced;
    } finally {
      if (ref.mounted) state = state.copyWith(isSaving: false);
    }
  }
}
