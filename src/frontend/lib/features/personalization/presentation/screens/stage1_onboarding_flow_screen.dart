import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/widgets/app_text_button.dart';
import 'package:sweepfood/features/personalization/domain/entities/meal_plan_profile.dart';
import 'package:sweepfood/features/personalization/domain/entities/personalization_enums.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/stage1_onboarding_controller.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/stage2_meal_plan_wizard_controller.dart';
import 'package:sweepfood/features/personalization/presentation/screens/stage2_meal_plan_wizard_screen.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/food_icon_grid_tile.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/food_profile_completion_view.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/height_drum_picker.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/personalization_scaffold.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/selection_option_card.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/tactile_ruler_picker.dart';
import 'package:sweepfood/shared/domain/dietary_preference.dart';
import 'package:sweepfood/shared/domain/nutrition_profile.dart';
import 'package:sweepfood/shared/widgets/nutrition_disclaimer_banner.dart';

/// Unified dietary and weekly meal-plan setup.
class Stage1OnboardingFlowScreen extends ConsumerWidget {
  const Stage1OnboardingFlowScreen({this.fromProfile = false, this.section, super.key});

  final bool fromProfile;
  final FoodProfileSection? section;

  void _leaveSetup(BuildContext context, bool saved) {
    if (context.canPop()) {
      context.pop(saved);
    } else {
      context.go(Routes.profile);
    }
  }

  Future<void> _finish(
    BuildContext context,
    WidgetRef ref, {
    required bool skipped,
  }) async {
    if (skipped) {
      if (fromProfile) {
        _leaveSetup(context, false);
      } else {
        context.go(Routes.onboardingPantry);
      }
      return;
    }
    bool synced;
    try {
      synced = await ref
          .read(stage1OnboardingControllerProvider.notifier)
          .submit(skipped: skipped);
    } catch (_) {
      if (context.mounted) context.showSnack(context.l10n.safetySyncError);
      return;
    }
    if (!context.mounted) return;
    if (!synced) {
      context.showSnack(context.l10n.safetySyncPending);
      return;
    }
    if (!fromProfile || section == null ||
        !ref.read(stage1OnboardingControllerProvider.notifier).canEditSection) {
      await showGeneralDialog<void>(
        context: context,
        transitionDuration: AppMotion.resolve(context, AppMotion.stepEnter),
        pageBuilder: (dialogContext, _, _) => FoodProfileCompletionView(
          onContinue: () => Navigator.of(dialogContext).pop(),
        ),
        transitionBuilder: (context, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      );
      if (!context.mounted) return;
    }
    if (fromProfile) {
      _leaveSetup(context, true);
      return;
    }
    context.go(Routes.onboardingPantry);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(stage1OnboardingControllerProvider);
    final ctrl = ref.read(stage1OnboardingControllerProvider.notifier);
    final weekly = ref.watch(stage2MealPlanWizardControllerProvider);
    final weeklyCtrl = ref.read(stage2MealPlanWizardControllerProvider.notifier);
    final goal = state.goal;
    final quick = fromProfile && section != null && ctrl.canEditSection ? section : null;
    final step = quick?.step ?? state.step;
    final isLast = quick != null || ctrl.isLastStep;
    final canContinue = step != 7 ||
        (weekly.schedule.activeMainSlotCount >= 1 &&
            weekly.schedule.plannedWeekdays.isNotEmpty);

    return PersonalizationScaffold(
      totalSteps: quick == null ? ctrl.displayedSteps : 1,
      currentStep: quick == null ? step : 0,
      footer: step == 2 || step == 5
          ? const NutritionDisclaimerBanner(compact: true) : null,
      direction: state.direction,
      stepKey: ValueKey('stage1_step_$step'),
      isSaving: state.isSaving,
      onBack: !ctrl.isFirstStep
          ? ctrl.prevStep
          : fromProfile
              ? () => _leaveSetup(context, false)
              : () => context.go(Routes.onboardingIntro),
      canPopAtRoot: false,
      trailingAction: AppTextButton(
        label: context.l10n.commonSkip,
        onPressed: state.isSaving
            ? null
            : () => _finish(context, ref, skipped: true),
      ),
      primaryLabel: isLast
          ? context.l10n.nutritionProfileSaveCta
          : context.l10n.commonContinue,
      onPrimaryPressed: !canContinue ? null : () {
        if (isLast) {
          if (quick == FoodProfileSection.health) weeklyCtrl.updateBiometrics(state.biometrics, state.goal);
          _finish(context, ref, skipped: false);
        } else {
          ctrl.nextStep();
        }
      },
      body: switch (step) {
        0 => _StepBasics(state: state, ctrl: ctrl),
        1 => _StepHeightWeight(state: state, ctrl: ctrl),
        2 => _StepDietAndHealth(
          state: state,
          onSelectDiet: ctrl.selectDiet,
          onToggleHealth: ctrl.toggleHealthCondition,
        ),
        3 => _StepAllergies(
          state: state,
          onToggleAllergy: ctrl.toggleAllergy,
          onClearAllergies: ctrl.clearAllergies,
        ),
        _ => Stage2WizardStep(
          step: step - 4,
          state: weekly,
          ctrl: weeklyCtrl,
          goal: goal,
        ),
      },
    );
  }
}

class _StepBasics extends StatelessWidget {
  const _StepBasics({required this.state, required this.ctrl});

