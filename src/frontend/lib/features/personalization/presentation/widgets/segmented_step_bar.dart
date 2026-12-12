import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';

/// Segmented step progress bar (`4dp` height, `4dp` gap) with smooth
/// `easeOutEmil` fill and instant collapse under Reduced Motion.
class SegmentedStepBar extends StatelessWidget {
  const SegmentedStepBar({
    required this.totalSteps,
    required this.currentStep,
    super.key,
  });

  final int totalSteps;
  final int currentStep;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final duration = AppMotion.resolve(
      context,
      const Duration(milliseconds: 220),
    );
    final curve = AppMotion.resolveCurve(context, AppMotion.easeOutEmil);

    return Semantics(
      label: context.l10n.persStepProgressSemantics(
        currentStep + 1,
        totalSteps,
      ),
      child: Row(
        children: [
          for (var i = 0; i < totalSteps; i++) ...[
            if (i > 0) const SizedBox(width: Gap.xxs),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(Radii.pill),
                child: SizedBox(
                  height: 4,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ColoredBox(color: cs.surfaceContainerHighest),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: AnimatedFractionallySizedBox(
                          duration: duration,
                          curve: curve,
                          widthFactor: i <= currentStep ? 1.0 : 0.0,
                          heightFactor: 1.0,
                          child: ColoredBox(color: cs.primary),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
