import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/app/theme/app_typography.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/features/home/presentation/widgets/home_pressable.dart';
import 'package:sweepfood/features/reports/domain/entities/waste_reduction_summary.dart';

/// Food Rescue Impact Card with 3 tabular KPIs and the sole `fl_chart` BarChart
/// canvas on Home (Apple Health-style Header Live Readout + touch scrub).
class FoodRescueImpactCard extends StatefulWidget {
  const FoodRescueImpactCard({required this.summary, super.key});

  final WasteReductionSummary? summary;

  @override
  State<FoodRescueImpactCard> createState() => _FoodRescueImpactCardState();
}

class _FoodRescueImpactCardState extends State<FoodRescueImpactCard> {
  int? _touchedBarIndex;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final sweep = context.sweep;
    final summary = widget.summary;
    final hasData = summary != null && !summary.isEmpty;
    final bars = summary?.weeklyBars ?? const <WasteReductionBar>[];
    final hasNonZeroBars = bars.any((b) => b.value > 0);

    final readout = (_touchedBarIndex != null &&
            _touchedBarIndex! >= 0 &&
            _touchedBarIndex! < bars.length)
        ? '${bars[_touchedBarIndex!].label} · ${bars[_touchedBarIndex!].value} nguyên liệu đã cứu'
        : (summary?.periodLabel ?? 'Tháng này');

    return Container(
      padding: const EdgeInsets.all(Gap.md),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLowest,
        borderRadius: Radii.brLg,
        border: Border.all(color: sweep.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Nhật ký giải cứu',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: Gap.xs),
              HomePressable(
                onTap: () => context.push(Routes.reports),
                builder: (context, pressed) => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Chi tiết',
                      style: context.text.labelMedium?.copyWith(
                        color: cs.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 2),
                    TrailingIconNudge(
                      pressed: pressed,
                      icon: AppIcons.arrowRight,
                      size: 14,
                      color: cs.primary,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: Gap.sm),
          if (!hasData)
            Text(
              'Nấu món đầu tiên từ đồ trong tủ để bắt đầu hành trình chống lãng phí.',
              style: context.text.bodySmall?.copyWith(
                color: sweep.textSecondary,
              ),
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: _MetricTile(
                    value: summary.wasteAvoidedLabel,
                    label: 'Tránh lãng phí',
                  ),
                ),
                Expanded(
                  child: _MetricTile(
                    value: '${summary.itemsUsedBeforeExpiry}',
                    label: 'Nguyên liệu cứu',
                  ),
                ),
                Expanded(
                  child: _MetricTile(
                    value: '${summary.dishesCooked}',
                    label: 'Món đã nấu',
                  ),
                ),
              ],
            ),
            if (hasNonZeroBars) ...[
              const SizedBox(height: Gap.md),
              Align(
                alignment: Alignment.centerRight,
                child: AnimatedSwitcher(
                  duration: AppMotion.resolve(
                    context,
                    const Duration(milliseconds: 140),
                  ),
                  child: Text(
                    readout,
                    key: ValueKey(readout),
                    style: AppTypography.tabular(
                      context.text.labelSmall?.copyWith(
                        letterSpacing: 0,
                        color: _touchedBarIndex != null
                            ? sweep.ctaWarm
                            : sweep.textTertiary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: Gap.xs),
              SizedBox(
                height: 88,
                child: _MiniRescueBarChart(
                  bars: bars,
                  touchedIndex: _touchedBarIndex,
                  onTouchIndex: (idx) {
                    if (idx != _touchedBarIndex) {
                      if (idx != null) AppHaptics.selection();
                      setState(() => _touchedBarIndex = idx);
                    }
                  },
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: AppTypography.tabular(
            context.text.titleMedium?.copyWith(
              color: context.colors.primary,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.text.labelSmall?.copyWith(
            letterSpacing: 0,
            color: context.sweep.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _MiniRescueBarChart extends StatelessWidget {
  const _MiniRescueBarChart({
    required this.bars,
    required this.touchedIndex,
    required this.onTouchIndex,
  });

  final List<WasteReductionBar> bars;
  final int? touchedIndex;
  final ValueChanged<int?> onTouchIndex;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final sweep = context.sweep;
    final maxY = bars.map((b) => b.value).fold<int>(1, (m, v) => v > m ? v : m);

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: (maxY + 1).toDouble(),
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        barTouchData: BarTouchData(
          enabled: true,
          touchExtraThreshold: const EdgeInsets.symmetric(vertical: 4),
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => Colors.transparent,
            tooltipPadding: EdgeInsets.zero,
            tooltipMargin: 0,
            getTooltipItem: (_, __, ___, ____) => null,
          ),
          touchCallback: (event, response) {
            if (!event.isInterestedForInteractions ||
                response?.spot == null) {
              onTouchIndex(null);
              return;
            }
            onTouchIndex(response!.spot!.touchedBarGroupIndex);
          },
        ),
        titlesData: FlTitlesData(
          leftTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 20,
              getTitlesWidget: (value, _) {
                final i = value.toInt();
                if (i < 0 || i >= bars.length) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    bars[i].label,
                    style: context.text.labelSmall?.copyWith(
                      letterSpacing: 0,
                      fontSize: 10.5,
                      color: touchedIndex == i
                          ? sweep.ctaWarm
                          : sweep.textTertiary,
                      fontWeight: touchedIndex == i
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < bars.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: bars[i].value.toDouble(),
                  width: touchedIndex == i ? 17 : 14,
                  color: touchedIndex == i
                      ? sweep.ctaWarm
                      : (touchedIndex != null
                            ? cs.primary.withValues(alpha: 0.35)
                            : (i == bars.length - 1
                                  ? cs.primary
                                  : cs.primaryContainer)),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(6),
                  ),
                ),
              ],
            ),
        ],
      ),
      swapAnimationDuration: AppMotion.resolve(
        context,
        const Duration(milliseconds: 340),
      ),
      swapAnimationCurve: AppMotion.easeOutEmil,
    );
  }
}
