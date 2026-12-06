import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/features/personalization/domain/entities/meal_plan_profile.dart';
import 'package:sweepfood/features/personalization/domain/entities/personalization_enums.dart';
import 'package:sweepfood/features/personalization/domain/entities/personalization_profile.dart';
import 'package:sweepfood/features/personalization/domain/services/nutrition_calculator.dart';

void main() {
  group('NutritionCalculator', () {
    test('computes Mifflin-St Jeor targets for male maintain', () {
      final res = NutritionCalculator.computeTargets(
        sex: BiologicalSex.male,
        age: 25,
        heightCm: 170,
        weightKg: 65,
        activity: ActivityLevel.lightlyActive,
        goal: PrimaryGoal.reduceWaste,
      );
      expect(res.bmr, 1593);
      expect(res.tdee, 2190);
      expect(res.dailyKcal, 2200);
      expect(res.dailyProteinG, 90);
    });

    test('applies female 1200 kcal floor on loseWeight', () {
      final res = NutritionCalculator.computeTargets(
        sex: BiologicalSex.female,
        age: 45,
        heightCm: 148,
        weightKg: 42,
        activity: ActivityLevel.sedentary,
        goal: PrimaryGoal.loseWeight,
      );
      expect(res.dailyKcal, 1200);
      expect(res.dailyProteinG, 75);
    });

    test('reserves 20% for self-managed breakfast when breakfast is off', () {
      const schedule = MealPlanSchedule(
        mealSlots: ['LUNCH', 'DINNER'],
        breakfastOffReason: BreakfastOffReason.selfManaged,
      );
      final preview = NutritionCalculator.computePerMealPreview(
        dailyKcal: 2000,
        dailyProteinG: 100,
        schedule: schedule,
      );
      expect(preview.kcalPerMeal, 800);
      expect(preview.proteinPerMeal, 40);
    });
  });

  group('Personalization JSONB round-trip', () {
    test('PersonalizationProfile & MealPlanProfile round-trip cleanly', () {
      const pers = PersonalizationProfile(
        primaryGoal: PrimaryGoal.buildMuscle,
        painPoints: [PainPoint.hardToTrackMacros],
        cookingStyles: [CookingStyle.quickEasy, CookingStyle.eatClean],
        lovedIngredients: ['Thịt gà', 'Trứng'],
      );
      const mp = MealPlanProfile(
        completed: true,
        biometrics: BiometricsProfile(
          sex: BiologicalSex.female,
          age: 28,
          heightCm: 160,
          weightKg: 52,
          activityLevel: ActivityLevel.moderatelyActive,
        ),
        targets: NutritionTargets(dailyKcal: 1900, dailyProteinG: 105),
        schedule: MealPlanSchedule(
          mealSlots: ['LUNCH', 'DINNER'],
          plannedWeekdays: [1, 2, 3, 4, 5],
          repeatPreference: RepeatPreference.batchHeavy,
        ),
      );
      final combined = {
        'personalization_v1': pers.toPreferencesMap(),
        'meal_plan_profile': mp.toPreferencesMap(),
      };
      final parsedPers = PersonalizationProfile.fromPreferencesMap(combined);
      final parsedMp = MealPlanProfile.fromPreferencesMap(combined);
      expect(parsedPers.primaryGoal, PrimaryGoal.buildMuscle);
      expect(parsedPers.cookingStyles, [CookingStyle.quickEasy, CookingStyle.eatClean]);
      expect(parsedMp.completed, isTrue);
      expect(parsedMp.biometrics.sex, BiologicalSex.female);
      expect(parsedMp.schedule.plannedWeekdays, [1, 2, 3, 4, 5]);
      expect(parsedMp.schedule.repeatPreference, RepeatPreference.batchHeavy);
    });
  });
}
