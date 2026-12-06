import 'package:flutter/widgets.dart';
import 'package:sweepfood/app/theme/app_icons.dart';

/// Primary user goal selected in Stage 1 (Step 1.1).
enum PrimaryGoal {
  reduceWaste('reduce_waste'),
  saveMoney('save_money'),
  stopDeciding('stop_deciding'),
  eatHealthier('eat_healthier'),
  loseWeight('lose_weight'),
  buildMuscle('build_muscle'),
  unsure('unsure');

  const PrimaryGoal(this.wire);
  final String wire;

  IconData get icon => switch (this) {
    PrimaryGoal.reduceWaste => AppIcons.refrigerator,
    PrimaryGoal.saveMoney => AppIcons.wallet,
    PrimaryGoal.stopDeciding => AppIcons.sparkles,
    PrimaryGoal.eatHealthier => AppIcons.heartPulse,
    PrimaryGoal.loseWeight => AppIcons.trendingDown,
    PrimaryGoal.buildMuscle => AppIcons.dumbbell,
    PrimaryGoal.unsure => AppIcons.compass,
  };

  static PrimaryGoal fromWire(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    return PrimaryGoal.values.firstWhere(
      (g) => g.wire == normalized,
      orElse: () => PrimaryGoal.reduceWaste,
    );
  }
}

/// Pain points dynamically shown in Stage 1 (Step 1.2) based on [PrimaryGoal].
enum PainPoint {
  forgottenInFridge('forgotten_in_fridge', AppIcons.trash),
  groceryOverspend('grocery_overspend', AppIcons.receipt),
  cantCombineLeftovers('cant_combine_leftovers', AppIcons.lightbulb),
  healthyFeelsExpensive('healthy_feels_expensive', AppIcons.wallet),
  decisionFatigue('decision_fatigue', AppIcons.sparkles),
  sameDishesRepeat('same_dishes_repeat', AppIcons.refresh),
  noTimeToCook('no_time_to_cook', AppIcons.clock),
  hardToTrackMacros('hard_to_track_macros', AppIcons.scale),
  hungryOnDiet('hungry_on_diet', AppIcons.utensils);

  const PainPoint(this.wire, this.icon);
  final String wire;
  final IconData icon;

  static PainPoint? fromWire(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    for (final p in PainPoint.values) {
      if (p.wire == normalized) return p;
    }
    return null;
  }

  static List<PainPoint> forGoal(PrimaryGoal goal) => switch (goal) {
    PrimaryGoal.reduceWaste || PrimaryGoal.saveMoney => const [
      PainPoint.forgottenInFridge,
      PainPoint.groceryOverspend,
      PainPoint.cantCombineLeftovers,
      PainPoint.healthyFeelsExpensive,
    ],
    PrimaryGoal.stopDeciding || PrimaryGoal.unsure => const [
      PainPoint.decisionFatigue,
      PainPoint.sameDishesRepeat,
      PainPoint.noTimeToCook,
      PainPoint.forgottenInFridge,
    ],
    PrimaryGoal.eatHealthier ||
    PrimaryGoal.loseWeight ||
    PrimaryGoal.buildMuscle => const [
      PainPoint.hardToTrackMacros,
      PainPoint.hungryOnDiet,
      PainPoint.noTimeToCook,
      PainPoint.forgottenInFridge,
    ],
  };
}

enum BiologicalSex {
  male('male'),
  female('female');

  const BiologicalSex(this.wire);
  final String wire;

  static BiologicalSex fromWire(String? raw) {
    return raw?.trim().toLowerCase() == 'female'
        ? BiologicalSex.female
        : BiologicalSex.male;
  }
}

enum ActivityLevel {
  sedentary('sedentary', 1.2, AppIcons.armchair),
  lightlyActive('lightly_active', 1.375, AppIcons.footprints),
  moderatelyActive('moderately_active', 1.55, AppIcons.activity),
  veryActive('very_active', 1.725, AppIcons.flame),
  athlete('athlete', 1.9, AppIcons.trophy);

  const ActivityLevel(this.wire, this.tdeeFactor, this.icon);
  final String wire;
  final double tdeeFactor;
  final IconData icon;

  static ActivityLevel fromWire(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    return ActivityLevel.values.firstWhere(
      (a) => a.wire == normalized,
      orElse: () => ActivityLevel.lightlyActive,
    );
  }
}

enum CookingStyle {
  homeRice('home_rice', 'style_home_rice'),
  quickEasy('quick_easy', 'style_quick'),
  batchCooking('batch_cooking', 'style_batch'),
  spicyBold('spicy_bold', 'style_spicy'),
  lightVeggie('light_veggie', 'style_veggie'),
  eatClean('eat_clean', 'style_eat_clean'),
  noodleSoup('noodle_soup', 'style_soup'),
  budgetFriendly('budget_friendly', 'style_budget');

  const CookingStyle(this.wire, this.foodIconKey);
  final String wire;
  final String foodIconKey;

  static CookingStyle? fromWire(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    for (final s in CookingStyle.values) {
      if (s.wire == normalized) return s;
    }
    return null;
  }
}

enum BreakfastOffReason {
  skip('skip'),
  selfManaged('self_managed');

  const BreakfastOffReason(this.wire);
  final String wire;

  static BreakfastOffReason fromWire(String? raw) {
    return raw?.trim().toLowerCase() == 'self_managed'
        ? BreakfastOffReason.selfManaged
        : BreakfastOffReason.skip;
  }
}

enum LunchStyle {
  warm('warm'),
  coldQuick('cold_quick');

  const LunchStyle(this.wire);
  final String wire;

  static LunchStyle fromWire(String? raw) {
    return raw?.trim().toLowerCase() == 'cold_quick'
        ? LunchStyle.coldQuick
        : LunchStyle.warm;
  }
}

enum RepeatPreference {
  varietyHigh('variety_high', AppIcons.sparkles),
  balanced('balanced', AppIcons.layoutGrid),
  batchHeavy('batch_heavy', AppIcons.layers);

  const RepeatPreference(this.wire, this.icon);
  final String wire;
  final IconData icon;

  static RepeatPreference fromWire(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    return RepeatPreference.values.firstWhere(
      (r) => r.wire == normalized,
      orElse: () => RepeatPreference.balanced,
    );
  }
}

enum StepDirection { forward, backward }
