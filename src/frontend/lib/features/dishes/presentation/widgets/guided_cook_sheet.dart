import 'dart:async';

import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/app/theme/app_typography.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/widgets/app_bottom_sheet.dart';
import 'package:sweepfood/features/dishes/domain/entities/cooking_step.dart';

/// Interactive step-by-step cook mode sheet with an optional per-step timer.
class GuidedCookSheet extends StatefulWidget {
  const GuidedCookSheet({
    required this.dishName,
    required this.steps,
    this.onFinishCooking,
    super.key,
  });

  final String dishName;
  final List<CookingStep> steps;
  final VoidCallback? onFinishCooking;

  static Future<void> show(
    BuildContext context, {
    required String dishName,
    required List<CookingStep> steps,
    VoidCallback? onFinishCooking,
  }) => showAppBottomSheet<void>(
    context,
    builder: (_) => GuidedCookSheet(
      dishName: dishName,
      steps: steps,
      onFinishCooking: onFinishCooking,
    ),
  );

  @override
  State<GuidedCookSheet> createState() => _GuidedCookSheetState();
}

class _GuidedCookSheetState extends State<GuidedCookSheet> {
  int _index = 0;
  int? _manualMinutes;
  CookingStep get _current => widget.steps[_index];

  void _goTo(int nextIndex) {
    AppHaptics.selection();
    setState(() {
      _index = nextIndex.clamp(0, widget.steps.length - 1);
      _manualMinutes = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sweep = context.sweep;
    final total = widget.steps.length;
    if (total == 0) return const SizedBox.shrink();
    final progress = (_index + 1) / total;
    final isLast = _index >= total - 1;
    final prescribed = _current.durationMin;
    final mins = prescribed != null && prescribed > 0
        ? prescribed
        : _manualMinutes;

    return SheetBody(
      icon: AppIcons.cook,
      warmIcon: true,
      title: widget.dishName,

      child: SingleChildScrollView(
        key: ValueKey(_index),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(Radii.pill),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: progress),
                duration: AppMotion.resolve(context, context.motion.medium),
                curve: AppMotion.resolveCurve(
                  context,
                  context.motion.enterCurve,
                ),
                builder: (_, val, __) => LinearProgressIndicator(
                  value: val,
                  minHeight: 6,
                  backgroundColor: sweep.subtleFill,
                  valueColor: AlwaysStoppedAnimation(context.colors.primary),
                ),
              ),
            ),
            Gap.gapMd,
            SheetGroupCard(
              padding: const EdgeInsets.all(Gap.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Gap.sm + 2,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: sweep.heroSurface,
                      borderRadius: BorderRadius.circular(Radii.pill),
                    ),
                    child: Text(
                      l10n.dishStepOf(_index + 1, total),
                      style: context.text.labelSmall?.copyWith(
                        letterSpacing: 0,
                        color: sweep.onHeroSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Gap.gapSm,
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      _current.text,
                      style: context.text.titleLarge?.copyWith(height: 1.45),
                    ),
                  ),
                  Gap.gapMd,
                  if (mins != null)
                    _StepTimer(minutes: mins)
                  else
                    PopupMenuButton<int>(
                      tooltip: l10n.timerChoose,
                      onSelected: (value) =>
                          setState(() => _manualMinutes = value),
                      itemBuilder: (context) => [
                        for (final minutes in [
                          1,
                          2,
                          3,
                          5,
                          10,
                          15,
                          20,
                          30,
                          45,
                          60,
                        ])
                          PopupMenuItem(
                            value: minutes,
                            child: Text(l10n.minutesLabel(minutes)),
                          ),
                      ],
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Row(
                          children: [
                            ExcludeSemantics(
                              child: Icon(
                                AppIcons.timer,
                                color: context.colors.primary,
                              ),
                            ),
                            const SizedBox(width: Gap.sm),
                            Expanded(
                              child: Text(
                                l10n.timerChoose,
                                style: context.text.labelLarge,
                              ),
                            ),
                            const ExcludeSemantics(
                              child: Icon(AppIcons.chevronDown),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Gap.gapMd,
            LayoutBuilder(
              builder: (context, constraints) {
                final previous = SheetCancelButton(
                  icon: AppIcons.chevronLeft,
                  label: l10n.dishPrevStep,
                  onPressed: _index > 0 ? () => _goTo(_index - 1) : null,
                );
                final next = SheetWarmButton(
                  icon: isLast ? AppIcons.check : AppIcons.chevronRight,
                  label: isLast ? l10n.dishFinishCooking : l10n.dishNextStep,
                  onPressed: isLast
                      ? () {
                          AppHaptics.medium();
                          Navigator.of(context).pop();
                          widget.onFinishCooking?.call();
                        }
                      : () => _goTo(_index + 1),
                );
                if (constraints.maxWidth < 340 ||
                    MediaQuery.textScalerOf(context).scale(16) > 19) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [next, Gap.gapSm, previous],
                  );
                }
                return Row(
                  children: [
                    Expanded(flex: 4, child: previous),
                    const SizedBox(width: Gap.sm),
                    Expanded(flex: 6, child: next),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

// Keep timer ticks local. A step change disposes its timer via the scroll view key.
class _StepTimer extends StatefulWidget {
  const _StepTimer({required this.minutes});
  final int minutes;
  @override
  State<_StepTimer> createState() => _StepTimerState();
}

class _StepTimerState extends State<_StepTimer> {
  Timer? _timer;
  late int _remainingSeconds;
  bool _running = false;

  @override
  void initState() {
    super.initState();
    _syncTimerToStep();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _syncTimerToStep() {
    _timer?.cancel();
    _running = false;
    _remainingSeconds = widget.minutes * 60;
  }

  void _toggleTimer() {
    AppHaptics.selection();
    if (_running) {
      _timer?.cancel();
      setState(() => _running = false);
      return;
    }
    if (_remainingSeconds == 0) {
      _syncTimerToStep();
    }
    setState(() => _running = true);
    final startSeconds = _remainingSeconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (t.tick >= startSeconds) {
        t.cancel();
        AppHaptics.success();
        setState(() {
          _remainingSeconds = 0;
          _running = false;
        });
      } else {
        setState(() => _remainingSeconds = startSeconds - t.tick);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final rem = _remainingSeconds;
    final total = widget.minutes * 60;
    final done = rem == 0;
    final sweep = context.sweep;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: done ? sweep.successBg : sweep.subtleFill,
        borderRadius: Radii.brLg,
      ),
      child: Padding(
        padding: const EdgeInsets.all(Gap.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    liveRegion: done,
                    child: Text(
                      done ? l10n.dishTimerDone : _formatClock(rem),
                      style: AppTypography.tabular(
                        context.text.headlineMedium?.copyWith(
                          color: done
                              ? sweep.successFg
                              : context.colors.onSurface,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l10n.restartTimer,
                  icon: const ExcludeSemantics(
                    child: Icon(Icons.replay_rounded),
                  ),
                  onPressed: _running || rem != total
                      ? () {
                          AppHaptics.selection();
                          setState(_syncTimerToStep);
                        }
                      : null,
                ),
              ],
            ),
            Gap.gapSm,
            ExcludeSemantics(
              child: LinearProgressIndicator(
                value: rem / total,
                minHeight: Gap.xs,
                borderRadius: Radii.brSm,
              ),
            ),
            Gap.gapSm,
            FilledButton.tonal(
              onPressed: _toggleTimer,
              style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
              child: Text(
                _running
                    ? l10n.dishTimerPause
                    : rem < total && rem > 0
                    ? l10n.dishTimerResume
                    : l10n.dishTimerStart(widget.minutes),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _formatClock(int totalSeconds) {
    final m = totalSeconds ~/ 60;
    final s = totalSeconds % 60;
    final mm = m.toString().padLeft(2, '0');
    final ss = s.toString().padLeft(2, '0');
    return '$mm:$ss';
  }
}
