import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/app/theme/app_typography.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';

/// Vertical drum wheel picker for height (`130–210 cm`) with center highlight
/// and haptic tick per step.
class HeightDrumPicker extends StatefulWidget {
  const HeightDrumPicker({
    required this.label,
    required this.unit,
    required this.minCm,
    required this.maxCm,
    required this.valueCm,
    required this.onChanged,
    super.key,
  });

  final String label;
  final String unit;
  final int minCm;
  final int maxCm;
  final int valueCm;
  final ValueChanged<int> onChanged;

  @override
  State<HeightDrumPicker> createState() => _HeightDrumPickerState();
}

class _HeightDrumPickerState extends State<HeightDrumPicker> {
  late FixedExtentScrollController _controller;

  @override
  void initState() {
    super.initState();
    _controller = FixedExtentScrollController(
      initialItem: (widget.valueCm - widget.minCm).clamp(
        0,
        widget.maxCm - widget.minCm,
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final sweep = context.sweep;
    final count = widget.maxCm - widget.minCm + 1;

    return Semantics(
      slider: true,
      label: widget.label,
      value: '${widget.valueCm} ${widget.unit}',
      child: Container(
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
                Text(
                  widget.label,
                  style: context.text.labelMedium?.copyWith(
                    color: sweep.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: Gap.sm,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: cs.primaryContainer,
                    borderRadius: BorderRadius.circular(Radii.pill),
                  ),
                  child: Text(
                    widget.unit,
                    style: context.text.labelSmall?.copyWith(
                      color: cs.primary,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: Gap.xs),
            SizedBox(
              height: 164,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  IgnorePointer(
                    child: Container(
                      height: 44,
                      decoration: BoxDecoration(
                        color: sweep.subtleFill,
                        borderRadius: Radii.brMd,
                      ),
                    ),
                  ),
                  ListWheelScrollView.useDelegate(
                    controller: _controller,
                    itemExtent: 44,
                    perspective: 0.002,
                    diameterRatio: 2.2,
                    physics: const FixedExtentScrollPhysics(),
                    onSelectedItemChanged: (idx) {
                      AppHaptics.selection();
                      widget.onChanged(widget.minCm + idx);
                    },
                    childDelegate: ListWheelChildBuilderDelegate(
                      childCount: count,
                      builder: (context, index) {
                        final cm = widget.minCm + index;
                        final selected = cm == widget.valueCm;
                        return Center(
                          child: Text(
                            '$cm ${widget.unit}',
                            style: AppTypography.tabular(
                              context.text.titleMedium?.copyWith(
                                color: selected
                                    ? cs.primary
                                    : cs.onSurface.withValues(alpha: 0.42),
                                fontWeight: selected
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
