import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/app/theme/app_typography.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/features/home/presentation/widgets/home_pressable.dart';
import 'package:sweepfood/features/reports/domain/entities/waste_reduction_summary.dart';

/// Current-period estimated food mass saved, based on report evidence.
class FoodRescueImpactCard extends StatelessWidget {
  const FoodRescueImpactCard({required this.summary, super.key});

  final WasteReductionSummary? summary;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final sweep = context.sweep;
    final summary = this.summary;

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
          if (summary == null)
            Text(
              'Không thể tải báo cáo lúc này.',
              style: context.text.bodySmall?.copyWith(
                color: sweep.textSecondary,
              ),
            )
          else
            _MetricTile(
              value: summary.wasteAvoidedLabel,
              label: 'Tránh lãng phí · ${summary.periodLabel}',
            ),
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

