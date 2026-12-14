import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';

/// Provides a single synchronized shimmer clock to every descendant [SkeletonBox].
///
/// Honors `MediaQuery.disableAnimationsOf(context)` by pausing/omitting the
/// shimmer controller so skeletons render as calm static fills.
class ShimmerScope extends StatefulWidget {
  const ShimmerScope({required this.child, super.key});

  final Widget child;

  static Animation<double>? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ShimmerClock>()?.notifier;

  @override
  State<ShimmerScope> createState() => _ShimmerScopeState();
}

class _ShimmerScopeState extends State<ShimmerScope>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disable = MediaQuery.disableAnimationsOf(context);
    if (disable) {
      _controller?.dispose();
      _controller = null;
    } else {
      _controller ??= AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1350),
      )..repeat();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _ShimmerClock(notifier: _controller, child: widget.child);
}

class _ShimmerClock extends InheritedNotifier<Animation<double>> {
  const _ShimmerClock({required super.notifier, required super.child});
}

/// A single shimmering placeholder block.
///
/// Syncs with the nearest [ShimmerScope] so all placeholders on a screen glide
/// together smoothly from left to right with zero jump-cut or phase drift.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    this.width,
    this.height = 14,
    this.radius = Radii.sm,
    super.key,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final base = context.sweep.subtleFill;
    final clock = ShimmerScope.maybeOf(context);
    final borderRadius = BorderRadius.circular(radius);

    if (clock == null || MediaQuery.disableAnimationsOf(context)) {
      return ExcludeSemantics(
        child: DecoratedBox(
          decoration: BoxDecoration(color: base, borderRadius: borderRadius),
          child: SizedBox(width: width, height: height),
        ),
      );
    }

    final hi = Color.alphaBlend(
      context.colors.surfaceContainerLowest.withValues(alpha: 0.72),
      base,
    );

    // Smooth left-to-right sweep: starts fully offscreen-left (-3.1..-1.3) and
    // exits fully offscreen-right (+1.3..+3.1) so loop wrap is seamless.
    final shift = -2.2 + 4.4 * clock.value;
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: borderRadius,
          gradient: LinearGradient(
            begin: Alignment(shift - 0.9, -0.15),
            end: Alignment(shift + 0.9, 0.15),
            colors: [base, hi, base],
            stops: const [0.0, 0.5, 1.0],
          ),
        ),
        child: SizedBox(width: width, height: height),
      ),
    );
  }
}

/// Suppresses skeleton flash for fast (<180ms) loads (`ui-states-and-feedback`).
class DelayedSkeleton extends StatefulWidget {
  const DelayedSkeleton({
    required this.child,
    this.delay = const Duration(milliseconds: 180),
    super.key,
  });

  final Widget child;
  final Duration delay;

  @override
  State<DelayedSkeleton> createState() => _DelayedSkeletonState();
}

class _DelayedSkeletonState extends State<DelayedSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _delayCtrl = AnimationController(
    vsync: this,
    duration: widget.delay,
  )..addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        setState(() => _visible = true);
      }
    });
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    if (widget.delay <= Duration.zero) {
      _visible = true;
    } else {
      _delayCtrl.forward();
    }
  }

  @override
  void dispose() {
    _delayCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _visible ? ShimmerScope(child: widget.child) : const SizedBox.shrink();
}

/// Flat bordered skeleton card wrapper matching the app's 16dp hairline grammar.
class _SkeletonCard extends StatelessWidget {
  const _SkeletonCard({required this.child, this.padding = Insets.card});

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: context.colors.surfaceContainerLowest,
        borderRadius: Radii.brLg,
        border: Border.all(color: context.sweep.hairline),
      ),
      child: child,
    );
  }
}

/// Synchronized skeleton for generic list screens (Pantry, Ledger, History).
class SkeletonList extends StatelessWidget {
  const SkeletonList({this.count = 5, super.key});
  final int count;

  @override
  Widget build(BuildContext context) {
    return ShimmerScope(
      child: ListView.separated(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.xxl),
        itemCount: count,
        separatorBuilder: (_, __) => const SizedBox(height: Gap.sm),
        itemBuilder: (_, __) => const _SkeletonCard(
          padding: EdgeInsets.all(Gap.sm + 2),
          child: Row(
            children: [
              SkeletonBox(width: 44, height: 44, radius: Radii.md),
              SizedBox(width: Gap.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBox(width: 156, height: 14),
                    SizedBox(height: Gap.xs),
                    SkeletonBox(width: 104, height: 11),
                  ],
                ),
              ),
              SizedBox(width: Gap.sm),
              SkeletonBox(width: 68, height: 24, radius: Radii.pill),
            ],
          ),
        ),
      ),
    );
  }
}

