import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/features/personalization/domain/entities/personalization_enums.dart';
import 'package:sweepfood/features/personalization/domain/services/nutrition_calculator.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/personalization_controller.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/stage2_meal_plan_wizard_controller.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/editable_target_card.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/food_icon_grid_tile.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/ingredient_chip_cloud.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/meal_photo_toggle_card.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/milestone_celebration_view.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/personalization_scaffold.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/repeat_pattern_card.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/selection_option_card.dart';
import 'package:sweepfood/shared/widgets/nutrition_disclaimer_banner.dart';

/// Stage 2: Deep 7-step Weekly Meal-Plan Setup Wizard (Solo v1) + Milestone Celebration.
class Stage2MealPlanWizardScreen extends ConsumerWidget {
  const Stage2MealPlanWizardScreen({this.isEditMode = false, super.key});

  final bool isEditMode;

  Future<void> _completeAndReturn(BuildContext context, WidgetRef ref) async {
    bool synced;
    try {
      synced = await ref
          .read(stage2MealPlanWizardControllerProvider.notifier)
          .submit();
    } catch (_) {
      if (context.mounted) context.showSnack(context.l10n.safetySyncError);
      return;
    }
    if (!context.mounted) return;
    if (!synced) {
      context.showSnack(context.l10n.safetySyncPending);
    }
    context.pop(!isEditMode);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(stage2MealPlanWizardControllerProvider);
    final ctrl = ref.read(stage2MealPlanWizardControllerProvider.notifier);
    final goal = ref
        .watch(personalizationControllerProvider)
        .personalization
        .primaryGoal;

    final primaryLabel = state.isCelebration
        ? (isEditMode ? 'Lưu thay đổi' : 'Tạo thực đơn tuần đầu tiên')
        : context.l10n.commonContinue;

    return PersonalizationScaffold(
      totalSteps: Stage2WizardState.totalInputSteps,
      currentStep: state.step.clamp(0, Stage2WizardState.totalInputSteps - 1),
      direction: state.direction,
      stepKey: ValueKey('stage2_step_${state.step}'),
      isSaving: state.isSaving,
      hideChrome: state.isCelebration,
      headerPill: Container(
        padding: const EdgeInsets.symmetric(horizontal: Gap.sm, vertical: 4),
        decoration: BoxDecoration(
          color: context.colors.primaryContainer,
          borderRadius: BorderRadius.circular(Radii.pill),
        ),
        child: Text(
          'Thực đơn 1 người',
          style: context.text.labelSmall?.copyWith(
            color: context.colors.primary,
            fontWeight: FontWeight.w700,
            letterSpacing: 0,
          ),
        ),
      ),
      trailingAction: IconButton(
        tooltip: context.l10n.commonClose,
        icon: const Icon(AppIcons.close),
        onPressed: state.isSaving ? null : () => context.pop(false),
      ),
      onBack: state.step > 0 && !state.isCelebration ? ctrl.prevStep : null,
      secondaryBottomAction: state.step == 0
          ? TextButton(
              onPressed: ctrl.jumpToCustomTargets,
              child: const Text(
                'Tôi đã biết chỉ số calo & đạm của mình',
                style: TextStyle(decoration: TextDecoration.underline),
              ),
            )
          : null,
      bottomSummary: _buildBottomSummary(context, state),
      primaryLabel: primaryLabel,
      onPrimaryPressed: state.canContinue
          ? () {
              if (state.isCelebration) {
                _completeAndReturn(context, ref);
              } else {
                ctrl.nextStep();
              }
            }
          : null,
      body: switch (state.step) {
        0 => _StepActivity(state: state, ctrl: ctrl),
        1 => _StepTargets(state: state, ctrl: ctrl, goal: goal),
        2 => _StepStyleAndTaste(state: state, ctrl: ctrl),
        3 => _StepSchedule(state: state, ctrl: ctrl),
        4 => _StepRepeat(state: state, ctrl: ctrl),
        _ => MilestoneCelebrationView(
          totalMeals: state.schedule.totalPlannedMeals,
        ),
      },
    );
  }

