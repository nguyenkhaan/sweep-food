import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_typography.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/utils/formatters/quantity_format.dart';
import 'package:sweepfood/features/reports/domain/entities/waste_reduction_summary.dart';

/// R-01 weekly saved mass. Values are stored in grams.
class ReportBarChart extends StatelessWidget {
  const ReportBarChart({required this.bars, super.key});

  final List<WasteReductionBar> bars;

  @override
  Widget build(BuildContext context) {
    if (bars.isEmpty) {
      return const SizedBox(height: 8);
    }
    final rawMax = bars
        .map((b) => b.value)
        .fold<int>(0, (m, v) => v > m ? v : m);
    final maxY = rawMax <= 0 ? 1000.0 : (rawMax * 1.15).ceilToDouble();
    final gridInterval = (maxY / 2).clamp(1.0, double.infinity);

    final textHeight = MediaQuery.textScalerOf(context).scale(12);
    final sweep = context.sweep;
    final cs = context.colors;

    return Semantics(
      label: bars
          .map((b) => '${b.label} · ${formatSavedMass(b.value / 1000)}')
          .join(', '),
      excludeSemantics: true,
      child: SizedBox(
        height: 172 + textHeight,
        child: BarChart(
          BarChartData(
            alignment: BarChartAlignment.spaceAround,
            maxY: maxY,
            barTouchData: BarTouchData(
              enabled: true,
              touchTooltipData: BarTouchTooltipData(
                getTooltipColor: (_) => cs.surfaceContainerHighest,
                getTooltipItem: (group, groupIndex, rod, rodIndex) {
                  final b = bars[groupIndex];
                  return BarTooltipItem(
                    '${b.label}: ${formatSavedMass(b.value / 1000)}',
                    context.text.labelMedium!.copyWith(
                      color: cs.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  );
                },
              ),
            ),
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              horizontalInterval: gridInterval,
              getDrawingHorizontalLine: (_) =>
                  FlLine(color: sweep.hairline, strokeWidth: 1),
            ),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 44,
                  interval: gridInterval,
                  getTitlesWidget: (value, meta) {
                    if (value < 0 || value > maxY + 1) {
                      return const SizedBox.shrink();
                    }
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Text(
                        _shortMass(value),
                        textAlign: TextAlign.end,
                        style: AppTypography.tabular(
                          context.text.labelSmall?.copyWith(
                            letterSpacing: 0,
                            color: sweep.textTertiary,
                          ),
                        ),
                      ),
                    );
                  },
                ),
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
                  reservedSize: textHeight * 1.6 + 10,
                  getTitlesWidget: (value, meta) {
                    final i = value.toInt();
                    if (i < 0 || i >= bars.length) {
                      return const SizedBox.shrink();
                    }
                    final interval = (bars.length / (textHeight > 16 ? 3 : 5))
                        .ceil();
                    if (i % interval != 0) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        bars[i].label,
                        style: context.text.labelSmall?.copyWith(
                          letterSpacing: 0,
                          color: sweep.textTertiary,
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
                      width: bars.length > 12 ? 4 : 20,
                      color: cs.primary,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(6),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  static String _shortMass(double grams) {
    if (grams <= 0) return '0';
    if (grams >= 1000) {
      final kg = grams / 1000;
      return kg == kg.roundToDouble()
          ? '${kg.round()} kg'
          : '${kg.toStringAsFixed(1)} kg';
    }
    return '${grams.round()} g';
  }
}
