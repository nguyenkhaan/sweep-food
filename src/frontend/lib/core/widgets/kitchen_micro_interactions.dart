import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';

/// Animated favorite heart with spring pop + 6-ray micro-burst particles when
/// transitioning to [isFavorite] == true. Respects Reduce Motion automatically.
class FavoriteHeartBurst extends StatefulWidget {
  const FavoriteHeartBurst({
    required this.isFavorite,
    this.size = 20,
    this.activeColor,
    this.inactiveColor,
    super.key,
  });

  final bool isFavorite;
  final double size;
  final Color? activeColor;
  final Color? inactiveColor;

  @override
  State<FavoriteHeartBurst> createState() => _FavoriteHeartBurstState();
}

class _FavoriteHeartBurstState extends State<FavoriteHeartBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    );
    _scale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 1.34)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 45,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.34, end: 0.92)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 28,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 0.92, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 27,
      ),
    ]).animate(_controller);
  }

  @override
  void didUpdateWidget(covariant FavoriteHeartBurst oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isFavorite &&
        widget.isFavorite &&
        !MediaQuery.disableAnimationsOf(context)) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sweep = context.sweep;
    final activeColor = widget.activeColor ?? sweep.ctaWarm;
    final inactiveColor = widget.inactiveColor ?? sweep.onHeroSurface;

    return SizedBox(
      width: widget.size + 14,
      height: widget.size + 14,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final showBurst = widget.isFavorite && _controller.isAnimating;
          return CustomPaint(
            painter: showBurst
                ? _HeartBurstPainter(
                    progress: _controller.value,
                    color: activeColor,
                  )
                : null,
            child: Center(
              child: Transform.scale(
                scale: _controller.isAnimating ? _scale.value : 1.0,
                child: child,
              ),
            ),
          );
        },
        child: Icon(
          widget.isFavorite ? Icons.favorite_rounded : AppIcons.heart,
          size: widget.size,
          color: widget.isFavorite ? activeColor : inactiveColor,
        ),
      ),
    );
  }
}

class _HeartBurstPainter extends CustomPainter {
  const _HeartBurstPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || progress >= 1) return;
    final center = Offset(size.width / 2, size.height / 2);
    final maxR = size.shortestSide * 0.52;
    final alpha = (1.0 - Curves.easeIn.transform(progress)).clamp(0.0, 1.0);
    final paint = Paint()
      ..color = color.withValues(alpha: alpha * 0.85)
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    const rayCount = 6;
    final inner = maxR * (0.42 + 0.36 * Curves.easeOut.transform(progress));
    final outer = maxR * (0.58 + 0.42 * Curves.easeOutCubic.transform(progress));
    for (var i = 0; i < rayCount; i++) {
      final angle = (math.pi * 2 / rayCount) * i - math.pi / 2;
      final p1 = Offset(
        center.dx + math.cos(angle) * inner,
        center.dy + math.sin(angle) * inner,
      );
      final p2 = Offset(
        center.dx + math.cos(angle) * outer,
        center.dy + math.sin(angle) * outer,
      );
      canvas.drawLine(p1, p2, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _HeartBurstPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

/// Path-drawn checkmark for crisp, tactile confirmation states (transfer to
/// pantry, finished cooking). Instant under Reduce Motion.
class AnimatedCheckmark extends StatefulWidget {
  const AnimatedCheckmark({
    this.size = 28,
    this.color,
    this.strokeWidth = 2.8,
    super.key,
  });

  final double size;
  final Color? color;
  final double strokeWidth;

  @override
  State<AnimatedCheckmark> createState() => _AnimatedCheckmarkState();
}

class _AnimatedCheckmarkState extends State<AnimatedCheckmark>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1.0;
    } else if (!_controller.isAnimating && _controller.value == 0) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? context.sweep.successFg;
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (_, _) => CustomPaint(
          painter: _CheckmarkPainter(
            progress: Curves.easeOutCubic.transform(_controller.value),
            color: color,
            strokeWidth: widget.strokeWidth,
          ),
        ),
      ),
    );
  }
}

class _CheckmarkPainter extends CustomPainter {
  const _CheckmarkPainter({
    required this.progress,
    required this.color,
    required this.strokeWidth,
  });

  final double progress;
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * 0.2, size.height * 0.52)
      ..lineTo(size.width * 0.42, size.height * 0.74)
      ..lineTo(size.width * 0.82, size.height * 0.28);

    final metrics = path.computeMetrics().toList();
    if (metrics.isEmpty) return;
    final metric = metrics.first;
    final extract = metric.extractPath(0, metric.length * progress);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(extract, paint);
  }

  @override
  bool shouldRepaint(covariant _CheckmarkPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

/// Bespoke two-tone botanical kitchen category badge — replaces flat monochrome
/// squares in Pantry & Shopping with warm layered depth while keeping crisp M3 contrast.
class DuotoneCategoryBadge extends StatelessWidget {
  const DuotoneCategoryBadge({
    required this.icon,
    required this.bg,
    required this.fg,
    this.size = 44,
    this.iconSize = 20,
    super.key,
  });

  final IconData icon;
  final Color bg;
  final Color fg;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: Radii.brMd,
        border: Border.all(
          color: fg.withValues(alpha: isDark ? 0.22 : 0.14),
          width: 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            right: -size * 0.18,
            bottom: -size * 0.18,
            child: Container(
              width: size * 0.58,
              height: size * 0.58,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: fg.withValues(alpha: isDark ? 0.16 : 0.11),
              ),
            ),
          ),
          Icon(icon, size: iconSize, color: fg),
        ],
      ),
    );
  }
}

/// Subtle spring bounce for active icons (e.g., bottom nav tab switch).
class SpringPopIcon extends StatefulWidget {
  const SpringPopIcon({
    required this.icon,
    this.size = 24,
    this.color,
    super.key,
  });

  final IconData icon;
  final double size;
  final Color? color;

  @override
  State<SpringPopIcon> createState() => _SpringPopIconState();
}

class _SpringPopIconState extends State<SpringPopIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );
    _scale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 0.88, end: 1.14)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 55,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.14, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 45,
      ),
    ]).animate(_controller);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!MediaQuery.disableAnimationsOf(context) && _controller.value == 0) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final child = Icon(widget.icon, size: widget.size, color: widget.color);
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return AnimatedBuilder(
      animation: _scale,
      builder: (_, c) => Transform.scale(scale: _scale.value, child: c),
      child: child,
    );
  }
}
