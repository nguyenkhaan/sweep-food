import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';

/// Image-backed meal selection with an optional secondary choice.
class MealPhotoToggleCard extends StatelessWidget {
  const MealPhotoToggleCard({
    required this.title,
    required this.imageAsset,
    required this.enabled,
    required this.onToggle,
    this.toggleLeftLabel,
    this.toggleRightLabel,
    this.isRightSelected = false,
    this.onSegmentChanged,
    this.showSegmentWhenEnabled = true,
    this.helperText,
    super.key,
  });

  final String title;
  final String imageAsset;
  final bool enabled;
  final VoidCallback onToggle;
  final String? toggleLeftLabel;
  final String? toggleRightLabel;
  final bool isRightSelected;
  final ValueChanged<bool>? onSegmentChanged;
  final bool showSegmentWhenEnabled;
  final String? helperText;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final sweep = context.sweep;
    final duration = AppMotion.resolve(context, AppMotion.stateSnap);
    final showSegment =
        toggleLeftLabel != null &&
        toggleRightLabel != null &&
        onSegmentChanged != null &&
        (showSegmentWhenEnabled ? enabled : !enabled);

    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerLowest,
        borderRadius: Radii.brLg,
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: Radii.brLg,
        border: Border.all(
          color: enabled ? cs.primary : sweep.hairline,
          width: enabled ? 1.5 : 1.0,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            checked: enabled,
            child: Material(
              color: cs.surfaceContainerLowest,
              child: InkWell(
                onTap: () {
                  AppHaptics.selection();
                  onToggle();
                },
                child: SizedBox(
                  height: 92,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.asset(
                        imageAsset,
                        fit: BoxFit.cover,
                        excludeFromSemantics: true,
                      ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.bottomLeft,
                            end: Alignment.topRight,
                            colors: [
                              cs.scrim.withValues(alpha: .65),
                              cs.scrim.withValues(alpha: .05),
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        left: Gap.md + 26 + Gap.sm,
                        top: 0,
                        bottom: 0,
                        right: 110,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            title,
                            style: context.text.titleMedium?.copyWith(
                              color: sweep.onImage,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: Gap.md,
                        top: 33,
                        child: AnimatedContainer(
                          duration: duration,
                          curve: AppMotion.easeOutEmil,
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: enabled
                                ? cs.primary
                                : cs.scrim.withValues(alpha: .2),
                            border: Border.all(color: sweep.onImage, width: 1.5),
                          ),
                          child: enabled
                              ? Icon(
                                  AppIcons.check,
                                  size: 16,
                                  color: cs.onPrimary,
                                )
                              : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: duration,
            curve: AppMotion.easeOutEmil,
            child: showSegment
                ? Padding(
                    padding: const EdgeInsets.all(Gap.sm),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: sweep.subtleFill,
                            borderRadius: Radii.brMd,
                          ),
                          child: IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  child: _SegmentButton(
                                    label: toggleLeftLabel!,
                                    selected: !isRightSelected,
                                    onTap: () => onSegmentChanged!(false),
                                  ),
                                ),
                                Expanded(
                                  child: _SegmentButton(
                                    label: toggleRightLabel!,
                                    selected: isRightSelected,
                                    onTap: () => onSegmentChanged!(true),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (helperText != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            helperText!,
                            style: context.text.bodySmall?.copyWith(
                              color: sweep.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    return InkWell(
      borderRadius: Radii.brMd,
      onTap: () {
        AppHaptics.selection();
        onTap();
      },
      child: AnimatedContainer(
        duration: AppMotion.resolve(context, AppMotion.pressFeedback),
        curve: AppMotion.easeOutEmil,
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.all(Gap.xs),
        decoration: BoxDecoration(
          color: selected ? cs.primary : cs.surfaceContainerLowest,
          borderRadius: Radii.brMd,
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: context.text.labelMedium?.copyWith(
            color: selected ? cs.onPrimary : cs.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
