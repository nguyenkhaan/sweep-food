import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/food_3d_icon.dart';

/// Repeat pattern option card showing 7 mini Fluent 3D food icons representing
/// how dishes repeat across a 7-day week.
class RepeatPatternCard extends StatefulWidget {
  const RepeatPatternCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.dayIconKeys,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final List<String> dayIconKeys;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<RepeatPatternCard> createState() => _RepeatPatternCardState();
}

class _RepeatPatternCardState extends State<RepeatPatternCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final sweep = context.sweep;
    final pressDuration = AppMotion.resolve(context, AppMotion.pressFeedback);
    final stateDuration = AppMotion.resolve(context, AppMotion.stateSnap);

    return AnimatedScale(
      scale: _pressed ? 0.97 : 1.0,
      duration: pressDuration,
      curve: AppMotion.easeOutEmil,
      child: Material(
        color: widget.selected ? cs.primaryContainer : cs.surfaceContainerLowest,
        borderRadius: Radii.brLg,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            AppHaptics.selection();
            widget.onTap();
          },
          onHighlightChanged: (v) {
            if (_pressed != v) setState(() => _pressed = v);
          },
          child: AnimatedContainer(
            duration: stateDuration,
            curve: AppMotion.easeOutEmil,
            padding: const EdgeInsets.all(Gap.md),
            decoration: BoxDecoration(
              borderRadius: Radii.brLg,
              border: Border.all(
                color: widget.selected ? cs.primary : sweep.hairline,
                width: widget.selected ? 1.5 : 1.0,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: widget.selected ? cs.primary : sweep.subtleFill,
                        borderRadius: Radii.brMd,
                      ),
                      child: Icon(
                        widget.icon,
                        size: 19,
                        color: widget.selected ? cs.onPrimary : cs.onSurface,
                      ),
                    ),
                    const SizedBox(width: Gap.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.title,
                            style: context.text.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.subtitle,
                            style: context.text.bodySmall?.copyWith(
                              color: sweep.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: Gap.xs),
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: widget.selected
                            ? cs.primary
                            : Colors.transparent,
                        border: Border.all(
                          color: widget.selected ? cs.primary : cs.outline,
                          width: 1.5,
                        ),
                      ),
                      child: widget.selected
                          ? Icon(AppIcons.check, size: 14, color: cs.onPrimary)
                          : null,
                    ),
                  ],
                ),
                const SizedBox(height: Gap.sm),
                Row(
                  children: [
                    for (var i = 0; i < widget.dayIconKeys.length; i++) ...[
                      if (i > 0) const SizedBox(width: 6),
                      Expanded(
                        child: Container(
                          height: 38,
                          decoration: BoxDecoration(
                            color: widget.selected
                                ? cs.surfaceContainerLowest
                                : sweep.subtleFill,
                            borderRadius: Radii.brSm,
                          ),
                          alignment: Alignment.center,
                          child: Food3dIcon(widget.dayIconKeys[i], size: 22),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
