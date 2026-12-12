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
import 'package:sweepfood/features/personalization/presentation/controllers/personalization_controller.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/safety_sync_banner.dart';
import 'package:sweepfood/features/settings/presentation/widgets/food_profile_controls.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/shared/domain/nutrition_profile.dart';
class NutritionProfileScreen extends ConsumerWidget {
  const NutritionProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final saved = ref.watch(personalizationControllerProvider);
    final profile = saved.nutrition;
    final prefs = ref.watch(sessionControllerProvider).asData?.value?.user.rawPreferences
        ?? const <String, dynamic>{};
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
      context.push(Uri(path: Routes.settingsNutritionSetup, queryParameters:
          section != null && progress == FoodSetupProgress.complete ? {'section': section.name} : null).toString());
    }
    Widget heading(String text) => Padding(padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Text(text.toUpperCase(), style: context.text.labelSmall?.copyWith(
        letterSpacing: .66, fontWeight: FontWeight.w700, color: context.homeMeta)));
    Widget panel(Widget child) => Material(color: context.homeCard, clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: context.homeLine)), child: child);
    Widget line() => Divider(indent: 48, height: 1, thickness: 1, color: context.homeLine);
    return EmeraldSystemOverlay(child: Scaffold(
      backgroundColor: context.homeCanvas,
      body: Column(children: [
        EmeraldSplitHeader(title: l10n.nutritionProfileTitle, sheetColor: context.homeCanvas),
        Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 20), children: [
          MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: const SafetySyncBanner(),
          ),
          heading(l10n.foodOverviewHeading),
          panel(Padding(padding: const EdgeInsets.all(16), child: IntrinsicHeight(child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: _Metric(l10n.nutritionProfileDietTitle, profile.diet.label(l10n), color: context.homeBrand)),
              VerticalDivider(width: 24, thickness: 1, color: context.homeLine),
              Expanded(child: _Metric(l10n.nutritionMeasurements,
                dimensions.isEmpty ? l10n.nutritionMeasurementMissing : dimensions,
                empty: dimensions.isEmpty, note: kg == null || cm == null ? null
                    : 'BMI ${NumberFormat('0.0', locale).format(kg * 10000 / (cm * cm))}')),
            ],
          )))),
          heading(l10n.foodSafetyHeading),
          panel(Column(children: [
            FoodProfileRow(icon: AppIcons.shieldAlert, label: l10n.nutritionProfileAllergiesTitle,
              chips: profile.allergies.map((a) => a.label(l10n)).toList(),
              empty: confirmed ? l10n.foodNone : l10n.nutritionNotDeclared,
              warning: true, onTap: () => edit(FoodProfileSection.allergies)),
            line(),
            FoodProfileRow(icon: AppIcons.heartPulse, label: l10n.nutritionProfileHealthTitle,
              chips: profile.healthConditions.map((h) => h.label(l10n)).toList(),
              empty: confirmed ? l10n.foodNone : l10n.nutritionNotDeclared,
              onTap: () => edit(FoodProfileSection.health)),
            line(),
            FoodProfileRow(icon: AppIcons.exclude, label: l10n.safetySyncDisliked,
              chips: profile.dislikedIngredients, limit: 6,
              empty: weekly.completed ? l10n.foodNone : l10n.formNotSetUp,
              onTap: () => edit(FoodProfileSection.ingredients)),
          ])),
          heading(l10n.foodMealHeading),
          panel(Column(children: [
            DefaultServingsControl(value: profile.householdSize),
            line(),
            FoodProfileRow(icon: AppIcons.calendar, label: l10n.setupWeeklyForm,
              empty: weekly.completed ? l10n.foodWeeklySummary(number.format(weekly.targets.dailyKcal),
                  weekly.targets.dailyProteinG, weekly.schedule.plannedWeekdays.length) : l10n.formNotSetUp,
              onTap: () => edit(FoodProfileSection.targets)),
          ])),
        ])),
      ]),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(color: context.homeCanvas, border: Border(top: BorderSide(color: context.homeLine))),
        child: SafeArea(top: false, minimum: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50),
              backgroundColor: context.homeBrand, foregroundColor: context.colors.onPrimary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
            icon: const Icon(AppIcons.edit, size: 16),
            label: Text(switch (progress) {
              FoodSetupProgress.complete => l10n.nutritionCustomize,
              FoodSetupProgress.inProgress => l10n.foodSetupContinue,
              FoodSetupProgress.notStarted => l10n.foodSetupStart,
            }), onPressed: edit),
            Gap.gapXs,
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(AppIcons.info, size: 14, color: context.homeMeta), Gap.gapXs,
              Expanded(child: Text(l10n.nutritionDisclaimer,
                  style: context.text.bodySmall?.copyWith(color: context.homeMeta, height: 1.45))),
            ]),
          ])),
      ),
    ));
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value, {this.note, this.color, this.empty = false});
  final String label, value;
  final String? note;
  final Color? color;
  final bool empty;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(label, style: context.text.bodySmall?.copyWith(color: context.homeMeta)), Gap.gapXs,
    Text(value, style: AppTypography.tabular(empty ? context.text.bodyMedium?.copyWith(color: context.homeMeta)
        : context.homeTitle?.copyWith(color: color ?? context.homeInk, fontSize: 17))),
    if (note != null) Text(note!, style: context.text.bodySmall?.copyWith(color: context.homeMeta)),
  ]);
}
