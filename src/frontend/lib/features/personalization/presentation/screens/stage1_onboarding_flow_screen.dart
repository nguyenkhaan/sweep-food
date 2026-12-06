import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/widgets/app_text_button.dart';
import 'package:sweepfood/features/personalization/domain/entities/meal_plan_profile.dart';
import 'package:sweepfood/features/personalization/domain/entities/personalization_enums.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/stage1_onboarding_controller.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/food_icon_grid_tile.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/height_drum_picker.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/personalization_scaffold.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/selection_option_card.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/tactile_ruler_picker.dart';
import 'package:sweepfood/shared/domain/dietary_preference.dart';
import 'package:sweepfood/shared/domain/nutrition_profile.dart';
import 'package:sweepfood/shared/widgets/nutrition_disclaimer_banner.dart';

/// Stage 1: Fast 4-step first-run onboarding (Biometrics -> Diet/Health -> Allergies)
/// -> navigates to `Routes.onboardingPantry`.
class Stage1OnboardingFlowScreen extends ConsumerWidget {
  const Stage1OnboardingFlowScreen({super.key});

  Future<void> _finish(
    BuildContext context,
    WidgetRef ref, {
    required bool skipped,
  }) async {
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
    }
    context.push(Routes.onboardingPantry);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(stage1OnboardingControllerProvider);
    final ctrl = ref.read(stage1OnboardingControllerProvider.notifier);
    final isLast = state.step == Stage1OnboardingState.totalSteps - 1;

    return PersonalizationScaffold(
      totalSteps: Stage1OnboardingState.totalSteps,
      currentStep: state.step,
      direction: state.direction,
      stepKey: ValueKey('stage1_step_${state.step}'),
      isSaving: state.isSaving,
      onBack: state.step > 0 ? ctrl.prevStep : null,
      trailingAction: AppTextButton(
        label: context.l10n.commonSkip,
        onPressed: state.isSaving
            ? null
            : () => _finish(context, ref, skipped: true),
      ),
      primaryLabel: context.l10n.commonContinue,
      onPrimaryPressed: () {
        if (isLast) {
          _finish(context, ref, skipped: false);
        } else {
          ctrl.nextStep();
        }
      },
      body: switch (state.step) {
        0 => _StepBasics(state: state, ctrl: ctrl),
        1 => _StepHeightWeight(state: state, ctrl: ctrl),
        2 => _StepDietAndHealth(
          state: state,
          onSelectDiet: ctrl.selectDiet,
          onToggleHealth: ctrl.toggleHealthCondition,
        ),
        _ => _StepAllergies(
          state: state,
          onToggleAllergy: ctrl.toggleAllergy,
          onClearAllergies: ctrl.clearAllergies,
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
        Text('Thông tin cơ bản của bạn', style: context.text.headlineMedium),
        const SizedBox(height: Gap.xs),
        Text(
          'Giúp SweepFood gợi ý khẩu phần và dinh dưỡng sát với thể trạng của bạn.',
          style: context.text.bodyMedium,
        ),
        const SizedBox(height: Gap.lg),
        Row(
          children: [
            Expanded(
              child: SelectionOptionCard(
                title: 'Nam',
                icon: AppIcons.profile,
                selected: state.biometrics.sex == BiologicalSex.male,
                onTap: () => ctrl.setSex(BiologicalSex.male),
              ),
            ),
            const SizedBox(width: Gap.sm),
            Expanded(
              child: SelectionOptionCard(
                title: 'Nữ',
                icon: AppIcons.profile,
                selected: state.biometrics.sex == BiologicalSex.female,
                onTap: () => ctrl.setSex(BiologicalSex.female),
              ),
            ),
          ],
        ),
        const SizedBox(height: Gap.md),
        TactileRulerPicker(
          label: 'Tuổi',
          unit: 'tuổi',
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
        Text('Chiều cao & Cân nặng', style: context.text.headlineMedium),
        const SizedBox(height: Gap.xs),
        Text(
          'Cuộn chọn chiều cao và kéo thước cân nặng.',
          style: context.text.bodyMedium,
        ),
        const SizedBox(height: Gap.lg),
        HeightDrumPicker(
          label: 'Chiều cao',
          unit: 'cm',
          minCm: BiometricsProfile.minHeightCm,
          maxCm: BiometricsProfile.maxHeightCm,
          valueCm: state.biometrics.heightCm,
          onChanged: ctrl.setHeightCm,
        ),
        const SizedBox(height: Gap.md),
        TactileRulerPicker(
          label: 'Cân nặng',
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
          'Bạn có theo chế độ ăn hay kiêng khem gì không?',
          style: context.text.headlineMedium,
        ),
        const SizedBox(height: Gap.xs),
        Text(
          'Mặc định gợi ý mọi món ngon. Chọn nếu bạn cần lọc riêng.',
          style: context.text.bodyMedium,
        ),
        const SizedBox(height: Gap.md),
        FoodIconGridTile(
          title: 'Ăn uống cân bằng',
          subtitle: 'Không kiêng đặc biệt — mọi nguyên liệu trong kho',
          foodIconKey: _dietIcon(DietaryPreference.balanced),
          selected: state.diet == DietaryPreference.balanced,
          onTap: () => onSelectDiet(DietaryPreference.balanced),
        ),
        const SizedBox(height: Gap.md),
        Text(
          'Chế độ ưu tiên',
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
        const SizedBox(height: Gap.md),
        Text(
          'Lưu ý sức khỏe (chọn nhiều)',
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
        const SizedBox(height: Gap.md),
        const NutritionDisclaimerBanner(compact: true),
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