  Widget? _buildBottomSummary(BuildContext context, Stage2WizardState state) {
    if (state.step != 3) return null;
    final preview = NutritionCalculator.computePerMealPreview(
      dailyKcal: state.targets.dailyKcal,
      dailyProteinG: state.targets.dailyProteinG,
      schedule: state.schedule,
    );
    return Text(
      '${state.schedule.plannedWeekdays.length} ngày · ${state.schedule.totalPlannedMeals} bữa · ~${preview.kcalPerMeal} kcal & ${preview.proteinPerMeal}g đạm/bữa',
      textAlign: TextAlign.center,
      style: context.text.bodySmall?.copyWith(
        color: context.sweep.textSecondary,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class _StepActivity extends StatelessWidget {
  const _StepActivity({required this.state, required this.ctrl});
  final Stage2WizardState state;
  final Stage2MealPlanWizardController ctrl;

  static (String, String) _copy(ActivityLevel level) => switch (level) {
    ActivityLevel.sedentary => (
      'Ít vận động',
      'Ngồi văn phòng là chính, ít tập thể dục',
    ),
    ActivityLevel.lightlyActive => (
      'Vận động nhẹ',
      'Tập nhẹ 1–2 buổi/tuần hoặc hay đi bộ',
    ),
    ActivityLevel.moderatelyActive => (
      'Vận động vừa',
      'Tập thể thao 3–4 buổi/tuần',
    ),
    ActivityLevel.veryActive => (
      'Rất năng động',
      'Tập nặng 5–6 buổi/tuần',
    ),
    ActivityLevel.athlete => (
      'Cường độ cao',
      'Tập mỗi ngày hoặc công việc lao động thể lực',
    ),
  };

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.xl),
      children: [
        Text('Mức độ vận động của bạn?', style: context.text.headlineMedium),
        const SizedBox(height: Gap.xs),
        Text(
          'Tính cả tập thể dục và cường độ đi lại trong công việc hàng ngày.',
          style: context.text.bodyMedium,
        ),
        const SizedBox(height: Gap.lg),
        for (final level in ActivityLevel.values) ...[
          SelectionOptionCard(
            title: _copy(level).$1,
            subtitle: _copy(level).$2,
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

    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.xl),
      children: [
        Text('Mục tiêu mỗi ngày của bạn', style: context.text.headlineMedium),
        const SizedBox(height: Gap.xs),
        Text(
          'Thực đơn tuần sẽ cố gắng bám sát hai con số này mỗi ngày.',
          style: context.text.bodyMedium,
        ),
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
          activityLabel:
              '× ${state.biometrics.activityLevel.tdeeFactor} mức độ vận động',
          weightKg: state.biometrics.weightKg,
          isCustomOverride: state.targets.isCustomOverride,
        ),
        const SizedBox(height: Gap.md),
        const NutritionDisclaimerBanner(compact: true),
      ],
    );
  }
}

class _StepStyleAndTaste extends StatelessWidget {
  const _StepStyleAndTaste({required this.state, required this.ctrl});
  final Stage2WizardState state;
  final Stage2MealPlanWizardController ctrl;

  static (String, String) _styleCopy(CookingStyle s) => switch (s) {
    CookingStyle.homeRice => ('Cơm nhà quen thuộc', 'Món mặn, canh, rau'),
    CookingStyle.quickEasy => ('Nhanh gọn', 'Ít công đoạn'),
    CookingStyle.batchCooking => (
      'Nấu 1 lần nhiều bữa',
      'Tiết kiệm thời gian đứng bếp',
    ),
    CookingStyle.spicyBold => ('Đậm đà / Cay nồng', 'Kho tiêu, sả ớt'),
    CookingStyle.lightVeggie => ('Thanh đạm nhiều rau', 'Luộc, hấp, canh'),
    CookingStyle.eatClean => ('Eat Clean', 'Ít dầu mỡ'),
    CookingStyle.noodleSoup => ('Món nước đổi gió', 'Bún, phở, miến'),
    CookingStyle.budgetFriendly => ('Tiết kiệm bình dân', 'Nguyên liệu dễ mua'),
  };

  @override
  Widget build(BuildContext context) {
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
                  title: _styleCopy(a).$1,
                  subtitle: _styleCopy(a).$2,
                  foodIconKey: a.foodIconKey,
                  selected: state.cookingStyles.contains(a),
                  onTap: () => ctrl.toggleCookingStyle(a),
                ),
              ),
              const SizedBox(width: Gap.sm),
              Expanded(
                child: b != null
                    ? FoodIconGridTile(
                        title: _styleCopy(b).$1,
                        subtitle: _styleCopy(b).$2,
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
        Text(
          'Gu ăn uống trong tuần của bạn?',
          style: context.text.headlineMedium,
        ),
        const SizedBox(height: Gap.xs),
        Text(
          'Chọn tối đa 3 phong cách và thêm nguyên liệu bạn thích hoặc muốn tránh.',
          style: context.text.bodyMedium,
        ),
        const SizedBox(height: Gap.md),
        ...rows,
        const SizedBox(height: Gap.sm),
        IngredientChipCloud(
          title: 'Nguyên liệu muốn tránh',
          subtitle: 'Sẽ không đưa vào thực đơn tuần của bạn.',
          hintText: 'Tìm nguyên liệu (vd: hành lá, khổ qua...)',
          selectedItems: state.dislikedIngredients,
          quickSuggestions: const [
            QuickIngredientSuggestion('Hành lá', 'ing_onion'),
            QuickIngredientSuggestion('Rau mùi', 'ing_herb'),
            QuickIngredientSuggestion('Nấm', 'ing_mushroom'),
            QuickIngredientSuggestion('Đậu phụ', 'ing_tofu'),
            QuickIngredientSuggestion('Ớt cay', 'ing_chili'),
            QuickIngredientSuggestion('Khổ qua', 'ing_bitter_melon'),
          ],
          onAdd: ctrl.addDislikedIngredient,
          onRemove: ctrl.removeDislikedIngredient,
        ),
        const SizedBox(height: Gap.md),
        IngredientChipCloud(
          title: 'Nguyên liệu yêu thích',
          subtitle: 'Ưu tiên xuất hiện thường xuyên hơn khi phù hợp.',
          hintText: 'Tìm nguyên liệu (vd: thịt gà, trứng...)',
          selectedItems: state.lovedIngredients,
          quickSuggestions: const [
            QuickIngredientSuggestion('Thịt gà', 'ing_chicken'),
            QuickIngredientSuggestion('Thịt bò', 'ing_beef'),
            QuickIngredientSuggestion('Thịt heo', 'ing_pork'),
            QuickIngredientSuggestion('Tôm', 'ing_shrimp'),
            QuickIngredientSuggestion('Trứng', 'ing_egg'),
            QuickIngredientSuggestion('Khoai lang', 'ing_sweet_potato'),
          ],
          onAdd: ctrl.addLovedIngredient,
          onRemove: ctrl.removeLovedIngredient,
        ),
        const SizedBox(height: Gap.sm),
        Text(
          'Mục này chỉ điều chỉnh sở thích — không thay thế cài đặt Dị ứng an toàn.',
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

  static const _weekdays = [
    (1, 'Thứ 2'),
    (2, 'Thứ 3'),
    (3, 'Thứ 4'),
    (4, 'Thứ 5'),
    (5, 'Thứ 6'),
    (6, 'Thứ 7'),
    (7, 'Chủ nhật'),
  ];

  @override
  Widget build(BuildContext context) {
    final s = state.schedule;
    final now = DateTime.now();

    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.xl),
      children: [
        Text(
          'Lên kế hoạch cho bữa nào và ngày nào?',
          style: context.text.headlineMedium,
        ),
        const SizedBox(height: Gap.xs),
        Text(
          'Tắt những bữa bạn tự ăn ngoài để thực đơn gọn và sát thực tế.',
          style: context.text.bodyMedium,
        ),
        const SizedBox(height: Gap.md),
        MealPhotoToggleCard(
          title: 'Bữa sáng',
          imageAsset: 'assets/images/meal_slots/meal_breakfast.webp',
          enabled: s.hasBreakfast,
          onToggle: () => ctrl.toggleMainMealSlot('BREAKFAST'),
          showSegmentWhenEnabled: false,
          toggleLeftLabel: 'Mình không ăn sáng',
          toggleRightLabel: 'Mình tự lo bữa sáng',
          isRightSelected:
              s.breakfastOffReason == BreakfastOffReason.selfManaged,
          onSegmentChanged: (right) => ctrl.setBreakfastOffReason(
            right ? BreakfastOffReason.selfManaged : BreakfastOffReason.skip,
          ),
        ),
        const SizedBox(height: Gap.sm),
        MealPhotoToggleCard(
          title: 'Bữa trưa',
          imageAsset: 'assets/images/meal_slots/meal_lunch.webp',
          enabled: s.hasLunch,
          onToggle: () => ctrl.toggleMainMealSlot('LUNCH'),
        ),
        const SizedBox(height: Gap.sm),
        MealPhotoToggleCard(
          title: 'Bữa tối',
          imageAsset: 'assets/images/meal_slots/meal_dinner.webp',
          enabled: s.hasDinner,
          onToggle: () => ctrl.toggleMainMealSlot('DINNER'),
        ),
        const SizedBox(height: Gap.sm),
        Container(
          decoration: BoxDecoration(
            color: context.colors.surfaceContainerLowest,
            borderRadius: Radii.brLg,
            border: Border.all(color: context.sweep.hairline),
          ),
          child: Column(
            children: [
              SwitchListTile.adaptive(
                title: const Text('Bữa phụ sáng'),
                value: s.includeMorningSnack,
                onChanged: ctrl.setMorningSnack,
              ),
              Divider(height: 1, color: context.sweep.hairline),
              SwitchListTile.adaptive(
                title: const Text('Bữa phụ chiều'),
                value: s.includeAfternoonSnack,
                onChanged: ctrl.setAfternoonSnack,
              ),
            ],
          ),
        ),
        const SizedBox(height: Gap.lg),
        Text(
          'Các ngày lên thực đơn',
          style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: Gap.xs),
        Wrap(
          spacing: Gap.xs,
          runSpacing: Gap.xs,
          children: [
            for (final (dayNum, label) in _weekdays)
              FilterChip(
                label: Text(label),
                selected: s.plannedWeekdays.contains(dayNum),
                onSelected: (_) => ctrl.toggleWeekday(dayNum),
              ),
          ],
        ),
        const SizedBox(height: Gap.lg),
        Text(
          'Ngày bắt đầu',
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
                      ? 'Hôm nay'
                      : (offset == 1
                            ? 'Ngày mai'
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
    final pref = state.schedule.repeatPreference;
    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.xl),
      children: [
        Text(
          'Bạn thoải mái ăn lặp món tới mức nào?',
          style: context.text.headlineMedium,
        ),
        const SizedBox(height: Gap.xs),
        Text(
          'Nấu một lần ăn 2–3 bữa giúp tiết kiệm thời gian bếp núc, nhưng có người lại thích đổi món liên tục.',
          style: context.text.bodyMedium,
        ),
        const SizedBox(height: Gap.lg),
        RepeatPatternCard(
          title: 'Đổi món liên tục',
          subtitle: 'Không lặp quá 2 lần cả tuần. Đa dạng nhất.',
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
          title: 'Cân bằng tiện lợi',
          subtitle: 'Vài bữa trưa nấu gọn 2 lần, bữa tối đổi món đa dạng.',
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
          title: 'Nấu 1 mẻ ăn nhiều bữa',
          subtitle: 'Nấu 1 nồi lớn cho nhiều bữa trưa. Ít đứng bếp nhất.',
          icon: RepeatPreference.batchHeavy.icon,
          dayIconKeys: List.filled(7, 'diet_more_veg'),
          selected: pref == RepeatPreference.batchHeavy,
          onTap: () => ctrl.setRepeatPreference(RepeatPreference.batchHeavy),
        ),
      ],
    );
  }
}
