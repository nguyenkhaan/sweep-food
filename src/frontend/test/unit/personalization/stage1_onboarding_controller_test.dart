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
  @override
  Future<SafetySyncStatus> build() async => SafetySyncStatus.clear;
  @override
  SafetyEditBase? captureBase() => null;
}

class _Personalization extends PersonalizationController {
  NutritionProfile? savedNutrition;
  BiometricsProfile? savedBiometrics;
  NutritionTargets? savedTargets;

  @override
  PersonalizationState build() => const PersonalizationState(
    nutrition: NutritionProfile(
      diet: DietaryPreference.vegetarian,
      allergies: [AllergyGroup.sesame],
      healthConditions: [HealthCondition.diabetes],
      dislikedIngredients: ['Hành'],
    ),
  );

  @override
  Future<bool> saveStage1({
    required PersonalizationProfile personalization,
    required NutritionProfile nutrition,
    BiometricsProfile? biometrics,
    NutritionTargets? targets,
    required SafetyEditBase? base,
  }) async {
    savedNutrition = nutrition;
    savedBiometrics = biometrics;
    savedTargets = targets;
    return true;
  }
}

void main() {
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
    expect(personalization.savedNutrition?.diet, DietaryPreference.vegetarian);
    expect(personalization.savedNutrition?.allergies, [AllergyGroup.sesame]);
    expect(personalization.savedNutrition?.healthConditions, [HealthCondition.diabetes]);
    expect(personalization.savedNutrition?.dislikedIngredients, ['Hành']);
    expect(personalization.savedBiometrics, isNull);
    expect(personalization.savedTargets, isNull);
  });
}
