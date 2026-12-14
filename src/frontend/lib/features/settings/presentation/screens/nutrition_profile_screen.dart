import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/app/theme/home_theme.dart';
import 'package:sweepfood/app/theme/app_typography.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/widgets/emerald_split_header.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/stage1_onboarding_controller.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_entry.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/personalization_controller.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/safety_sync_banner.dart';
import 'package:sweepfood/features/settings/presentation/widgets/food_profile_controls.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/shared/domain/nutrition_profile.dart';
import 'package:sweepfood/features/personalization/domain/entities/personalization_enums.dart';

class NutritionProfileScreen extends ConsumerWidget {
  const NutritionProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final saved = ref.watch(personalizationControllerProvider);
    final profile = saved.nutrition;
    final prefs =
        ref
            .watch(sessionControllerProvider)
            .asData
            ?.value
            ?.user
            .rawPreferences ??
        const <String, dynamic>{};
    final confirmed = NutritionProfile.hasConfirmedReview(prefs);
    final progress = FoodSetupProgress.fromPreferences(prefs);
    final plan = prefs['meal_plan_profile'];
    final measurements = plan is Map ? plan['biometrics'] : null;
    num? measure(String key) {
      final n = measurements is Map ? measurements[key] : null;
      return n is num && n.isFinite && n > 0 ? n : null;
    }

    final cm = measure('height_cm'), kg = measure('weight_kg');
    final locale = Localizations.localeOf(context).toLanguageTag();
    final number = NumberFormat.decimalPattern(locale);
    final dimensions = [
      if (cm != null) '${number.format(cm)} cm',
      if (kg != null) '${number.format(kg)} kg',
    ].join(' · ');
    final weekly = saved.mealPlan;
    void edit([FoodProfileSection? section]) {
      context.push(
        Uri(
          path: Routes.settingsNutritionSetup,
          queryParameters:
              section != null && progress == FoodSetupProgress.complete
              ? {'section': section.name}
              : null,
        ).toString(),
      );
    }

