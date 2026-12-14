import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/app/theme/app_typography.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/features/personalization/domain/entities/meal_plan_profile.dart';
import 'package:sweepfood/features/personalization/domain/services/nutrition_calculator.dart';

class EditableTargetCard extends StatelessWidget {
  const EditableTargetCard({
    required this.dailyProteinG,
    required this.dailyKcal,
    required this.isCustomOverride,
    required this.onEditProtein,
    required this.onEditKcal,
    required this.onResetFormula,
    super.key,
  });

  final int dailyProteinG;
  final int dailyKcal;
  final bool isCustomOverride;
  final ValueChanged<int> onEditProtein;
  final ValueChanged<int> onEditKcal;
  final VoidCallback onResetFormula;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cs = context.colors;
    final sweep = context.sweep;

    return Container(
      padding: const EdgeInsets.all(Gap.md),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLowest,
        borderRadius: Radii.brLg,
        border: Border.all(color: sweep.hairline),
      ),
      child: Column(
        children: [
          IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  child: _TargetMetricButton(
                    valueText: '$dailyProteinG',
                    unitText: l10n.persTargetProteinUnit,
                    onTap: () => _showEditSheet(
                      context,
                      title: l10n.persTargetEditProteinTitle,
                      initial: dailyProteinG,
                      min: NutritionTargets.minDailyProteinG,
                      max: NutritionTargets.maxDailyProteinG,
                      onSave: onEditProtein,
                    ),
                  ),
                ),
                VerticalDivider(width: 1, color: sweep.hairline),
                Expanded(
                  child: _TargetMetricButton(
                    valueText: '$dailyKcal',
                    unitText: l10n.persTargetKcalUnit,
                    onTap: () => _showEditSheet(
                      context,
                      title: l10n.persTargetEditKcalTitle,
                      initial: dailyKcal,
                      min: NutritionTargets.minDailyKcal,
                      max: NutritionTargets.maxDailyKcal,
                      onSave: onEditKcal,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: Gap.sm),
          Divider(height: 1, color: sweep.hairline),
          const SizedBox(height: Gap.xs),
          Row(
            children: [
              Icon(
                isCustomOverride ? AppIcons.edit : AppIcons.check,
                size: 16,
                color: cs.primary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  isCustomOverride
                      ? l10n.persTargetCustomHint
                      : l10n.persTargetAutoHint,
                  style: context.text.bodySmall?.copyWith(
                    color: sweep.textSecondary,
                  ),
                ),
              ),
              if (isCustomOverride)
                TextButton(
                  onPressed: onResetFormula,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(kMinTapTarget, kMinTapTarget),
                  ),
                  child: Text(l10n.persTargetResetCta),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _showEditSheet(
    BuildContext context, {
    required String title,
    required int initial,
    required int min,
    required int max,
    required ValueChanged<int> onSave,
  }) async {
    int? value = initial;
    final result = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(builder: (ctx, refresh) => SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            Gap.lg,
            Gap.md,
            Gap.lg,
            MediaQuery.viewInsetsOf(ctx).bottom + Gap.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: ctx.text.titleLarge),
              const SizedBox(height: Gap.xs),
              Text(
                ctx.l10n.persTargetValidRange(min, max),
                style: ctx.text.bodySmall?.copyWith(
                  color: ctx.sweep.textSecondary,
                ),
              ),
              const SizedBox(height: Gap.md),
              TextFormField(
                initialValue: '$initial',
                autofocus: true,
                selectAllOnFocus: true,
                textInputAction: TextInputAction.done,
                onChanged: (text) => refresh(() {
                  final n = int.tryParse(text);
                  value = n != null && n >= min && n <= max ? n : null;
                }),
                onFieldSubmitted: (_) {
                  if (value != null) Navigator.of(ctx).pop(value);
                },
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  labelText: title,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: Gap.md),
              FilledButton(
                onPressed: value == null ? null : () => Navigator.of(ctx).pop(value),
                child: Text(ctx.l10n.persTargetApplyCta),
              ),
            ],
          ),
        ));
      },
    );
    if (context.mounted && result != null) onSave(result);
  }
}

class _TargetMetricButton extends StatelessWidget {
  const _TargetMetricButton({
    required this.valueText,
    required this.unitText,
    required this.onTap,
  });

  final String valueText;
  final String unitText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    return InkWell(
      borderRadius: Radii.brMd,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Gap.xs),
        child: Column(
          children: [
            Text(
              valueText,
              style: AppTypography.tabular(
                context.text.displaySmall?.copyWith(
                  color: cs.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              unitText,
              style: context.text.bodySmall?.copyWith(
                color: context.sweep.textSecondary,
              ),
            ),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(AppIcons.edit, size: 14, color: cs.primary),
              Gap.gapXs,
              Text(context.l10n.commonEdit, style: context.text.labelMedium?.copyWith(color: cs.primary)),
            ]),
          ],
        ),
      ),
    );
  }
}

class FormulaDisclosureCard extends StatelessWidget {
  const FormulaDisclosureCard({
    required this.breakdown,
    required this.activityLabel,
    required this.weightKg,
    required this.isCustomOverride,
    super.key,
  });

  final ComputedNutritionBreakdown breakdown;
  final String activityLabel;
  final int weightKg;
  final bool isCustomOverride;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cs = context.colors;
    final sweep = context.sweep;

    final goalSign = breakdown.goalDeltaPercent > 0
        ? '+${breakdown.goalDeltaPercent}%'
        : (breakdown.goalDeltaPercent < 0
              ? '${breakdown.goalDeltaPercent}%'
              : '±0%');

    return Container(
      padding: const EdgeInsets.all(Gap.md),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLowest,
        borderRadius: Radii.brLg,
        border: Border.all(color: sweep.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.persFormulaTitle,
            style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: Gap.sm),
          if (isCustomOverride)
            Text(
              l10n.persFormulaCustomNote,
              style: context.text.bodySmall?.copyWith(
                color: sweep.textSecondary,
              ),
            )
          else ...[
            _FormulaRow(
              label: l10n.persFormulaBmrLabel,
              value: '${breakdown.bmr} kcal',
            ),
            const SizedBox(height: 6),
            _FormulaRow(
              label: activityLabel,
              value: '${breakdown.tdee} kcal',
            ),
            const SizedBox(height: 6),
            _FormulaRow(
              label: l10n.persFormulaGoalDeltaLabel(goalSign),
              value: '${breakdown.dailyKcal} kcal',
            ),
            const SizedBox(height: 6),
            _FormulaRow(
              label: l10n.persFormulaMinProteinLabel(
                '${breakdown.proteinFactorPerKg}',
                weightKg,
              ),
              value: '${breakdown.dailyProteinG} g',
            ),
          ],
        ],
      ),
    );
  }
}

class _FormulaRow extends StatelessWidget {
  const _FormulaRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: context.text.bodySmall?.copyWith(
              color: context.sweep.textSecondary,
            ),
          ),
        ),
        Text(
          value,
          style: AppTypography.tabular(
            context.text.bodySmall?.copyWith(
              color: context.colors.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
