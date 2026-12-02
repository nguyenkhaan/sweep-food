import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/widgets/app_logo.dart';

/// Signature `650ms` Milestone Celebration (`~~N~~ -> 1`) at the end of Stage 2.
/// Collapses cleanly to final state under `MediaQuery.disableAnimationsOf`.
class MilestoneCelebrationView extends StatefulWidget {
  const MilestoneCelebrationView({required this.totalMeals, super.key});

  final int totalMeals;

  @override
  State<MilestoneCelebrationView> createState() =>
      _MilestoneCelebrationViewState();
}

class _MilestoneCelebrationViewState extends State<MilestoneCelebrationView>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  bool _hapticFired = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _ctrl.addListener(() {
      if (!_hapticFired && _ctrl.value >= 0.55) {
        _hapticFired = true;
        AppHaptics.success();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _ctrl.value = 1.0;
    } else if (!_ctrl.isAnimating && _ctrl.value == 0.0) {
      _ctrl.forward();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final sweep = context.sweep;

    final strikeAnim = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.30, 0.65, curve: AppMotion.easeInOutEmil),
    );
    final oneAnim = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.50, 0.95, curve: AppMotion.easeOutEmil),
    );
    final copyAnim = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.65, 1.0, curve: AppMotion.easeOutEmil),
    );

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gap.xl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedBuilder(
              animation: strikeAnim,
              builder: (context, child) {
                return Stack(
                  alignment: Alignment.center,
                  children: [
                    Text(
                      '${widget.totalMeals}',
                      style: TextStyle(
                        fontFamily: 'Fraunces',
                        fontSize: 52,
                        fontWeight: FontWeight.w700,
                        color: sweep.textTertiary.withValues(alpha: 0.6),
                      ),
                    ),
                    Positioned.fill(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: strikeAnim.value,
                          child: Container(
                            height: 4,
                            decoration: BoxDecoration(
                              color: sweep.textTertiary,
                              borderRadius: BorderRadius.circular(Radii.pill),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: Gap.xs),
            FadeTransition(
              opacity: oneAnim,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.08),
                  end: Offset.zero,
                ).animate(oneAnim),
                child: Column(
                  children: [
                    const AppLogo(size: 36),
                    Text(
                      '1',
                      style: TextStyle(
                        fontFamily: 'Fraunces',
                        fontSize: 96,
                        height: 1.0,
                        fontWeight: FontWeight.w700,
                        color: cs.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: Gap.lg),
            FadeTransition(
              opacity: copyAnim,
              child: Column(
                children: [
                  Text(
                    '${widget.totalMeals} lần mỗi tuần phải nghĩ hôm nay ăn gì.',
                    textAlign: TextAlign.center,
                    style: context.text.bodyLarge?.copyWith(
                      color: sweep.textSecondary,
                    ),
                  ),
                  const SizedBox(height: Gap.xs),
                  Text(
                    'Giờ chỉ còn 1 kế hoạch gọn gàng — ưu tiên dùng hết đồ sắp hết hạn trong tủ của bạn.',
                    textAlign: TextAlign.center,
                    style: context.text.headlineSmall?.copyWith(
                      color: cs.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
