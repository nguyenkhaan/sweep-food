import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/features/reports/domain/entities/waste_reduction_summary.dart';

/// R-01 segmented period toggle — Tuần này | Tháng này (single-tap M3 pill bar).
class PeriodSelector extends StatelessWidget {
  const PeriodSelector({
    required this.value,
    required this.onChanged,
    this.foregroundColor,
    super.key,
  });

  final ReportPeriod value;
  final ValueChanged<ReportPeriod> onChanged;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cs = context.colors;
    final sweep = context.sweep;
    final duration = AppMotion.resolve(context, context.motion.fast);

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(Radii.pill),
        border: Border.all(color: sweep.hairline),
      ),
      child: Row(
        children: [
          for (final p in ReportPeriod.values)
            Expanded(
              child: Semantics(
                button: true,
                selected: p == value,
                label: p.label(l10n),
                child: InkWell(
                  borderRadius: BorderRadius.circular(Radii.pill),
                  onTap: () {
                    if (p != value) onChanged(p);
                  },
                  child: AnimatedContainer(
                    duration: duration,
                    curve: AppMotion.resolveCurve(
                      context,
                      context.motion.enterCurve,
                    ),
                    constraints: const BoxConstraints(minHeight: 40),
                    padding: const EdgeInsets.symmetric(
                      horizontal: Gap.sm,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: p == value ? cs.primary : Colors.transparent,
                      borderRadius: BorderRadius.circular(Radii.pill),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      p.label(l10n),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.labelLarge?.copyWith(
                        color: p == value
                            ? cs.onPrimary
                            : (foregroundColor ?? sweep.textSecondary),
                        fontWeight: p == value
                            ? FontWeight.w700
                            : FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
