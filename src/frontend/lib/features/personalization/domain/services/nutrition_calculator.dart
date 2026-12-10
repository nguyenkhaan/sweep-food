import 'package:sweepfood/features/personalization/domain/entities/meal_plan_profile.dart';
import 'package:sweepfood/features/personalization/domain/entities/personalization_enums.dart';

class ComputedNutritionBreakdown {
  const ComputedNutritionBreakdown({
    required this.bmr,
    required this.tdee,
    required this.goalDeltaPercent,
    required this.dailyKcal,
    required this.proteinFactorPerKg,
    required this.dailyProteinG,
  });

  final int bmr;
  final int tdee;
  final int goalDeltaPercent;
  final int dailyKcal;
  final double proteinFactorPerKg;
  final int dailyProteinG;
}

class PerMealPreview {
  const PerMealPreview({required this.kcalPerMeal, required this.proteinPerMeal});

  final int kcalPerMeal;
  final int proteinPerMeal;
}

/// Pure Dart Mifflin-St Jeor & protein floor calculator.
abstract final class NutritionCalculator {
  static ComputedNutritionBreakdown computeTargets({
    required BiologicalSex sex,
    required int age,
    required int heightCm,
    required int weightKg,
    required ActivityLevel activity,
    required PrimaryGoal goal,
  }) {
    final sexOffset = sex == BiologicalSex.male ? 5.0 : -161.0;
    final rawBmr = 10.0 * weightKg + 6.25 * heightCm - 5.0 * age + sexOffset;
    final bmr = rawBmr.round();
    final tdee = (bmr * activity.tdeeFactor).round();

    final goalDeltaPercent = switch (goal) {
      PrimaryGoal.loseWeight => -15,
      PrimaryGoal.buildMuscle => 10,
      _ => 0,
    };

    final rawTargetKcal = tdee * (1.0 + goalDeltaPercent / 100.0);
    final floor = sex == BiologicalSex.female ? 1200 : 1500;
    final clampedKcal = rawTargetKcal.clamp(floor.toDouble(), 4000.0);
    final dailyKcal = ((clampedKcal / 50.0).round() * 50).clamp(floor, 4000);

    final proteinFactor = switch (goal) {
      PrimaryGoal.buildMuscle => 2.0,
      PrimaryGoal.loseWeight => 1.8,
      _ => 1.4,
    };
    final rawProtein = (weightKg * proteinFactor).clamp(50.0, 220.0);
    final dailyProteinG = ((rawProtein / 5.0).round() * 5).clamp(50, 220);

    return ComputedNutritionBreakdown(
      bmr: bmr,
      tdee: tdee,
      goalDeltaPercent: goalDeltaPercent,
      dailyKcal: dailyKcal,
      proteinFactorPerKg: proteinFactor,
      dailyProteinG: dailyProteinG,
    );
  }

  static PerMealPreview computePerMealPreview({
    required int dailyKcal,
    required int dailyProteinG,
    required MealPlanSchedule schedule,
  }) {
    final count = schedule.activeMainSlotCount.clamp(1, 3);
    final reserveSelfBreakfast =
        !schedule.hasBreakfast &&
        schedule.breakfastOffReason == BreakfastOffReason.selfManaged;
    final share = reserveSelfBreakfast ? 0.80 : 1.0;

    return PerMealPreview(
      kcalPerMeal: ((dailyKcal * share) / count).round(),
      proteinPerMeal: ((dailyProteinG * share) / count).round(),
    );
  }
}
