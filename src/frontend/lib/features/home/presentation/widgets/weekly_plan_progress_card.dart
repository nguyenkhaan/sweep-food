import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/app/theme/app_typography.dart';
import 'package:sweepfood/app/theme/home_theme.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/features/home/presentation/widgets/home_pressable.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_entry.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/personalization_controller.dart';

class WeeklyPlanProgressCard extends ConsumerWidget {
  const WeeklyPlanProgressCard({required this.weeklyPlan, super.key});

  final MealPlan? weeklyPlan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mp = ref.watch(personalizationControllerProvider).mealPlan;

    final plannedCount =
        weeklyPlan?.entries
            .where(
              (entry) =>
                  !mp.completed ||
                  (mp.schedule.plannedWeekdays.contains(entry.date.weekday) &&
                      mp.schedule.effectiveApiSlots.contains(entry.slot.wire)),
            )
            .map(
              (entry) => (
                entry.date.year,
                entry.date.month,
                entry.date.day,
                entry.slot,
              ),
            )
            .toSet()
            .length ??
        0;
    final targetCount = mp.completed
        ? mp.schedule.plannedWeekdays.length *
              mp.schedule.effectiveApiSlots.length
        : 14;
    final safeTarget = targetCount <= 0 ? 14 : targetCount;
    final ratio = (plannedCount / safeTarget).clamp(0.0, 1.0);
    final numbers = NumberFormat.decimalPattern('vi');

    return HomePressable(
      onTap: () =>
          context.push(mp.completed ? Routes.mealPlan : Routes.mealPlanSetup),
      builder: (context, pressed) => Container(
        padding: const EdgeInsets.all(Gap.md),
        decoration: context.homePanel,
        child: Row(
          children: [
            SizedBox.square(
              dimension: 64,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: CircularProgressIndicator(
                      value: ratio,
                      strokeWidth: 4,
                      backgroundColor: context.homeSubtle,
                      color: context.homeBrand,
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$plannedCount/$safeTarget',
                        style: AppTypography.tabular(context.text.titleSmall),
                      ),
                      Text('bữa', style: context.text.labelSmall),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: Gap.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    mp.completed
                        ? 'Kế hoạch tuần này'
                        : 'Thiết lập thực đơn tuần',
                    style: context.homeTitle,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    mp.completed
                        ? '${numbers.format(mp.targets.dailyKcal)} kcal · ${mp.targets.dailyProteinG}g đạm/ngày'
                        : 'Cá nhân hóa calo & ưu tiên đồ sắp hết hạn',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodySmall?.copyWith(
                      color: context.homeMeta,
                    ),
                  ),
                  if (weeklyPlan != null) ...[
                    const SizedBox(height: 6),
                    _WeekDotsStrip(plan: weeklyPlan!),
                  ],
                ],
              ),
            ),
            const SizedBox(width: Gap.xs),
            TrailingIconNudge(
              pressed: pressed,
              icon: AppIcons.chevronRight,
              size: 18,
              color: context.homeMeta,
            ),
          ],
        ),
      ),
    );
  }
}

class _WeekDotsStrip extends StatelessWidget {
  const _WeekDotsStrip({required this.plan});

  final MealPlan plan;

  @override
  Widget build(BuildContext context) {
    final labels = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
    final now = DateTime.now();

    return Row(
      children: [
        for (final day in plan.days.take(7))
          Expanded(
            child: Builder(
              builder: (context) {
                final meals = plan.entries.where(
                  (e) =>
                      DateUtils.isSameDay(day, e.date) &&
                      e.status != MealPlanItemStatus.skipped,
                );
                final cooked =
                    meals.isNotEmpty &&
                    meals.every(
                      (e) => e.status == MealPlanItemStatus.completed,
                    );
                final today = DateUtils.isSameDay(now, day);
                return Semantics(
                  label:
                      '${labels[day.weekday - 1]}, ${today ? "hôm nay, " : ""}${cooked ? "đã nấu" : "chưa nấu"}',
                  child: ExcludeSemantics(
                    child: Column(
                      children: [
                        Text(
                          labels[day.weekday - 1],
                          style: context.text.labelSmall,
                        ),
                        Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: today
                                ? Border.all(color: context.homeBrand, width: 2)
                                : null,
                            color: cooked
                                ? context.homeBrand
                                : context.homeSubtle,
                          ),
                          child: cooked
                              ? Icon(
                                  Icons.check,
                                  size: 10,
                                  color: context.homeCard,
                                )
                              : null,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}
