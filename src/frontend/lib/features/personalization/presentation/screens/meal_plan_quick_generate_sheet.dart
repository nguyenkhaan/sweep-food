import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/features/personalization/domain/entities/personalization_enums.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/personalization_controller.dart';

/// Quick summary sheet shown on 2nd+ visits to `MealPlanScreen` when
/// Stage 2 `meal_plan_profile` is already completed.
class MealPlanQuickGenerateSheet extends ConsumerWidget {
  const MealPlanQuickGenerateSheet({
    required this.onGenerateNow,
    super.key,
  });

  final VoidCallback onGenerateNow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final pers = ref.watch(personalizationControllerProvider);
    final mp = pers.mealPlan;
    final cs = context.colors;
    final sweep = context.sweep;

    final repeatLabel = switch (mp.schedule.repeatPreference) {
      RepeatPreference.varietyHigh => l10n.persRepeatVarietyHigh,
      RepeatPreference.balanced => l10n.persRepeatBalanced,
      RepeatPreference.batchHeavy => l10n.persRepeatBatchHeavy,
    };

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.persQuickSheetTitle,
              style: context.text.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: Gap.xs),
            Text(
              l10n.persQuickSheetSubtitle,
              style: context.text.bodyMedium?.copyWith(
                color: sweep.textSecondary,
              ),
            ),
            const SizedBox(height: Gap.md),
            Container(
              padding: const EdgeInsets.all(Gap.md),
              decoration: BoxDecoration(
                color: cs.surface,
                borderRadius: Radii.brLg,
                border: Border.all(color: sweep.hairline),
              ),
              child: Wrap(
                spacing: Gap.xs,
                runSpacing: Gap.xs,
                children: [
                  _SummaryPill(label: l10n.homeMealServings(pers.nutrition.householdSize)),
                  _SummaryPill(
                    label: l10n.persQuickSheetKcalPerDay(mp.targets.dailyKcal),
                  ),
                  _SummaryPill(
                    label: l10n.persQuickSheetProtein(mp.targets.dailyProteinG),
                  ),
                  _SummaryPill(
                    label: l10n.persQuickSheetDays(
                      mp.schedule.scheduledWeekdayCount,
                    ),
                  ),
                  _SummaryPill(label: repeatLabel),
                ],
              ),
            ),
            Gap.gapXs,
            Text(l10n.mealNutritionBasis, style: context.text.bodySmall),
            const SizedBox(height: Gap.lg),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: sweep.ctaWarm,
                      foregroundColor: sweep.onCtaWarm,
                    ),
                    onPressed: () {
                      Navigator.of(context).pop();
                      onGenerateNow();
                    },
                    child: Text(l10n.persQuickSheetGenerateCta),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryPill extends StatelessWidget {
  const _SummaryPill({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Gap.sm, vertical: 6),
      decoration: BoxDecoration(
        color: context.colors.primaryContainer,
        borderRadius: BorderRadius.circular(Radii.pill),
      ),
      child: Text(
        label,
        style: context.text.labelSmall?.copyWith(
          color: context.colors.primary,
          fontWeight: FontWeight.w700,
          letterSpacing: 0,
        ),
      ),
    );
  }
}
