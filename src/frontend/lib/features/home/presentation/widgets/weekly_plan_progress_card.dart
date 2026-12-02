import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/app/theme/app_typography.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/features/home/presentation/widgets/home_pressable.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/personalization_controller.dart';

/// Compact horizontal Weekly Plan Progress card with a `52dp` interactive
/// `fl_chart` PieChart ring indicator (anti-SaaS: indicator, not a heavy chart).
class WeeklyPlanProgressCard extends ConsumerStatefulWidget {
  const WeeklyPlanProgressCard({required this.weeklyPlan, super.key});

  final MealPlan? weeklyPlan;

  @override
  ConsumerState<WeeklyPlanProgressCard> createState() =>
      _WeeklyPlanProgressCardState();
}

class _WeeklyPlanProgressCardState
    extends ConsumerState<WeeklyPlanProgressCard> {
  int? _touchedIndex;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final sweep = context.sweep;
    final mp = ref.watch(personalizationControllerProvider).mealPlan;

    final plannedCount = widget.weeklyPlan?.entries.length ?? 0;
    final targetCount = mp.completed ? mp.schedule.totalPlannedMeals : 14;
    final safeTarget = targetCount <= 0 ? 14 : targetCount;
    final ratio = (plannedCount / safeTarget).clamp(0.0, 1.0);
    final remaining = (safeTarget - plannedCount).clamp(0, safeTarget);

    final centerText = switch (_touchedIndex) {
      0 => '$plannedCount',
      1 => '$remaining',
      _ => '$plannedCount/$safeTarget',
    };

    return HomePressable(
      onTap: () => context.push(
        mp.completed ? Routes.mealPlan : Routes.mealPlanSetup,
      ),
      builder: (context, pressed) => Container(
        padding: const EdgeInsets.all(Gap.md),
        decoration: BoxDecoration(
          color: cs.surfaceContainerLowest,
          borderRadius: Radii.brLg,
          border: Border.all(color: sweep.hairline),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 56,
              height: 56,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  PieChart(
                    PieChartData(
                      startDegreeOffset: -90,
                      sectionsSpace: 0,
                      centerSpaceRadius: 18,
                      pieTouchData: PieTouchData(
                        touchCallback: (event, response) {
                          if (!event.isInterestedForInteractions ||
                              response?.touchedSection == null) {
                            if (_touchedIndex != null) {
                              setState(() => _touchedIndex = null);
                            }
                            return;
                          }
                          final idx =
                              response!.touchedSection!.touchedSectionIndex;
                          if (idx != _touchedIndex) {
                            AppHaptics.selection();
                            setState(() => _touchedIndex = idx);
                          }
                        },
                      ),
                      sections: [
                        PieChartSectionData(
                          value: ratio <= 0 ? 0.01 : ratio * 100,
                          color: ratio <= 0
                              ? cs.surfaceContainerHighest
                              : cs.primary,
                          radius: _touchedIndex == 0 ? 11 : 8,
                          showTitle: false,
                        ),
                        PieChartSectionData(
                          value: (1 - ratio) * 100,
                          color: cs.surfaceContainerHighest,
                          radius: _touchedIndex == 1 ? 11 : 8,
                          showTitle: false,
                        ),
                      ],
                    ),
                    swapAnimationDuration: AppMotion.resolve(
                      context,
                      const Duration(milliseconds: 380),
                    ),
                    swapAnimationCurve: AppMotion.easeOutEmil,
                  ),
                  AnimatedSwitcher(
                    duration: AppMotion.resolve(
                      context,
                      const Duration(milliseconds: 160),
                    ),
                    child: Text(
                      centerText,
                      key: ValueKey(centerText),
                      style: AppTypography.tabular(
                        context.text.labelSmall?.copyWith(
                          letterSpacing: 0,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: cs.onSurface,
                        ),
                      ),
                    ),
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
                    style: context.text.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    mp.completed
                        ? '${mp.targets.dailyKcal} kcal · ${mp.targets.dailyProteinG}g đạm/ngày'
                        : 'Cá nhân hóa calo & ưu tiên đồ sắp hết hạn',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodySmall?.copyWith(
                      color: sweep.textSecondary,
                    ),
                  ),
                  if (widget.weeklyPlan != null) ...[
                    const SizedBox(height: 6),
                    _WeekDotsStrip(plan: widget.weeklyPlan!),
                  ],
                ],
              ),
            ),
            const SizedBox(width: Gap.xs),
            TrailingIconNudge(
              pressed: pressed,
              icon: AppIcons.chevronRight,
              size: 18,
              color: sweep.textTertiary,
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
    final cs = context.colors;
    final sweep = context.sweep;
    final now = DateTime.now();

    return Row(
      children: [
        for (var i = 0; i < plan.days.length && i < 7; i++) ...[
          if (i > 0) const SizedBox(width: 5),
          Builder(
            builder: (context) {
              final day = plan.days[i];
              final hasMeal = plan.entries.any(
                (e) =>
                    e.date.year == day.year &&
                    e.date.month == day.month &&
                    e.date.day == day.day,
              );
              final isToday =
                  day.year == now.year &&
                  day.month == now.month &&
                  day.day == now.day;
              return Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: hasMeal
                      ? cs.primary
                      : (isToday
                            ? sweep.ctaWarm.withValues(alpha: 0.45)
                            : cs.surfaceContainerHighest),
                ),
              );
            },
          ),
        ],
      ],
    );
  }
}
