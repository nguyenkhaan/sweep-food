import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/features/personalization/domain/entities/personalization_enums.dart';
import 'package:sweepfood/features/personalization/domain/services/nutrition_calculator.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/stage2_meal_plan_wizard_controller.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/editable_target_card.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/food_icon_grid_tile.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/ingredient_chip_cloud.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/meal_photo_toggle_card.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/repeat_pattern_card.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/selection_option_card.dart';
import 'package:sweepfood/l10n/app_localizations.dart';

/// The weekly input pages, hosted by the unified personalization wizard.
class Stage2WizardStep extends StatelessWidget {
  const Stage2WizardStep({
    required this.step,
    required this.state,
    required this.ctrl,
    required this.goal,
    super.key,
  });

  final int step;
  final Stage2WizardState state;
  final Stage2MealPlanWizardController ctrl;
  final PrimaryGoal goal;

  @override
  Widget build(BuildContext context) => switch (step) {
    0 => _StepActivity(state: state, ctrl: ctrl),
    1 => _StepTargets(state: state, ctrl: ctrl, goal: goal),
    2 => _StepStyleAndTaste(state: state, ctrl: ctrl),
    3 => _StepSchedule(state: state, ctrl: ctrl),
    _ => _StepRepeat(state: state, ctrl: ctrl),
  };
}

class _StepActivity extends StatelessWidget {
  const _StepActivity({required this.state, required this.ctrl});
  final Stage2WizardState state;
  final Stage2MealPlanWizardController ctrl;

  static (String, String) _copy(ActivityLevel level, AppL10n l10n) =>
      switch (level) {
        ActivityLevel.sedentary => (
          l10n.persActivitySedentary,
          l10n.persActivitySedentaryDesc,
        ),
        ActivityLevel.lightlyActive => (
          l10n.persActivityLight,
          l10n.persActivityLightDesc,
        ),
        ActivityLevel.moderatelyActive => (
          l10n.persActivityModerate,
          l10n.persActivityModerateDesc,
        ),
        ActivityLevel.veryActive => (
          l10n.persActivityVery,
          l10n.persActivityVeryDesc,
        ),
        ActivityLevel.athlete => (
          l10n.persActivityAthlete,
          l10n.persActivityAthleteDesc,
        ),
      };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.xl),
      children: [
        Text(l10n.persActivityTitle, style: context.text.headlineMedium),
        const SizedBox(height: Gap.xs),
        Text(l10n.persActivitySubtitle, style: context.text.bodyMedium),
        const SizedBox(height: Gap.lg),
        for (final level in ActivityLevel.values) ...[
          SelectionOptionCard(
            title: _copy(level, l10n).$1,
            subtitle: _copy(level, l10n).$2,
            icon: level.icon,
            selected: state.biometrics.activityLevel == level,
            onTap: () => ctrl.setActivityLevel(level),
          ),
          const SizedBox(height: Gap.sm),
        ],
      ],
    );
  }
}

class _StepTargets extends StatelessWidget {
  const _StepTargets({
    required this.state,
    required this.ctrl,
    required this.goal,
  });

  final Stage2WizardState state;
  final Stage2MealPlanWizardController ctrl;
  final PrimaryGoal goal;

  @override
  Widget build(BuildContext context) {
    final breakdown = NutritionCalculator.computeTargets(
      sex: state.biometrics.sex,
      age: state.biometrics.age,
      heightCm: state.biometrics.heightCm,
      weightKg: state.biometrics.weightKg,
      activity: state.biometrics.activityLevel,
      goal: goal,
    );

    final l10n = context.l10n;
    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.xl),
      children: [
        Text(l10n.persTargetsTitle, style: context.text.headlineMedium),
        const SizedBox(height: Gap.xs),
        Text(l10n.persTargetsSubtitle, style: context.text.bodyMedium),
        const SizedBox(height: Gap.lg),
        EditableTargetCard(
          dailyProteinG: state.targets.dailyProteinG,
          dailyKcal: state.targets.dailyKcal,
          isCustomOverride: state.targets.isCustomOverride,
          onEditProtein: (v) => ctrl.setCustomTargets(proteinG: v),
          onEditKcal: (v) => ctrl.setCustomTargets(kcal: v),
          onResetFormula: ctrl.resetTargetsToFormula,
        ),
        const SizedBox(height: Gap.md),
        FormulaDisclosureCard(
          breakdown: breakdown,
          activityLabel: l10n.persTargetsActivityMultiplier(
            '${state.biometrics.activityLevel.tdeeFactor}',
          ),
          weightKg: state.biometrics.weightKg,
          isCustomOverride: state.targets.isCustomOverride,
        ),
      ],
    );
  }
}

