import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';

/// Meal card with banner image (desaturates smoothly when off) and
/// collapsible segmented toggle for meal-specific behavior.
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

  static const _greyscaleMatrix = <double>[
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0, 0, 0, 1, 0,
  ];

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
        border: Border.all(
          color: enabled ? cs.primary : sweep.hairline,
          width: enabled ? 1.5 : 1.0,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () {
              AppHaptics.selection();
              onToggle();
            },
            child: SizedBox(
              height: 92,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColorFiltered(
                    colorFilter: enabled
                        ? const ColorFilter.mode(
                            Colors.transparent,
                            BlendMode.dst,
                          )
                        : const ColorFilter.matrix(_greyscaleMatrix),
                    child: Image.asset(
                      imageAsset,
                      fit: BoxFit.cover,
                    ),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomLeft,
                        end: Alignment.topRight,
                        colors: [
                          Colors.black.withValues(alpha: enabled ? 0.55 : 0.65),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: Gap.md,
                    bottom: Gap.sm,
                    child: Text(
                      title,
                      style: context.text.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Positioned(
                    right: Gap.sm,
                    top: Gap.sm,
                    child: AnimatedContainer(
                      duration: duration,
                      curve: AppMotion.easeOutEmil,
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: enabled
                            ? cs.primary
                            : Colors.black.withValues(alpha: 0.35),
                        border: Border.all(
                          color: Colors.white,
                          width: 1.5,
                        ),
                      ),
                      child: enabled
                          ? const Icon(
                              AppIcons.check,
                              size: 16,
                              color: Colors.white,
                            )
                          : null,
                    ),
                  ),
                ],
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
                            borderRadius: BorderRadius.circular(Radii.pill),
                          ),
                          child: Row(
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
      borderRadius: BorderRadius.circular(Radii.pill),
      onTap: () {
        AppHaptics.selection();
        onTap();
      },
      child: AnimatedContainer(
        duration: AppMotion.resolve(context, AppMotion.pressFeedback),
        curve: AppMotion.easeOutEmil,
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
        decoration: BoxDecoration(
          color: selected ? cs.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(Radii.pill),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.text.labelMedium?.copyWith(
            color: selected ? cs.onPrimary : cs.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
