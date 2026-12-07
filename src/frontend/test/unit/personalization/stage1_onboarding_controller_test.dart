import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/features/personalization/domain/entities/meal_plan_profile.dart';
import 'package:sweepfood/features/personalization/domain/entities/personalization_profile.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/personalization_controller.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/safety_sync_controller.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/stage1_onboarding_controller.dart';
import 'package:sweepfood/shared/domain/dietary_preference.dart';
import 'package:sweepfood/shared/domain/nutrition_profile.dart';

class _SafetySync extends SafetySyncController {
  _SafetySync([this.preferences = const {}]);
  final Map<String, dynamic> preferences;
  @override
  Future<SafetySyncStatus> build() async => SafetySyncStatus.clear;
  @override
  SafetyEditBase captureBase() => SafetyEditBase('test', preferences);
}

class _Personalization extends PersonalizationController {
  _Personalization({this.weeklyDone = false});
  final bool weeklyDone;
  NutritionProfile? savedNutrition;
  MealPlanProfile? savedMealPlan;

  @override
  PersonalizationState build() => PersonalizationState(
    mealPlan: MealPlanProfile(completed: weeklyDone),
    nutrition: const NutritionProfile(
      diet: DietaryPreference.vegetarian,
      allergies: [AllergyGroup.sesame],
      healthConditions: [HealthCondition.diabetes],
      dislikedIngredients: ['Hành'],
    ),
  );

  @override
  Future<bool> saveProfile({
    required PersonalizationProfile personalization,
    required NutritionProfile nutrition,
    required MealPlanProfile mealPlan,
    required SafetyEditBase? base,
  }) async {
    savedNutrition = nutrition;
    savedMealPlan = mealPlan;
    return true;
  }
}

void main() {
  for (final dietaryDone in [true, false]) {
    test('resumes only the missing section, dietary completed: $dietaryDone', () {
      final container = ProviderContainer(overrides: [
        safetySyncControllerProvider.overrideWith(() => _SafetySync({
          NutritionProfile.reviewConfirmedKey: dietaryDone,
        })),
        personalizationControllerProvider.overrideWith(() => _Personalization(weeklyDone: !dietaryDone)),
      ]);
      addTearDown(container.dispose);
      final sub = container.listen(stage1OnboardingControllerProvider, (_, _) {});
      addTearDown(sub.close);
      final controller = container.read(stage1OnboardingControllerProvider.notifier);
      expect(sub.read().step, dietaryDone ? 4 : 0);
      for (var i = 0; i < 9; i++) {
        controller.nextStep();
      }
      expect(controller.isLastStep, isTrue);
      expect(sub.read().step, dietaryDone ? 8 : 3);
      expect(sub.read().allergies, [AllergyGroup.sesame]);
    });
  }
  test('distinguishes legacy skips from completed balanced profiles', () {
    const balanced = NutritionProfile();
    final skipped = {'personalization_v1': {'onboarding_completed_at': '2026-12-01T10:00:00Z'}};
    expect(balanced.hasSavedSetup({}), isFalse);
    expect(balanced.hasSavedSetup(skipped), isFalse);
    expect(balanced.hasSavedSetup({...skipped, 'meal_plan_profile': {'biometrics': {'age': 25}}}), isTrue);
    expect(const NutritionProfile(allergies: [AllergyGroup.sesame]).hasSavedSetup({}), isTrue);
  });

  test('skipping onboarding preserves the saved safety profile', () async {
    final personalization = _Personalization();
    final container = ProviderContainer(
      overrides: [
        safetySyncControllerProvider.overrideWith(_SafetySync.new),
        personalizationControllerProvider.overrideWith(() => personalization),
      ],
    );
    addTearDown(container.dispose);
    final subscription = container.listen(stage1OnboardingControllerProvider, (_, _) {});
    addTearDown(subscription.close);
    final controller = container.read(stage1OnboardingControllerProvider.notifier);
    controller.selectDiet(DietaryPreference.balanced);
    controller.clearAllergies();
    controller.toggleHealthCondition(HealthCondition.diabetes);

    expect(await controller.submit(skipped: true), isTrue);
    expect(personalization.savedNutrition, isNull);
    expect(personalization.savedMealPlan, isNull);
  });
}