class _StepStyleAndTaste extends StatelessWidget {
  const _StepStyleAndTaste({required this.state, required this.ctrl});
  final Stage2WizardState state;
  final Stage2MealPlanWizardController ctrl;

  static (String, String) _styleCopy(CookingStyle s, AppL10n l10n) =>
      switch (s) {
        CookingStyle.homeRice => (
          l10n.persStyleHomeRice,
          l10n.persStyleHomeRiceDesc,
        ),
        CookingStyle.quickEasy => (
          l10n.persStyleQuickEasy,
          l10n.persStyleQuickEasyDesc,
        ),
        CookingStyle.batchCooking => (
          l10n.persStyleBatch,
          l10n.persStyleBatchDesc,
        ),
        CookingStyle.spicyBold => (
          l10n.persStyleSpicy,
          l10n.persStyleSpicyDesc,
        ),
        CookingStyle.lightVeggie => (
          l10n.persStyleLightVeggie,
          l10n.persStyleLightVeggieDesc,
        ),
        CookingStyle.eatClean => (
          l10n.persStyleEatClean,
          l10n.persStyleEatCleanDesc,
        ),
        CookingStyle.noodleSoup => (
          l10n.persStyleNoodleSoup,
          l10n.persStyleNoodleSoupDesc,
        ),
        CookingStyle.budgetFriendly => (
          l10n.persStyleBudget,
          l10n.persStyleBudgetDesc,
        ),
      };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final styles = CookingStyle.values
        .where((s) => s != CookingStyle.quickEasy)
        .toList();
    final rows = <Widget>[];
    for (var i = 0; i < styles.length; i += 2) {
      final a = styles[i];
      final b = i + 1 < styles.length ? styles[i + 1] : null;
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: FoodIconGridTile(
                  title: _styleCopy(a, l10n).$1,
                  subtitle: _styleCopy(a, l10n).$2,
                  foodIconKey: a.foodIconKey,
                  selected: state.cookingStyles.contains(a),
                  onTap: () => ctrl.toggleCookingStyle(a),
                ),
              ),
              const SizedBox(width: Gap.sm),
              Expanded(
                child: b != null
                    ? FoodIconGridTile(
                        title: _styleCopy(b, l10n).$1,
                        subtitle: _styleCopy(b, l10n).$2,
                        foodIconKey: b.foodIconKey,
                        selected: state.cookingStyles.contains(b),
                        onTap: () => ctrl.toggleCookingStyle(b),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      );
      rows.add(const SizedBox(height: Gap.sm));
    }

    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.xl),
      children: [
        Text(l10n.persStyleTitle, style: context.text.headlineMedium),
        const SizedBox(height: Gap.xs),
        Text(l10n.persStyleSubtitle, style: context.text.bodyMedium),
        const SizedBox(height: Gap.md),
        ...rows,
        const SizedBox(height: Gap.sm),
        IngredientChipCloud(
          title: l10n.persAvoidIngredientsTitle,
          subtitle: l10n.persAvoidIngredientsSubtitle,
          hintText: l10n.persAvoidIngredientsHint,
          selectedItems: state.dislikedIngredients,
          quickSuggestions: [
            QuickIngredientSuggestion('Hành lá', 'ing_onion', displayLabel: l10n.persIngredientScallion),
            QuickIngredientSuggestion('Rau mùi', 'ing_herb', displayLabel: l10n.persIngredientCilantro),
            QuickIngredientSuggestion('Nấm', 'ing_mushroom', displayLabel: l10n.persIngredientMushroom),
            QuickIngredientSuggestion('Đậu phụ', 'ing_tofu', displayLabel: l10n.persIngredientTofu),
            QuickIngredientSuggestion('Ớt cay', 'ing_chili', displayLabel: l10n.persIngredientChili),
            QuickIngredientSuggestion('Khổ qua', 'ing_bitter_melon', displayLabel: l10n.persIngredientBitterMelon),
          ],
          onAdd: ctrl.addDislikedIngredient,
          onRemove: ctrl.removeDislikedIngredient,
        ),
        const SizedBox(height: Gap.md),
        IngredientChipCloud(
          title: l10n.persLovedIngredientsTitle,
          subtitle: l10n.persLovedIngredientsSubtitle,
          hintText: l10n.persLovedIngredientsHint,
          selectedItems: state.lovedIngredients,
          quickSuggestions: [
            QuickIngredientSuggestion('Thịt gà', 'ing_chicken', displayLabel: l10n.persIngredientChicken),
            QuickIngredientSuggestion('Thịt bò', 'ing_beef', displayLabel: l10n.persIngredientBeef),
            QuickIngredientSuggestion('Thịt heo', 'ing_pork', displayLabel: l10n.persIngredientPork),
            QuickIngredientSuggestion('Tôm', 'ing_shrimp', displayLabel: l10n.persIngredientShrimp),
            QuickIngredientSuggestion('Trứng', 'ing_egg', displayLabel: l10n.persIngredientEgg),
            QuickIngredientSuggestion('Khoai lang', 'ing_sweet_potato', displayLabel: l10n.persIngredientSweetPotato),
          ],
          onAdd: ctrl.addLovedIngredient,
          onRemove: ctrl.removeLovedIngredient,
        ),
        const SizedBox(height: Gap.sm),
        Text(
          l10n.persTasteNotAllergyNote,
          textAlign: TextAlign.center,
          style: context.text.bodySmall?.copyWith(
            color: context.sweep.textTertiary,
          ),
        ),
      ],
    );
  }
}

