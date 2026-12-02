import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/app/theme/app_typography.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';

/// Horizontal snap tick-mark ruler for Age & Weight with haptic tick per step
/// and full `Semantics(slider: true)` support.
class TactileRulerPicker extends StatefulWidget {
  const TactileRulerPicker({
    required this.label,
    required this.unit,
    required this.min,
    required this.max,
    required this.value,
    required this.onChanged,
    super.key,
  });

  final String label;
  final String unit;
  final int min;
  final int max;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  State<TactileRulerPicker> createState() => _TactileRulerPickerState();
}

class _TactileRulerPickerState extends State<TactileRulerPicker> {
  static const double _tickSpacing = 12.0;
  late ScrollController _controller;
  int _lastReported = 0;

  @override
  void initState() {
    super.initState();
    _lastReported = widget.value.clamp(widget.min, widget.max);
    _controller = ScrollController(
      initialScrollOffset: (_lastReported - widget.min) * _tickSpacing,
    );
  }

  @override
  void didUpdateWidget(covariant TactileRulerPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != _lastReported && !_controller.position.isScrollingNotifier.value) {
      _lastReported = widget.value.clamp(widget.min, widget.max);
      final target = (_lastReported - widget.min) * _tickSpacing;
      if (_controller.hasClients && (_controller.offset - target).abs() > 1.0) {
        _controller.jumpTo(target);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_controller.hasClients) return;
    final rawIndex = (_controller.offset / _tickSpacing).round();
    final next = (widget.min + rawIndex).clamp(widget.min, widget.max);
    if (next != _lastReported) {
      _lastReported = next;
      AppHaptics.selection();
      widget.onChanged(next);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final sweep = context.sweep;
    final count = widget.max - widget.min + 1;

    return Semantics(
      slider: true,
      label: widget.label,
      value: '${widget.value} ${widget.unit}',
      increasedValue:
          '${(widget.value + 1).clamp(widget.min, widget.max)} ${widget.unit}',
      decreasedValue:
          '${(widget.value - 1).clamp(widget.min, widget.max)} ${widget.unit}',
      onIncrease: () {
        final next = (widget.value + 1).clamp(widget.min, widget.max);
        if (next != widget.value) {
          AppHaptics.selection();
          widget.onChanged(next);
          _controller.animateTo(
            (next - widget.min) * _tickSpacing,
            duration: AppMotion.resolve(context, AppMotion.pressFeedback),
            curve: AppMotion.easeOutEmil,
          );
        }
      },
      onDecrease: () {
        final next = (widget.value - 1).clamp(widget.min, widget.max);
        if (next != widget.value) {
          AppHaptics.selection();
          widget.onChanged(next);
          _controller.animateTo(
            (next - widget.min) * _tickSpacing,
            duration: AppMotion.resolve(context, AppMotion.pressFeedback),
            curve: AppMotion.easeOutEmil,
          );
        }
      },
      child: Container(
        padding: const EdgeInsets.fromLTRB(Gap.md, Gap.md, Gap.md, Gap.sm),
        decoration: BoxDecoration(
          color: cs.surfaceContainerLowest,
          borderRadius: Radii.brLg,
          border: Border.all(color: sweep.hairline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.label,
              style: context.text.labelMedium?.copyWith(
                color: sweep.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: Gap.xs),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  '${widget.value}',
                  style: AppTypography.tabular(
                    context.text.displaySmall?.copyWith(
                      color: cs.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  widget.unit,
                  style: context.text.bodyMedium?.copyWith(
                    color: sweep.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: Gap.sm),
            SizedBox(
              height: 48,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final half = (constraints.maxWidth - _tickSpacing) / 2;
                  return Stack(
                    alignment: Alignment.center,
                    children: [
                      NotificationListener<ScrollNotification>(
                        onNotification: (notification) {
                          if (notification is ScrollUpdateNotification) {
                            _onScroll();
                          }
                          return false;
                        },
                        child: ListView.builder(
                          controller: _controller,
                          scrollDirection: Axis.horizontal,
                          physics: const _RulerSnapPhysics(itemExtent: _tickSpacing),
                          padding: EdgeInsets.symmetric(horizontal: half),
                          itemCount: count,
                          itemExtent: _tickSpacing,
                          itemBuilder: (context, index) {
                            final val = widget.min + index;
                            final isMajor = val % 5 == 0;
                            return Align(
                              alignment: Alignment.bottomCenter,
                              child: Container(
                                width: isMajor ? 2 : 1,
                                height: isMajor ? 26 : 14,
                                margin: const EdgeInsets.only(bottom: 4),
                                color: isMajor
                                    ? cs.onSurface.withValues(alpha: 0.45)
                                    : sweep.hairline,
                              ),
                            );
                          },
                        ),
                      ),
                      IgnorePointer(
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: Container(
                            width: 3,
                            height: 36,
                            decoration: BoxDecoration(
                              color: cs.primary,
                              borderRadius: BorderRadius.circular(Radii.pill),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RulerSnapPhysics extends ScrollPhysics {
  const _RulerSnapPhysics({required this.itemExtent, super.parent});

  final double itemExtent;

  @override
  _RulerSnapPhysics applyTo(ScrollPhysics? ancestor) =>
      _RulerSnapPhysics(itemExtent: itemExtent, parent: buildParent(ancestor));

  double _getTargetPixels(ScrollMetrics position, Tolerance tolerance, double velocity) {
    var page = position.pixels / itemExtent;
    if (velocity < -tolerance.velocity) {
      page -= 0.5;
    } else if (velocity > tolerance.velocity) {
      page += 0.5;
    }
    return (page.roundToDouble() * itemExtent).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
  }

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if ((velocity <= 0.0 && position.pixels <= position.minScrollExtent) ||
        (velocity >= 0.0 && position.pixels >= position.maxScrollExtent)) {
      return super.createBallisticSimulation(position, velocity);
    }
    final tolerance = toleranceFor(position);
    final target = _getTargetPixels(position, tolerance, velocity);
    if (target != position.pixels) {
      return ScrollSpringSimulation(
        spring,
        position.pixels,
        target,
        velocity,
        tolerance: tolerance,
      );
    }
    return null;
  }

  @override
  bool get allowImplicitScrolling => false;
}
