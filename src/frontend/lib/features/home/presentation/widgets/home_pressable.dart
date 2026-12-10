import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_motion.dart';

/// Press-responsive wrapper with instant `scale(0.965)` on touch-down
/// (`110ms easeOutEmil`) and optional trailing icon `+3px` horizontal nudge.
class HomePressable extends StatefulWidget {
  const HomePressable({
    required this.onTap,
    required this.builder,
    this.haptic = true,
    this.pressedScale = 0.965,
    super.key,
  });

  final VoidCallback? onTap;
  final Widget Function(BuildContext context, bool pressed) builder;
  final bool haptic;
  final double pressedScale;

  @override
  State<HomePressable> createState() => _HomePressableState();
}

class _HomePressableState extends State<HomePressable> {
  bool _pressed = false;

  void _setPressed(bool next) {
    if (_pressed == next || widget.onTap == null) return;
    setState(() => _pressed = next);
  }

  @override
  Widget build(BuildContext context) {
    final duration = AppMotion.resolve(
      context,
      _pressed
          ? const Duration(milliseconds: 110)
          : const Duration(milliseconds: 160),
    );
    return AnimatedScale(
      scale: _pressed ? widget.pressedScale : 1.0,
      duration: duration,
      curve: AppMotion.easeOutEmil,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: widget.onTap == null ? null : (_) => _setPressed(true),
        onTapUp: widget.onTap == null ? null : (_) => _setPressed(false),
        onTapCancel: widget.onTap == null ? null : () => _setPressed(false),
        onTap: widget.onTap == null
            ? null
            : () {
                if (widget.haptic) AppHaptics.selection();
                widget.onTap!();
              },
        child: widget.builder(context, _pressed),
      ),
    );
  }
}

/// Animated trailing icon that nudges `+3px` right while its parent is pressed.
class TrailingIconNudge extends StatelessWidget {
  const TrailingIconNudge({
    required this.pressed,
    required this.icon,
    required this.color,
    this.size = 16,
    super.key,
  });

  final bool pressed;
  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final duration = AppMotion.resolve(
      context,
      const Duration(milliseconds: 110),
    );
    return AnimatedSlide(
      offset: pressed ? const Offset(0.18, 0) : Offset.zero,
      duration: duration,
      curve: AppMotion.easeOutEmil,
      child: Icon(icon, size: size, color: color),
    );
  }
}
