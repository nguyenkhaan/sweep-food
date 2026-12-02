import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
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
    final pers = ref.watch(personalizationControllerProvider);
    final mp = pers.mealPlan;
    final cs = context.colors;
    final sweep = context.sweep;

    final repeatLabel = switch (mp.schedule.repeatPreference) {
      RepeatPreference.varietyHigh => 'Đổi món liên tục',
      RepeatPreference.balanced => 'Cân bằng tiện lợi',
      RepeatPreference.batchHeavy => 'Nấu 1 mẻ nhiều bữa',
    };

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Thực đơn tuần thông minh',
              style: context.text.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: Gap.xs),
            Text(
              'Ưu tiên nguyên liệu sắp hết hạn trong tủ lạnh kết hợp mục tiêu của bạn.',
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
                  const _SummaryPill(label: '1 người'),
                  _SummaryPill(label: '${mp.targets.dailyKcal} kcal/ngày'),
                  _SummaryPill(label: '${mp.targets.dailyProteinG}g đạm'),
                  _SummaryPill(
                    label: '${mp.schedule.plannedWeekdays.length} ngày',
                  ),
                  _SummaryPill(label: repeatLabel),
                ],
              ),
            ),
            const SizedBox(height: Gap.lg),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(AppIcons.edit, size: 17),
                    label: const Text('Chỉnh sửa'),
                    onPressed: () {
                      Navigator.of(context).pop();
                      context.push(Routes.mealPlanSetup, extra: true);
                    },
                  ),
                ),
                const SizedBox(width: Gap.sm),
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
                    child: const Text('Tạo thực đơn ngay'),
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