class _StepSchedule extends StatelessWidget {
  const _StepSchedule({required this.state, required this.ctrl});
  final Stage2WizardState state;
  final Stage2MealPlanWizardController ctrl;

  static List<(int, String)> _weekdays(AppL10n l10n) => [
    (1, l10n.persWeekdayMon),
    (2, l10n.persWeekdayTue),
    (3, l10n.persWeekdayWed),
    (4, l10n.persWeekdayThu),
    (5, l10n.persWeekdayFri),
    (6, l10n.persWeekdaySat),
    (7, l10n.persWeekdaySun),
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final s = state.schedule;
    final now = DateTime.now();

    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.xl),
      children: [
        Text(l10n.persScheduleTitle, style: context.text.headlineMedium),
        const SizedBox(height: Gap.xs),
        Text(l10n.persScheduleSubtitle, style: context.text.bodyMedium),
        const SizedBox(height: Gap.md),
        MealPhotoToggleCard(
          title: l10n.persSlotBreakfast,
          imageAsset: 'assets/images/meal_slots/meal_breakfast.webp',
          enabled: s.hasBreakfast,
          onToggle: () => ctrl.toggleMainMealSlot('BREAKFAST'),
          showSegmentWhenEnabled: false,
          toggleLeftLabel: l10n.persBreakfastSkip,
          toggleRightLabel: l10n.persBreakfastSelfManaged,
          isRightSelected:
              s.breakfastOffReason == BreakfastOffReason.selfManaged,
          onSegmentChanged: (right) => ctrl.setBreakfastOffReason(
            right ? BreakfastOffReason.selfManaged : BreakfastOffReason.skip,
          ),
        ),
        const SizedBox(height: Gap.sm),
        MealPhotoToggleCard(
          title: l10n.persSlotLunch,
          imageAsset: 'assets/images/meal_slots/meal_lunch.webp',
          enabled: s.hasLunch,
          onToggle: () => ctrl.toggleMainMealSlot('LUNCH'),
        ),
        const SizedBox(height: Gap.sm),
        MealPhotoToggleCard(
          title: l10n.persSlotDinner,
          imageAsset: 'assets/images/meal_slots/meal_dinner.webp',
          enabled: s.hasDinner,
          onToggle: () => ctrl.toggleMainMealSlot('DINNER'),
        ),
        const SizedBox(height: Gap.sm),
        Material(
          color: context.colors.surfaceContainerLowest,
          shape: RoundedRectangleBorder(
            borderRadius: Radii.brLg,
            side: BorderSide(color: context.sweep.hairline),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              SwitchListTile.adaptive(
                title: Text(l10n.persSnackMorning),
                value: s.includeMorningSnack,
                onChanged: ctrl.setMorningSnack,
              ),
              Divider(height: 1, color: context.sweep.hairline),
              SwitchListTile.adaptive(
                title: Text(l10n.persSnackAfternoon),
                value: s.includeAfternoonSnack,
                onChanged: ctrl.setAfternoonSnack,
              ),
            ],
          ),
        ),
        const SizedBox(height: Gap.lg),
        Text(
          l10n.persPlannedDaysSection,
          style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: Gap.xs),
        Wrap(
          spacing: Gap.xs,
          runSpacing: Gap.xs,
          children: [
            for (final (dayNum, label) in _weekdays(l10n))
              FilterChip(
                label: Text(label),
                selected: s.plannedWeekdays.contains(dayNum),
                onSelected: (_) => ctrl.toggleWeekday(dayNum),
              ),
          ],
        ),
        const SizedBox(height: Gap.lg),
        Text(
          l10n.persStartDateSection,
          style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: Gap.xs),
        Wrap(
          spacing: Gap.xs,
          runSpacing: Gap.xs,
          children: [
            for (var offset = 0; offset < 7; offset++)
              ChoiceChip(
                label: Text(
                  offset == 0
                      ? l10n.persToday
                      : (offset == 1
                            ? l10n.persTomorrow
                            : '${now.add(Duration(days: offset)).day}/${now.add(Duration(days: offset)).month}'),
                ),
                selected: s.startOffsetDays == offset,
                onSelected: (_) => ctrl.setStartOffsetDays(offset),
              ),
          ],
        ),
      ],
    );
  }
}