/// Layout-matched skeleton for Home dashboard (spotlight + quick actions + near-expiry rows).
class HomeDashboardSkeleton extends StatelessWidget {
  const HomeDashboardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ShimmerScope(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.md, Gap.lg, Gap.xxl),
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              SkeletonBox(width: 148, height: 12),
              SkeletonBox(width: 84, height: 14),
            ],
          ),
          const SizedBox(height: Gap.sm),
          Container(
            decoration: BoxDecoration(
              color: context.colors.surfaceContainerLowest,
              borderRadius: Radii.brLg,
              border: Border.all(color: context.sweep.hairline),
            ),
            clipBehavior: Clip.antiAlias,
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBox(height: 164, radius: 0),
                Padding(
                  padding: Insets.card,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox(width: 210, height: 18),
                      SizedBox(height: Gap.xs),
                      SkeletonBox(width: 118, height: 12),
                      SizedBox(height: Gap.md),
                      Row(
                        children: [
                          SkeletonBox(width: 92, height: 40, radius: Radii.md),
                          Spacer(),
                          SkeletonBox(width: 148, height: 44, radius: Radii.md),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: Gap.md),
          const _SkeletonCard(
            padding: EdgeInsets.symmetric(horizontal: Gap.md, vertical: Gap.sm),
            child: Row(
              children: [
                Expanded(child: SkeletonBox(height: 52, radius: Radii.md)),
                SizedBox(width: Gap.sm),
                Expanded(child: SkeletonBox(height: 52, radius: Radii.md)),
              ],
            ),
          ),
          const SizedBox(height: Gap.lg),
          const SkeletonBox(width: 120, height: 12),
          const SizedBox(height: Gap.sm),
          for (var i = 0; i < 3; i++) ...[
            const _SkeletonCard(
              padding: EdgeInsets.all(Gap.sm + 2),
              child: Row(
                children: [
                  SkeletonBox(width: 44, height: 44, radius: Radii.md),
                  SizedBox(width: Gap.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SkeletonBox(width: 140, height: 14),
                        SizedBox(height: Gap.xs),
                        SkeletonBox(width: 96, height: 11),
                      ],
                    ),
                  ),
                  SkeletonBox(width: 64, height: 24, radius: Radii.pill),
                ],
              ),
            ),
            if (i < 2) const SizedBox(height: Gap.sm),
          ],
        ],
      ),
    );
  }
}

/// Layout-matched skeleton for Shopping List checklist.
class ShoppingSkeleton extends StatelessWidget {
  const ShoppingSkeleton({this.count = 5, super.key});
  final int count;

