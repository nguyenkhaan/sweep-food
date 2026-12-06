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
                    unitText: 'g đạm / ngày',
                    onTap: () => _showEditSheet(
                      context,
                      title: 'Chỉnh mục tiêu đạm (g)',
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
                    unitText: 'kcal / ngày',
                    onTap: () => _showEditSheet(
                      context,
                      title: 'Chỉnh mục tiêu calo (kcal)',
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
                      ? 'Đang dùng chỉ số bạn tự nhập (chạm số để sửa)'
                      : 'Tính tự động theo công thức · chạm vào số để chỉnh tay',
                  style: context.text.bodySmall?.copyWith(
                    color: sweep.textSecondary,
                  ),
                ),
              ),
              if (isCustomOverride)
                TextButton(
                  onPressed: onResetFormula,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text('Đặt lại'),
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
    final controller = TextEditingController(text: '$initial');
    final result = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return Padding(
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
                'Giá trị hợp lệ từ $min đến $max',
                style: ctx.text.bodySmall?.copyWith(
                  color: ctx.sweep.textSecondary,
                ),
              ),
              const SizedBox(height: Gap.md),
              TextField(
                controller: controller,
                autofocus: true,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: Gap.md),
              FilledButton(
                onPressed: () {
                  final parsed = int.tryParse(controller.text.trim());
                  if (parsed != null) {
                    Navigator.of(ctx).pop(parsed.clamp(min, max));
                  }
                },
                child: const Text('Áp dụng'),
              ),
            ],
          ),
        );
      },
    );
    controller.dispose();
    if (result != null) onSave(result);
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
            'Công thức tính minh bạch',
            style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: Gap.sm),
          if (isCustomOverride)
            Text(
              'Bạn đang dùng chỉ số tự nhập. Chọn "Đặt lại" ở thẻ trên nếu muốn tính lại theo Mifflin-St Jeor.',
              style: context.text.bodySmall?.copyWith(
                color: sweep.textSecondary,
              ),
            )
          else ...[
            _FormulaRow(
              label: 'Chuyển hóa cơ bản (Mifflin-St Jeor)',
              value: '${breakdown.bmr} kcal',
            ),
            const SizedBox(height: 6),
            _FormulaRow(
              label: activityLabel,
              value: '${breakdown.tdee} kcal',
            ),
            const SizedBox(height: 6),
            _FormulaRow(
              label: '$goalSign điều chỉnh theo mục tiêu',
              value: '${breakdown.dailyKcal} kcal',
            ),
            const SizedBox(height: 6),
            _FormulaRow(
              label:
                  'Đạm tối thiểu (${breakdown.proteinFactorPerKg}g × $weightKg kg)',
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