    if (progress == FoodSetupProgress.complete) {
      final acc = saved.personalization;
      final schedule = weekly.schedule;
      final days = [
        l10n.wdMon,
        l10n.wdTue,
        l10n.wdWed,
        l10n.wdThu,
        l10n.wdFri,
        l10n.wdSat,
        l10n.wdSun,
      ];
      final slots = [
        if (schedule.hasBreakfast) l10n.mealSlotBreakfast,
        if (schedule.includeMorningSnack) l10n.persSnackMorning,
        if (schedule.hasLunch) l10n.mealSlotLunch,
        if (schedule.includeAfternoonSnack) l10n.persSnackAfternoon,
        if (schedule.hasDinner) l10n.mealSlotDinner,
      ];
      final styles = acc.cookingStyles.map(
        (style) => switch (style) {
          CookingStyle.homeRice => l10n.persStyleHomeRice,
          CookingStyle.quickEasy => l10n.persStyleQuickEasy,
          CookingStyle.batchCooking => l10n.persStyleBatch,
          CookingStyle.spicyBold => l10n.persStyleSpicy,
          CookingStyle.lightVeggie => l10n.persStyleLightVeggie,
          CookingStyle.eatClean => l10n.persStyleEatClean,
          CookingStyle.noodleSoup => l10n.persStyleNoodleSoup,
          CookingStyle.budgetFriendly => l10n.persStyleBudget,
        },
      );
      final activity = switch (weekly.biometrics.activityLevel) {
        ActivityLevel.sedentary => l10n.persActivitySedentary,
        ActivityLevel.lightlyActive => l10n.persActivityLight,
        ActivityLevel.moderatelyActive => l10n.persActivityModerate,
        ActivityLevel.veryActive => l10n.persActivityVery,
        ActivityLevel.athlete => l10n.persActivityAthlete,
      };
      String summary(Iterable<String> names, {bool shorten = false}) {
        if (names.isEmpty) return l10n.foodNone;
        if (!shorten || names.length <= 3) return names.join(', ');
        return '${names.take(3).join(', ')} ${l10n.profileExtra(names.length - 3)}';
      }

      Widget section(String label) => Padding(
        padding: const EdgeInsets.only(top: Gap.md, bottom: Gap.xs),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Divider(height: 1, color: context.homeLine),
            Gap.gapMd,
            Semantics(
              header: true,
              child: Text(label.toUpperCase(), style: context.text.labelSmall),
            ),
          ],
        ),
      );
      Widget row(
        String title,
        String value,
        FoodProfileSection? target, {
        bool highlight = false,
      }) => InkWell(
        onTap: () => edit(target),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Gap.sm),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: context.text.titleSmall),
                    Gap.gapXxs,
                    Text(
                      value,
                      style: context.text.bodyMedium?.copyWith(
                        color: highlight ? context.homeAmber : context.homeMeta,
                      ),
                    ),
                  ],
                ),
              ),
              Gap.gapXs,
              Icon(AppIcons.chevronRight, color: context.homeMeta, size: 18),
            ],
          ),
        ),
      );
      Widget metric(String label, String value) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: AppTypography.tabular(
                context.text.headlineMedium?.copyWith(
                  color: context.colors.primary,
                ),
              ),
            ),
            Text(label, style: context.text.bodySmall),
          ],
        ),
      );
      return EmeraldSystemOverlay(
        child: Scaffold(
          backgroundColor: context.sweep.heroSurface,
          body: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Gap.xs),
                  child: Row(
                    children: [
                      BackButton(color: context.sweep.onHeroSurface),
                      Expanded(
                        child: Text(
                          l10n.nutritionProfileTitle,
                          style: context.text.titleLarge?.copyWith(
                            color: context.sweep.onHeroSurface,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: edit,
                        child: Text(
                          l10n.commonEdit,
                          style: TextStyle(color: context.sweep.onHeroSurface),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.zero,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          Gap.lg,
                          Gap.sm,
                          Gap.lg,
                          Gap.lg,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              profile.diet.label(l10n),
                              style: context.text.headlineMedium?.copyWith(
                                color: context.sweep.onHeroSurface,
                              ),
                            ),
                            Gap.gapXxs,
                            Wrap(
                              spacing: Gap.sm,
                              children: [
                                Text(
                                  dimensions.isEmpty
                                      ? l10n.nutritionMeasurementMissing
                                      : dimensions,
                                  style: context.text.bodyMedium?.copyWith(
                                    color: context.sweep.onHeroMuted,
                                  ),
                                ),
                                if (cm != null && kg != null)
                                  Text(
                                    'BMI ${NumberFormat('0.0', locale).format(kg * 10000 / (cm * cm))}',
                                    style: context.text.bodyMedium?.copyWith(
                                      color: context.sweep.onHeroMuted,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.fromLTRB(
                          Gap.lg,
                          Gap.xs,
                          Gap.lg,
                          Gap.xl,
                        ),
                        decoration: BoxDecoration(
                          color: context.homeCanvas,
                          borderRadius: Radii.brSheet,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SafetySyncBanner(),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    l10n.profileDaily.toUpperCase(),
                                    style: context.text.labelSmall,
                                  ),
                                ),
                                TextButton(
                                  onPressed: () =>
                                      edit(FoodProfileSection.targets),
                                  child: Text(l10n.commonEdit),
                                ),
                              ],
                            ),
                            IntrinsicHeight(
                              child: Row(
                                children: [
                                  metric(
                                    l10n.profileEnergy,
                                    '${number.format(weekly.targets.dailyKcal)} kcal',
                                  ),
                                  VerticalDivider(
                                    width: Gap.xxl,
                                    color: context.homeLine,
                                  ),
                                  metric(
                                    l10n.profileProtein,
                                    '${weekly.targets.dailyProteinG} g',
                                  ),
                                ],
                              ),
                            ),
                            Gap.gapXs,
                            Text(
                              l10n.profileBasis,
                              style: context.text.bodySmall,
                            ),
                            section(l10n.profileHealth),
                            row(
                              l10n.nutritionProfileAllergiesTitle,
                              summary(
                                profile.allergies.map((a) => a.label(l10n)),
                              ),
                              FoodProfileSection.allergies,
                              highlight: profile.allergies.isNotEmpty,
                            ),
                            if (profile.allergies.isNotEmpty)
                              Text(
                                l10n.allergyUnverifiedWarning,
                                style: context.text.bodySmall,
                              ),
                            row(
                              l10n.nutritionProfileHealthTitle,
                              summary(
                                profile.healthConditions.map(
                                  (a) => a.label(l10n),
                                ),
                              ),
                              FoodProfileSection.health,
                            ),
                            section(l10n.profileTaste),
                            row(
                              l10n.profileStyle,
                              summary(styles),
                              FoodProfileSection.ingredients,
                            ),
                            row(
                              l10n.profileLoved,
                              summary(acc.lovedIngredients, shorten: true),
                              FoodProfileSection.ingredients,
                            ),
                            row(
                              l10n.safetySyncDisliked,
                              summary(
                                profile.dislikedIngredients,
                                shorten: true,
                              ),
                              FoodProfileSection.ingredients,
                            ),
                            section(l10n.profileHabits),
                            DefaultServingsControl(
                              value: profile.householdSize,
                              plain: true,
                            ),
                            row(
                              l10n.profileSchedule,
                              schedule.skippedSlotsByWeekday.isEmpty
                                  ? '${schedule.plannedWeekdays.map((day) => days[day - 1]).join(', ')}\n${slots.join(' · ')}'
                                  : schedule.plannedWeekdays.map((day) {
                                      final meals = MealSlot.values.where((s) => schedule.includes(day, s.wire));
                                      return '${days[day - 1]}: ${meals.isEmpty ? l10n.mealScheduleOff : meals.map((s) => s.label(l10n)).join(' · ')}';
                                    }).join('\n'),
                              FoodProfileSection.schedule,
                            ),
                            row(
                              l10n.profileRepeat,
                              switch (schedule.repeatPreference) {
                                RepeatPreference.balanced =>
                                  l10n.persRepeatBalanced,
                                RepeatPreference.varietyHigh =>
                                  l10n.persRepeatVarietyHigh,
                                RepeatPreference.batchHeavy =>
                                  l10n.persRepeatBatchHeavy,
                              },
                              FoodProfileSection.repeat,
                            ),
                            section(l10n.navProfile),
                            row(
                              l10n.profileAbout,
                              [
                                if (dimensions.isNotEmpty) dimensions,
                                activity,
                              ].join(' · '),
                              null,
                            ),
                            TextButton(
                              onPressed: edit,
                              child: Text(l10n.nutritionCustomize),
                            ),
                            Gap.gapMd,
                            Text(
                              l10n.nutritionDisclaimer,
                              style: context.text.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Text(
        text.toUpperCase(),
        style: context.text.labelSmall?.copyWith(
          letterSpacing: .66,
          fontWeight: FontWeight.w700,
          color: context.homeMeta,
        ),
      ),
    );
    Widget panel(Widget child) => Material(
      color: context.homeCard,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: context.homeLine),
      ),
      child: child,
    );
    Widget line() =>
        Divider(indent: 48, height: 1, thickness: 1, color: context.homeLine);
    return EmeraldSystemOverlay(
      child: Scaffold(
        backgroundColor: context.homeCanvas,
        body: Column(
          children: [
            EmeraldSplitHeader(
              title: l10n.nutritionProfileTitle,
              sheetColor: context.homeCanvas,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                children: [
                  MediaQuery.removePadding(
                    context: context,
                    removeTop: true,
                    child: const SafetySyncBanner(),
                  ),
                  heading(l10n.foodOverviewHeading),
                  panel(
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: _Metric(
                                l10n.nutritionProfileDietTitle,
                                profile.diet.label(l10n),
                                color: context.homeBrand,
                              ),
                            ),
                            VerticalDivider(
                              width: 24,
                              thickness: 1,
                              color: context.homeLine,
                            ),
                            Expanded(
                              child: _Metric(
                                l10n.nutritionMeasurements,
                                dimensions.isEmpty
                                    ? l10n.nutritionMeasurementMissing
                                    : dimensions,
                                empty: dimensions.isEmpty,
                                note: kg == null || cm == null
                                    ? null
                                    : 'BMI ${NumberFormat('0.0', locale).format(kg * 10000 / (cm * cm))}',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  heading(l10n.foodSafetyHeading),
                  panel(
                    Column(
                      children: [
                        FoodProfileRow(
                          icon: AppIcons.shieldAlert,
                          label: l10n.nutritionProfileAllergiesTitle,
                          chips: profile.allergies
                              .map((a) => a.label(l10n))
                              .toList(),
                          empty: confirmed
                              ? l10n.foodNone
                              : l10n.nutritionNotDeclared,
                          warning: true,
                          onTap: () => edit(FoodProfileSection.allergies),
                        ),
                        line(),
                        FoodProfileRow(
                          icon: AppIcons.heartPulse,
                          label: l10n.nutritionProfileHealthTitle,
                          chips: profile.healthConditions
                              .map((h) => h.label(l10n))
                              .toList(),
                          empty: confirmed
                              ? l10n.foodNone
                              : l10n.nutritionNotDeclared,
                          onTap: () => edit(FoodProfileSection.health),
                        ),
                        line(),
                        FoodProfileRow(
                          icon: AppIcons.exclude,
                          label: l10n.safetySyncDisliked,
                          chips: profile.dislikedIngredients,
                          limit: 6,
                          empty: weekly.completed
                              ? l10n.foodNone
                              : l10n.formNotSetUp,
                          onTap: () => edit(FoodProfileSection.ingredients),
                        ),
                      ],
                    ),
                  ),
                  heading(l10n.foodMealHeading),
                  panel(
                    Column(
                      children: [
                        DefaultServingsControl(value: profile.householdSize),
                        line(),
                        FoodProfileRow(
                          icon: AppIcons.calendar,
                          label: l10n.setupWeeklyForm,
                          empty: weekly.completed
                              ? l10n.foodWeeklySummary(
                                  number.format(weekly.targets.dailyKcal),
                                  weekly.targets.dailyProteinG,
                                  weekly.schedule.scheduledWeekdayCount,
                                )
                              : l10n.formNotSetUp,
                          onTap: () => edit(FoodProfileSection.targets),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(
            color: context.homeCanvas,
            border: Border(top: BorderSide(color: context.homeLine)),
          ),
          child: SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                    backgroundColor: context.homeBrand,
                    foregroundColor: context.colors.onPrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(AppIcons.edit, size: 16),
                  label: Text(switch (progress) {
                    FoodSetupProgress.complete => l10n.nutritionCustomize,
                    FoodSetupProgress.inProgress => l10n.foodSetupContinue,
                    FoodSetupProgress.notStarted => l10n.foodSetupStart,
                  }),
                  onPressed: edit,
                ),
                Gap.gapXs,
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(AppIcons.info, size: 14, color: context.homeMeta),
                    Gap.gapXs,
                    Expanded(
                      child: Text(
                        l10n.nutritionDisclaimer,
                        style: context.text.bodySmall?.copyWith(
                          color: context.homeMeta,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(
    this.label,
    this.value, {
    this.note,
    this.color,
    this.empty = false,
  });
  final String label, value;
  final String? note;
  final Color? color;
  final bool empty;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: context.text.bodySmall?.copyWith(color: context.homeMeta),
      ),
      Gap.gapXs,
      Text(
        value,
        style: AppTypography.tabular(
          empty
              ? context.text.bodyMedium?.copyWith(color: context.homeMeta)
              : context.homeTitle?.copyWith(
                  color: color ?? context.homeInk,
                  fontSize: 17,
                ),
        ),
      ),
      if (note != null)
        Text(
          note!,
          style: context.text.bodySmall?.copyWith(color: context.homeMeta),
        ),
    ],
  );
}
