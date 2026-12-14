import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/widgets/primary_button.dart';

/// Acknowledges a confirmed save before the user continues their setup.
class FoodProfileCompletionView extends StatefulWidget {
  const FoodProfileCompletionView({required this.onContinue, super.key});

  final VoidCallback onContinue;

  @override
  State<FoodProfileCompletionView> createState() =>
      _FoodProfileCompletionViewState();
}

class _FoodProfileCompletionViewState extends State<FoodProfileCompletionView>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: AppMotion.profileCompletion,
  )..addListener(_onTick);
  bool _hapticFired = false;
  bool _continuing = false;

  void _onTick() {
    if (!_hapticFired && _controller.value >= .65) {
      _hapticFired = true;
      AppHaptics.success();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      _controller.value = 1;
    } else if (_controller.value == 0) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _continue() {
    if (_continuing) return;
    setState(() => _continuing = true);
    widget.onContinue();
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: cs.surface,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Padding(
                  padding: const EdgeInsets.all(Gap.xl),
                  child: AnimatedBuilder(
                    animation: _controller,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        SvgPicture.asset(
                          'assets/illustrations/welcome_recipes.svg',
                        ),
                        SvgPicture.asset(
                          'assets/illustrations/welcome_ingredients.svg',
                        ),
                      ],
                    ),
                    builder: (context, child) {
                      final t = _controller.value;
                      final bowl = const Interval(
                        0,
                        .45,
                        curve: Curves.easeOutCubic,
                      ).transform(t);
                      final badge = const Interval(
                        .3,
                        .65,
                        curve: Curves.easeOutCubic,
                      ).transform(t);
                      final check = const Interval(
                        .45,
                        .85,
                        curve: Curves.easeInOutCubic,
                      ).transform(t);
                      final copy = const Interval(
                        .45,
                        1,
                        curve: Curves.easeOutCubic,
                      ).transform(t);
                      return Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          ExcludeSemantics(
                            child: SizedBox(
                              height: Gap.xxxl * 5,
                              child: FittedBox(
                                child: SizedBox(
                                  width: 220,
                                  height: 180,
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      Opacity(
                                        opacity: bowl,
                                        child: Transform.translate(
                                          offset: Offset(
                                            0,
                                            Gap.sm * (1 - bowl),
                                          ),
                                          child: child,
                                        ),
                                      ),
                                      Positioned(
                                        right: 24,
                                        bottom: 20,
                                        child: Transform.scale(
                                          scale: .7 + .3 * badge,
                                          child: Opacity(
                                            opacity: badge.clamp(0, 1),
                                            child: Container(
                                              width: 52,
                                              height: 52,
                                              padding: const EdgeInsets.all(
                                                Gap.sm,
                                              ),
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: cs.primary,
                                                border: Border.all(
                                                  color: cs.surface,
                                                  width: Gap.xxs,
                                                ),
                                              ),
                                              child: CustomPaint(
                                                painter: _CheckPainter(
                                                  check,
                                                  cs.onPrimary,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Gap.gapXl,
                          Opacity(
                            opacity: copy,
                            child: Transform.translate(
                              offset: Offset(0, Gap.xs * (1 - copy)),
                              child: Column(
                                children: [
                                  Semantics(
                                    liveRegion: true,
                                    header: true,
                                    child: Text(
                                      context.l10n.persProfileCompleteTitle,
                                      textAlign: TextAlign.center,
                                      style: context.text.headlineMedium,
                                    ),
                                  ),
                                  Gap.gapSm,
                                  Text(
                                    context.l10n.persProfileCompleteBody,
                                    textAlign: TextAlign.center,
                                    style: context.text.bodyLarge?.copyWith(
                                      color: context.sweep.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          minimum: const EdgeInsets.all(Gap.lg),
          child: PrimaryButton(
            label: context.l10n.commonDone,
            onPressed: _continuing ? null : _continue,
          ),
        ),
      ),
    );
  }
}

class _CheckPainter extends CustomPainter {
  const _CheckPainter(this.progress, this.color);
  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * .1, size.height * .5)
      ..lineTo(size.width * .38, size.height * .78)
      ..lineTo(size.width * .9, size.height * .2);
    final metric = path.computeMetrics().first;
    canvas.drawPath(
      metric.extractPath(0, metric.length * progress),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _CheckPainter oldDelegate) =>
      progress != oldDelegate.progress || color != oldDelegate.color;
}