  final Stage1OnboardingState state;
  final Stage1OnboardingController ctrl;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.xl),
      children: [
        Text(context.l10n.persBasicsTitle, style: context.text.headlineMedium),
        const SizedBox(height: Gap.xs),
        Text(
          context.l10n.persBasicsSubtitle,
          style: context.text.bodyMedium,
        ),
        const SizedBox(height: Gap.lg),
        Row(
          children: [
            Expanded(
              child: SelectionOptionCard(
                title: context.l10n.persSexMale,
                icon: AppIcons.male,
                selected: state.biometrics.sex == BiologicalSex.male,
                onTap: () => ctrl.setSex(BiologicalSex.male),
              ),
            ),
            const SizedBox(width: Gap.sm),
            Expanded(
              child: SelectionOptionCard(
                title: context.l10n.persSexFemale,
                icon: AppIcons.female,
                selected: state.biometrics.sex == BiologicalSex.female,
                onTap: () => ctrl.setSex(BiologicalSex.female),
              ),
            ),
          ],
        ),
        const SizedBox(height: Gap.md),
        TactileRulerPicker(
          label: context.l10n.persAgeLabel,
          unit: context.l10n.persAgeUnit,
          min: BiometricsProfile.minAge,
          max: BiometricsProfile.maxAge,
          value: state.biometrics.age,
          onChanged: ctrl.setAge,
        ),
      ],
    );
  }
}

class _StepHeightWeight extends StatelessWidget {
  const _StepHeightWeight({required this.state, required this.ctrl});

  final Stage1OnboardingState state;
  final Stage1OnboardingController ctrl;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.xl),
      children: [
        Text(context.l10n.persHeightWeightTitle, style: context.text.headlineMedium),
        const SizedBox(height: Gap.xs),
        Text(
          context.l10n.persHeightWeightSubtitle,
          style: context.text.bodyMedium,
        ),
        const SizedBox(height: Gap.lg),
        HeightDrumPicker(
          label: context.l10n.persHeightLabel,
          unit: 'cm',
          minCm: BiometricsProfile.minHeightCm,
          maxCm: BiometricsProfile.maxHeightCm,
          valueCm: state.biometrics.heightCm,
          onChanged: ctrl.setHeightCm,
        ),
        const SizedBox(height: Gap.md),
        TactileRulerPicker(
          label: context.l10n.persWeightLabel,
          unit: 'kg',
          min: BiometricsProfile.minWeightKg,
          max: BiometricsProfile.maxWeightKg,
          value: state.biometrics.weightKg,
          onChanged: ctrl.setWeightKg,
        ),
      ],
    );
  }
}

class _StepDietAndHealth extends StatelessWidget {
  const _StepDietAndHealth({
    required this.state,
    required this.onSelectDiet,
    required this.onToggleHealth,
  });

  final Stage1OnboardingState state;
  final ValueChanged<DietaryPreference> onSelectDiet;
  final ValueChanged<HealthCondition> onToggleHealth;

  static String _dietIcon(DietaryPreference d) => switch (d) {
    DietaryPreference.balanced => 'diet_balanced',
    DietaryPreference.vegetarian => 'diet_vegetarian',
    DietaryPreference.highProtein => 'diet_high_protein',
    DietaryPreference.lowCalorie => 'diet_low_cal',
    DietaryPreference.moreVeg => 'diet_more_veg',
  };

