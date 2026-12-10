import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/app/theme/app_typography.dart';
import 'package:sweepfood/app/theme/home_theme.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/features/home/presentation/widgets/home_pressable.dart';
import 'package:sweepfood/features/reports/domain/entities/waste_reduction_summary.dart';

/// Current-period estimated food mass saved, based on report evidence.
class FoodRescueImpactCard extends StatelessWidget {
  const FoodRescueImpactCard({required this.summary, super.key});

  final WasteReductionSummary? summary;

  @override
  Widget build(BuildContext context) {
    final month = DateTime.now().month;
    final summary = this.summary;

    return HomePressable(
      onTap: () => context.push(Routes.reports),
      builder: (context, _) => Container(
        decoration: context.homePanel,
        padding: Insets.card,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Nhật ký giải cứu', style: context.homeTitle),
                ),
                Text(
                  'Chi tiết ›',
                  style: context.text.labelMedium?.copyWith(
                    color: context.homeBrand,
                  ),
                ),
              ],
            ),
            Gap.gapXs,
            Text(
              'Tháng $month',
              style: context.text.bodySmall?.copyWith(color: context.homeMeta),
            ),
            Gap.gapSm,
            if (summary == null)
              const Text('Không thể tải báo cáo lúc này.')
            else if (summary.wasteAvoidedKg <= 0)
              const Text(
                'Dùng nguyên liệu sắp hạn để bắt đầu ghi nhận thành tích tháng này.',
              )
            else
              Row(
                children: [
                  Expanded(
                    child: _MetricTile(
                      label: 'Đã cứu',
                      highlight: true,
                      value: summary.wasteAvoidedKg < 1
                          ? '${(summary.wasteAvoidedKg * 1000).round()} g'
                          : '${NumberFormat('0.#', 'vi').format(summary.wasteAvoidedKg)} kg',
                    ),
                  ),
                  _divider(context),
                  Expanded(
                    child: _MetricTile(
                      label: 'Kịp hạn',
                      value: summary.onTimePercent == null
                          ? '—'
                          : '${summary.onTimePercent}%',
                    ),
                  ),
                  _divider(context),
                  Expanded(
                    child: _MetricTile(
                      label: 'Món đã cứu',
                      value: summary.savedIngredientCount == null
                          ? '—'
                          : '${summary.savedIngredientCount} món',
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _divider(BuildContext context) => Container(
    width: 1,
    height: 36,
    color: context.homeLine,
    margin: const EdgeInsets.symmetric(horizontal: Gap.xs),
  );
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.value,
    required this.label,
    this.highlight = false,
  });
  final bool highlight;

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
              color: highlight ? context.homeBrand : context.homeInk,
              fontSize: 20,
              fontWeight: FontWeight.w700,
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