  @override
  Widget build(BuildContext context) {
    return ShimmerScope(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.xxl),
        children: [
          const SkeletonBox(width: 132, height: 12),
          const SizedBox(height: Gap.sm),
          _SkeletonCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < count; i++) ...[
                  const Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: Gap.md,
                      vertical: Gap.sm + 2,
                    ),
                    child: Row(
                      children: [
                        SkeletonBox(width: 24, height: 24, radius: 6),
                        SizedBox(width: Gap.sm),
                        SkeletonBox(width: 34, height: 34, radius: Radii.sm),
                        SizedBox(width: Gap.sm),
                        Expanded(child: SkeletonBox(width: 140, height: 14)),
                        SizedBox(width: Gap.sm),
                        SkeletonBox(width: 52, height: 22, radius: Radii.pill),
                      ],
                    ),
                  ),
                  if (i < count - 1)
                    Divider(height: 1, color: context.sweep.hairline),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Layout-matched skeleton for Dish Detail screen.
class DishDetailSkeleton extends StatelessWidget {
  const DishDetailSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ShimmerScope(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          const SkeletonBox(height: 240, radius: 0),
          Padding(
            padding: const EdgeInsets.all(Gap.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SkeletonBox(width: 240, height: 24),
                const SizedBox(height: Gap.sm),
                const Row(
                  children: [
                    SkeletonBox(width: 88, height: 28, radius: Radii.pill),
                    SizedBox(width: Gap.xs),
                    SkeletonBox(width: 124, height: 28, radius: Radii.pill),
                  ],
                ),
                const SizedBox(height: Gap.md),
                const _SkeletonCard(
                  child: Row(
                    children: [
                      SkeletonBox(width: 72, height: 72, radius: 36),
                      SizedBox(width: Gap.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SkeletonBox(width: 150, height: 14),
                            SizedBox(height: Gap.xs),
                            SkeletonBox(width: 190, height: 13),
                            SizedBox(height: Gap.xs),
                            SkeletonBox(width: 120, height: 13),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: Gap.md),
                _SkeletonCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SkeletonBox(width: 120, height: 18),
                      const SizedBox(height: Gap.md),
                      for (var i = 0; i < 4; i++) ...[
                        const Row(
                          children: [
                            SkeletonBox(width: 20, height: 20, radius: 10),
                            SizedBox(width: Gap.sm),
                            Expanded(child: SkeletonBox(height: 14)),
                            SizedBox(width: Gap.md),
                            SkeletonBox(width: 56, height: 14),
                          ],
                        ),
                        if (i < 3) const SizedBox(height: Gap.sm + 2),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Layout-matched skeleton for Meal Plan timeline.
class MealPlanSkeleton extends StatelessWidget {
  const MealPlanSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ShimmerScope(
      child: ListView.separated(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.md, Gap.lg, Gap.xxl),
        itemCount: 3,
        separatorBuilder: (_, __) => const SizedBox(height: Gap.sm + 2),
        itemBuilder: (_, __) => const _SkeletonCard(
          child: Row(
            children: [
              SkeletonBox(width: 56, height: 56, radius: Radii.md),
              SizedBox(width: Gap.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBox(width: 84, height: 11),
                    SizedBox(height: Gap.xs),
                    SkeletonBox(width: 170, height: 16),
                    SizedBox(height: Gap.xs),
                    SkeletonBox(width: 108, height: 12),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Layout-matched skeleton for Reports / Waste Reduction dashboard.
class ReportSkeleton extends StatelessWidget {
  const ReportSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ShimmerScope(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.xxl),
        children: const [
          _SkeletonCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBox(width: 120, height: 12),
                SizedBox(height: Gap.sm),
                SkeletonBox(width: 160, height: 22),
                SizedBox(height: Gap.xs),
                SkeletonBox(width: 190, height: 14),
              ],
            ),
          ),
          SizedBox(height: Gap.md),
          _SkeletonCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBox(width: 150, height: 12),
                SizedBox(height: Gap.lg),
                SkeletonBox(height: 140, radius: Radii.md),
              ],
            ),
          ),
          SizedBox(height: Gap.md),
          _SkeletonCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBox(width: 160, height: 12),
                SizedBox(height: Gap.md),
                SkeletonBox(height: 14),
                SizedBox(height: Gap.xs),
                SkeletonBox(height: 8, radius: Radii.pill),
                SizedBox(height: Gap.md),
                SkeletonBox(height: 14),
                SizedBox(height: Gap.xs),
                SkeletonBox(width: 180, height: 8, radius: Radii.pill),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Layout-matched skeleton for suggestion card lists.
class SuggestionSkeleton extends StatelessWidget {
  const SuggestionSkeleton({this.count = 3, super.key});
  final int count;

  @override
  Widget build(BuildContext context) {
    return ShimmerScope(
      child: ListView.separated(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.xxl),
        itemCount: count,
        separatorBuilder: (_, __) => const SizedBox(height: Gap.md),
        itemBuilder: (_, __) => Container(
          decoration: BoxDecoration(
            color: context.colors.surfaceContainerLowest,
            borderRadius: Radii.brLg,
            border: Border.all(color: context.sweep.hairline),
          ),
          clipBehavior: Clip.antiAlias,
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonBox(height: 156, radius: 0),
              Padding(
                padding: EdgeInsets.all(Gap.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBox(width: 185, height: 18),
                    SizedBox(height: Gap.xs),
                    SkeletonBox(width: 140, height: 12),
                    SizedBox(height: Gap.sm),
                    Row(
                      children: [
                        SkeletonBox(width: 92, height: 24, radius: Radii.pill),
                        SizedBox(width: Gap.xs),
                        SkeletonBox(width: 78, height: 24, radius: Radii.pill),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