  static String _healthIcon(HealthCondition h) => switch (h) {
    HealthCondition.diabetes => 'health_diabetes',
    HealthCondition.hypertension => 'health_hypertension',
    HealthCondition.gout => 'health_gout',
    HealthCondition.gastritis => 'health_gastritis',
    HealthCondition.ketoLowCarb => 'health_lowcarb',
    HealthCondition.kidneyStone => 'health_kidney_stone',
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final otherDiets = DietaryPreference.values
        .where((d) => d != DietaryPreference.balanced)
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.xl),
      children: [
        Text(
          l10n.persDietHealthTitle,
          style: context.text.headlineMedium,
        ),
        const SizedBox(height: Gap.xs),
        Text(
          l10n.persDietHealthSubtitle,
          style: context.text.bodyMedium,
        ),
        const SizedBox(height: Gap.md),
        FoodIconGridTile(
          title: l10n.persDietBalancedTitle,
          subtitle: l10n.persDietBalancedSubtitle,
          foodIconKey: _dietIcon(DietaryPreference.balanced),
          selected: state.diet == DietaryPreference.balanced,
          onTap: () => onSelectDiet(DietaryPreference.balanced),
        ),
        const SizedBox(height: Gap.md),
        Text(
          l10n.persDietPrioritySection,
          style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: Gap.xs),
        _TwoColumnGrid(
          children: [
            for (final d in otherDiets)
              FoodIconGridTile(
                title: d.label(l10n),
                foodIconKey: _dietIcon(d),
                selected: state.diet == d,
                onTap: () => onSelectDiet(d),
              ),
          ],
        ),
        AnimatedSize(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          child: state.diet == DietaryPreference.balanced
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(top: Gap.sm),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(Gap.sm),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(Radii.md),
                      border: Border.all(
                        color: Theme.of(context).colorScheme.outlineVariant,
                      ),
                    ),
                    child: Text(
                      state.diet.description(l10n),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ),
        ),
        const SizedBox(height: Gap.md),
        Text(
          l10n.persHealthNotesSection,
          style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: Gap.xs),
        _TwoColumnGrid(
          children: [
            for (final h in HealthCondition.values)
              FoodIconGridTile(
                title: h.label(l10n),
                foodIconKey: _healthIcon(h),
                selected: state.healthConditions.contains(h),
                onTap: () => onToggleHealth(h),
              ),
          ],
        ),
      ],
    );
  }
}

class _StepAllergies extends StatelessWidget {
  const _StepAllergies({
    required this.state,
    required this.onToggleAllergy,
    required this.onClearAllergies,
  });

  final Stage1OnboardingState state;
  final ValueChanged<AllergyGroup> onToggleAllergy;
  final VoidCallback onClearAllergies;

  static String _allergyIcon(AllergyGroup g) => switch (g) {
    AllergyGroup.shellfish => 'allergy_shellfish',
    AllergyGroup.fish => 'allergy_fish',
    AllergyGroup.peanut => 'allergy_peanut',
    AllergyGroup.egg => 'allergy_egg',
    AllergyGroup.dairy => 'allergy_dairy',
    AllergyGroup.soy => 'allergy_soy',
    AllergyGroup.gluten => 'allergy_gluten',
    AllergyGroup.sesame => 'allergy_sesame',
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.xl),
      children: [
        Text(
          l10n.safetyAllergyQuestion,
          style: context.text.headlineMedium,
        ),
        const SizedBox(height: Gap.xs),
        Text(
          l10n.safetyAllergyExplanation,
          style: context.text.bodyMedium,
        ),
        const SizedBox(height: Gap.md),
        FoodIconGridTile(
          title: l10n.safetyNoAllergies,
          subtitle: l10n.safetyNoAllergiesDescription,
          foodIconKey: 'diet_balanced',
          selected: state.allergies.isEmpty,
          onTap: onClearAllergies,
        ),
        const SizedBox(height: Gap.md),
        _TwoColumnGrid(
          children: [
            for (final g in AllergyGroup.values)
              FoodIconGridTile(
                title: g.label(l10n),
                subtitle: g.examples(l10n),
                foodIconKey: _allergyIcon(g),
                selected: state.allergies.contains(g),
                isSafetyWarning: true,
                onTap: () => onToggleAllergy(g),
              ),
          ],
        ),
      ],
    );
  }
}

class _TwoColumnGrid extends StatelessWidget {
  const _TwoColumnGrid({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += 2) {
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: children[i]),
              const SizedBox(width: Gap.sm),
              Expanded(
                child: i + 1 < children.length
                    ? children[i + 1]
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      );
      if (i + 2 < children.length) {
        rows.add(const SizedBox(height: Gap.sm));
      }
    }
    return Column(children: rows);
  }
}