class _StepRepeat extends StatelessWidget {
  const _StepRepeat({required this.state, required this.ctrl});
  final Stage2WizardState state;
  final Stage2MealPlanWizardController ctrl;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final pref = state.schedule.repeatPreference;
    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.xl),
      children: [
        Text(l10n.persRepeatTitle, style: context.text.headlineMedium),
        const SizedBox(height: Gap.xs),
        Text(l10n.persRepeatSubtitle, style: context.text.bodyMedium),
        const SizedBox(height: Gap.lg),
        RepeatPatternCard(
          title: l10n.persRepeatVarietyHigh,
          subtitle: l10n.persRepeatVarietyHighDesc,
          icon: RepeatPreference.varietyHigh.icon,
          dayIconKeys: const [
            'diet_more_veg',
            'ing_egg',
            'style_soup',
            'ing_sweet_potato',
            'diet_more_veg',
            'ing_egg',
            'style_soup',
          ],
          selected: pref == RepeatPreference.varietyHigh,
          onTap: () => ctrl.setRepeatPreference(RepeatPreference.varietyHigh),
        ),
        const SizedBox(height: Gap.sm),
        RepeatPatternCard(
          title: l10n.persRepeatBalanced,
          subtitle: l10n.persRepeatBalancedDesc,
          icon: RepeatPreference.balanced.icon,
          dayIconKeys: const [
            'diet_more_veg',
            'diet_more_veg',
            'diet_more_veg',
            'diet_more_veg',
            'ing_egg',
            'ing_egg',
            'ing_egg',
          ],
          selected: pref == RepeatPreference.balanced,
          onTap: () => ctrl.setRepeatPreference(RepeatPreference.balanced),
        ),
        const SizedBox(height: Gap.sm),
        RepeatPatternCard(
          title: l10n.persRepeatBatchHeavyTitle,
          subtitle: l10n.persRepeatBatchHeavyDesc,
          icon: RepeatPreference.batchHeavy.icon,
          dayIconKeys: List.filled(7, 'diet_more_veg'),
          selected: pref == RepeatPreference.batchHeavy,
          onTap: () => ctrl.setRepeatPreference(RepeatPreference.batchHeavy),
        ),
      ],
    );
  }
}
