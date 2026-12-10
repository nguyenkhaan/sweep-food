import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';

/// Tactile single/multi-select option card with `scale(0.97)` press feedback,
/// `1px -> 1.5px` border, and zero ghost-card drop shadow.
class SelectionOptionCard extends StatefulWidget {
  const SelectionOptionCard({
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.icon,
    this.isSafetyWarning = false,
    super.key,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final bool selected;
  final bool isSafetyWarning;
  final VoidCallback onTap;

  @override
  State<SelectionOptionCard> createState() => _SelectionOptionCardState();
}

class _SelectionOptionCardState extends State<SelectionOptionCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final sweep = context.sweep;
    final pressDuration = AppMotion.resolve(context, AppMotion.pressFeedback);
    final stateDuration = AppMotion.resolve(context, AppMotion.stateSnap);

    final activeColor = widget.isSafetyWarning ? cs.tertiary : cs.primary;
    final activeBg =
        widget.isSafetyWarning ? cs.tertiaryContainer : cs.primaryContainer;
    final onActive = widget.isSafetyWarning ? cs.onTertiary : cs.onPrimary;

    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.subtitle != null
          ? '${widget.title}. ${widget.subtitle}'
          : widget.title,
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1.0,
        duration: pressDuration,
        curve: AppMotion.easeOutEmil,
        child: Material(
          color: widget.selected ? activeBg : cs.surfaceContainerLowest,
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
              constraints: const BoxConstraints(minHeight: 64),
              padding: const EdgeInsets.symmetric(
                horizontal: Gap.md,
                vertical: 14,
              ),
              decoration: BoxDecoration(
                borderRadius: Radii.brLg,
                border: Border.all(
                  color: widget.selected ? activeColor : sweep.hairline,
                  width: widget.selected ? 1.5 : 1.0,
                ),
              ),
              child: Row(
                children: [
                  if (widget.icon != null) ...[
                    AnimatedContainer(
                      duration: stateDuration,
                      curve: AppMotion.easeOutEmil,
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: widget.selected ? activeColor : sweep.subtleFill,
                        borderRadius: Radii.brMd,
                      ),
                      child: Icon(
                        widget.icon,
                        size: 20,
                        color: widget.selected ? onActive : cs.onSurface,
                      ),
                    ),
                    const SizedBox(width: Gap.sm),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          widget.title,
                          style: context.text.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: cs.onSurface,
                          ),
                        ),
                        if (widget.subtitle != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            widget.subtitle!,
                            style: context.text.bodySmall?.copyWith(
                              color: sweep.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: Gap.sm),
                  AnimatedContainer(
                    duration: stateDuration,
                    curve: AppMotion.easeOutEmil,
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: widget.selected ? activeColor : Colors.transparent,
                      border: Border.all(
                        color: widget.selected ? activeColor : cs.outline,
                        width: 1.5,
                      ),
                    ),
                    child: widget.selected
                        ? Icon(AppIcons.check, size: 14, color: onActive)
                        : null,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
