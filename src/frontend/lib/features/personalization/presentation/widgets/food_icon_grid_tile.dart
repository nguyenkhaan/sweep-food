import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/food_3d_icon.dart';

/// 2-column Fluent 3D food icon card (used for Allergies, Cooking Styles, Diets).
class FoodIconGridTile extends StatefulWidget {
  const FoodIconGridTile({
    required this.title,
    required this.foodIconKey,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.isSafetyWarning = false,
    super.key,
  });

  final String title;
  final String? subtitle;
  final String foodIconKey;
  final bool selected;
  final bool isSafetyWarning;
  final VoidCallback onTap;

  @override
  State<FoodIconGridTile> createState() => _FoodIconGridTileState();
}

class _FoodIconGridTileState extends State<FoodIconGridTile> {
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
              constraints: const BoxConstraints(minHeight: 110),
              padding: const EdgeInsets.all(Gap.sm),
              decoration: BoxDecoration(
                borderRadius: Radii.brLg,
                border: Border.all(
                  color: widget.selected ? activeColor : sweep.hairline,
                  width: widget.selected ? 1.5 : 1.0,
                ),
              ),
              child: Stack(
                children: [
                  Positioned(
                    top: 0,
                    right: 0,
                    child: AnimatedOpacity(
                      opacity: widget.selected ? 1.0 : 0.0,
                      duration: stateDuration,
                      child: AnimatedScale(
                        scale: widget.selected ? 1.0 : 0.9,
                        duration: stateDuration,
                        curve: AppMotion.easeOutEmil,
                        child: Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: activeColor,
                          ),
                          child: Icon(
                            widget.isSafetyWarning
                                ? AppIcons.shieldAlert
                                : AppIcons.check,
                            size: 12,
                            color: onActive,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: widget.selected
                                ? cs.surfaceContainerLowest
                                : sweep.subtleFill,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Food3dIcon(widget.foodIconKey, size: 32),
                        ),
                        const SizedBox(height: Gap.xs),
                        Text(
                          widget.title,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.titleSmall?.copyWith(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: cs.onSurface,
                          ),
                        ),
                        if (widget.subtitle != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            widget.subtitle!,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.bodySmall?.copyWith(
                              fontSize: 11.5,
                              color: sweep.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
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
