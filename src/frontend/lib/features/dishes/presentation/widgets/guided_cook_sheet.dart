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
  int _direction = 1;
  final Map<int, int> _manualMinutesByStep = {};
  Timer? _timer;
  int? _timerStepIndex;
  int _timerTotalSeconds = 0;
  int _timerRemainingSeconds = 0;
  bool _timerRunning = false;

  CookingStep get _current => widget.steps[_index];

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _goTo(int nextIndex) {
    final clamped = nextIndex.clamp(0, widget.steps.length - 1);
    if (clamped == _index) return;
    AppHaptics.selection();
    setState(() {
      _direction = clamped > _index ? 1 : -1;
      _index = clamped;
    });
  }

  void _toggleTimerForCurrent(int minutes) {
    AppHaptics.selection();
    final isSameStep = _timerStepIndex == _index;
    if (isSameStep && _timerRunning) {
      _timer?.cancel();
      setState(() => _timerRunning = false);
      return;
    }
    _timer?.cancel();
    if (!isSameStep || _timerRemainingSeconds <= 0) {
      _timerStepIndex = _index;
      _timerTotalSeconds = minutes * 60;
      _timerRemainingSeconds = minutes * 60;
    }
    setState(() => _timerRunning = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_timerRemainingSeconds <= 1) {
        t.cancel();
        AppHaptics.success();
        setState(() {
          _timerRemainingSeconds = 0;
          _timerRunning = false;
        });
      } else {
        setState(() => _timerRemainingSeconds -= 1);
      }
    });
  }

  void _resetTimerForCurrent(int minutes) {
    AppHaptics.selection();
    _timer?.cancel();
    setState(() {
      _timerStepIndex = _index;
      _timerTotalSeconds = minutes * 60;
      _timerRemainingSeconds = minutes * 60;
      _timerRunning = false;
    });
  }

  void _addOneMinuteForCurrent(int minutes) {
    AppHaptics.selection();
    setState(() {
      if (_timerStepIndex != _index) {
        _timerStepIndex = _index;
        _timerTotalSeconds = (minutes + 1) * 60;
        _timerRemainingSeconds = (minutes + 1) * 60;
      } else {
        _timerTotalSeconds += 60;
        _timerRemainingSeconds += 60;
      }
    });
  }

  void _clearManualForCurrent() {
    AppHaptics.selection();
    if (_timerStepIndex == _index) {
      _timer?.cancel();
      _timerStepIndex = null;
      _timerRunning = false;
      _timerRemainingSeconds = 0;
      _timerTotalSeconds = 0;
    }
    setState(() => _manualMinutesByStep.remove(_index));
  }

  void _onHorizontalSwipe(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (velocity < -220 && _index < widget.steps.length - 1) {
      _goTo(_index + 1);
    } else if (velocity > 220 && _index > 0) {
      _goTo(_index - 1);
    }
  }

  /// Extracts a suggested duration in minutes when a cooking instruction mentions
  /// time like "15-20 phút", "10 phút", or "15 min".
  int? _extractSuggestedMinutes(String text) {
    final match = RegExp(
      r'(\d{1,3})\s*(?:[-–]\s*\d{1,3}\s*)?(?:phút|p\b|min)',
      caseSensitive: false,
    ).firstMatch(text);
    final parsed = int.tryParse(match?.group(1) ?? '');
    if (parsed == null || parsed < 1 || parsed > 180) return null;
    return parsed;
  }

  Future<void> _pickCustomMinutes(BuildContext context, int initial) async {
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    var chosen = initial.clamp(1, 180);
    final picked = await showAppBottomSheet<int>(
      context,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final cs = ctx.colors;
          final sweep = ctx.sweep;
          return SheetBody(
            icon: AppIcons.timer,
            title: isVi ? 'Hẹn giờ tùy chỉnh' : 'Custom timer',
            subtitle: isVi
                ? 'Chọn số phút phù hợp cho bước nấu này'
                : 'Pick any duration for this step',
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SheetGroupCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: Gap.md,
                    vertical: Gap.md,
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton.outlined(
                            tooltip: '-1',
                            onPressed: chosen > 1
                                ? () {
                                    AppHaptics.selection();
                                    setSheetState(() => chosen -= 1);
                                  }
                                : null,
                            icon: const Icon(AppIcons.minus, size: 18),
                          ),
                          const SizedBox(width: Gap.lg),
                          Text(
                            ctx.l10n.minutesLabel(chosen),
                            style: AppTypography.tabular(
                              ctx.text.headlineMedium?.copyWith(
                                color: cs.primary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: Gap.lg),
                          IconButton.outlined(
                            tooltip: '+1',
                            onPressed: chosen < 180
                                ? () {
                                    AppHaptics.selection();
                                    setSheetState(() => chosen += 1);
                                  }
                                : null,
                            icon: const Icon(AppIcons.add, size: 18),
                          ),
                        ],
                      ),
                      const SizedBox(height: Gap.sm),
                      Wrap(
                        spacing: Gap.xs,
                        runSpacing: Gap.xs,
                        alignment: WrapAlignment.center,
                        children: [
                          for (final delta in [-5, -1, 1, 5, 10])
                            ActionChip(
                              label: Text(
                                '${delta > 0 ? '+' : ''}$delta ${isVi ? 'phút' : 'm'}',
                                style: ctx.text.labelSmall?.copyWith(
                                  letterSpacing: 0,
                                  fontWeight: FontWeight.w600,
                                  color: sweep.textSecondary,
                                ),
                              ),
                              onPressed: () {
                                AppHaptics.selection();
                                setSheetState(
                                  () => chosen = (chosen + delta).clamp(1, 180),
                                );
                              },
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                Gap.gapMd,
                SheetWarmButton(
                  icon: AppIcons.timer,
                  label: ctx.l10n.dishTimerStart(chosen),
                  onPressed: () {
                    AppHaptics.selection();
                    Navigator.of(ctx).pop(chosen);
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
    if (picked != null && mounted) {
      setState(() => _manualMinutesByStep[_index] = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sweep = context.sweep;
    final cs = context.colors;
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final total = widget.steps.length;
    if (total == 0) return const SizedBox.shrink();
    final progress = (_index + 1) / total;
    final isLast = _index >= total - 1;
    final prescribed = _current.durationMin;
    final mins = prescribed != null && prescribed > 0
        ? prescribed
        : _manualMinutesByStep[_index];
    final showFloatingTimer =
        _timerStepIndex != null &&
        _timerStepIndex != _index &&
        (_timerRunning || _timerRemainingSeconds > 0);

    return SheetBody(
      icon: AppIcons.cook,
      warmIcon: true,
      title: widget.dishName,

      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragEnd: _onHorizontalSwipe,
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
                    valueColor: AlwaysStoppedAnimation(cs.primary),
                  ),
                ),
              ),
              if (showFloatingTimer) ...[
                Gap.gapSm,
                Material(
                  color: cs.primaryContainer,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(Radii.pill),
                    side: BorderSide(color: cs.primary.withValues(alpha: 0.25)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _goTo(_timerStepIndex!),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: Gap.md,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            AppIcons.timer,
                            size: 16,
                            color: cs.onPrimaryContainer,
                          ),
                          const SizedBox(width: Gap.xs),
                          Expanded(
                            child: Text(
                              isVi
                                  ? 'Bước ${_timerStepIndex! + 1} · ${_StepTimer.formatClock(_timerRemainingSeconds)}'
                                  : 'Step ${_timerStepIndex! + 1} · ${_StepTimer.formatClock(_timerRemainingSeconds)}',
                              style: AppTypography.tabular(
                                context.text.labelMedium?.copyWith(
                                  letterSpacing: 0,
                                  color: cs.onPrimaryContainer,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                          Text(
                            isVi ? 'Xem →' : 'View →',
                            style: context.text.labelSmall?.copyWith(
                              letterSpacing: 0,
                              color: cs.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
              Gap.gapMd,
              AnimatedSwitcher(
                duration: AppMotion.resolve(context, context.motion.fast),
                transitionBuilder: (child, anim) {
                  final offset = Tween<Offset>(
                    begin: Offset(0.08 * _direction, 0),
                    end: Offset.zero,
                  ).animate(
                    CurvedAnimation(parent: anim, curve: Curves.easeOutCubic),
                  );
                  return FadeTransition(
                    opacity: anim,
                    child: SlideTransition(position: offset, child: child),
                  );
                },
                child: SheetGroupCard(
                  key: ValueKey('step-card-$_index'),
                  padding: const EdgeInsets.all(Gap.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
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
                          const Spacer(),
                          if (total > 1)
                            Text(
                              Localizations.localeOf(context).languageCode ==
                                      'vi'
                                  ? 'Vuốt để chuyển bước'
                                  : 'Swipe for steps',
                              style: context.text.labelSmall?.copyWith(
                                letterSpacing: 0,
                                color: sweep.textTertiary,
                              ),
                            ),
                        ],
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
                    _StepTimer(
                      minutes: mins,
                      remainingSeconds: _timerStepIndex == _index
                          ? _timerRemainingSeconds
                          : mins * 60,
                      totalSeconds: _timerStepIndex == _index &&
                              _timerTotalSeconds > 0
                          ? _timerTotalSeconds
                          : mins * 60,
                      running: _timerStepIndex == _index && _timerRunning,
                      onToggle: () => _toggleTimerForCurrent(mins),
                      onReset: () => _resetTimerForCurrent(mins),
                      onAddOneMinute: () => _addOneMinuteForCurrent(mins),
                      onClearManual: prescribed == null || prescribed <= 0
                          ? _clearManualForCurrent
                          : null,
                    )
                  else
                    _InlineTimerPicker(
                      suggestedMinutes: _extractSuggestedMinutes(_current.text),
                      onPickMinutes: (minutes) {
                        AppHaptics.selection();
                        setState(() => _manualMinutesByStep[_index] = minutes);
                      },
                      onCustomTap: () => _pickCustomMinutes(
                        context,
                        _extractSuggestedMinutes(_current.text) ?? 10,
                      ),
                    ),
                  ],
                ),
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
      ),
    );
  }
}

// Keep timer ticks local. A step change disposes its timer via the scroll view key.
class _InlineTimerPicker extends StatelessWidget {
  const _InlineTimerPicker({
    required this.onPickMinutes,
    required this.onCustomTap,
    this.suggestedMinutes,
  });

  final int? suggestedMinutes;
  final ValueChanged<int> onPickMinutes;
  final VoidCallback onCustomTap;

  static const _presets = [3, 5, 10, 15, 20, 30];

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cs = context.colors;
    final sweep = context.sweep;
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final presets = [
      for (final m in _presets)
        if (m != suggestedMinutes) m,
    ];

    return Container(
      padding: const EdgeInsets.all(Gap.sm + 2),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: Radii.brMd,
        border: Border.all(color: sweep.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ExcludeSemantics(
                child: Icon(AppIcons.timer, size: 16, color: cs.primary),
              ),
              const SizedBox(width: Gap.xs),
              Expanded(
                child: Text(
                  l10n.timerChoose,
                  style: context.text.labelMedium?.copyWith(
                    color: sweep.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: Gap.xs),
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: onCustomTap,
                child: Text(
                  isVi ? 'Tùy chỉnh' : 'Custom',
                  style: context.text.labelMedium?.copyWith(
                    color: cs.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: Gap.xs),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                if (suggestedMinutes != null) ...[
                  _TimerPresetPill(
                    label: isVi
                        ? 'Gợi ý ${l10n.minutesLabel(suggestedMinutes!)}'
                        : 'Suggested ${l10n.minutesLabel(suggestedMinutes!)}',
                    highlighted: true,
                    icon: AppIcons.sparkles,
                    onTap: () => onPickMinutes(suggestedMinutes!),
                  ),
                  const SizedBox(width: Gap.xs),
                ],
                for (final minutes in presets) ...[
                  if (minutes != presets.first) const SizedBox(width: Gap.xs),
                  _TimerPresetPill(
                    label: l10n.minutesLabel(minutes),
                    highlighted: false,
                    onTap: () => onPickMinutes(minutes),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TimerPresetPill extends StatelessWidget {
  const _TimerPresetPill({
    required this.label,
    required this.highlighted,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool highlighted;
  final IconData? icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final sweep = context.sweep;
    return Material(
      color: highlighted ? cs.primaryContainer : cs.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.pill),
        side: BorderSide(
          color: highlighted ? cs.primary : sweep.hairline,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.sm + 2, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 13, color: cs.primary),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: context.text.labelMedium?.copyWith(
                  letterSpacing: 0,
                  color: highlighted ? cs.onPrimaryContainer : cs.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepTimer extends StatelessWidget {
  const _StepTimer({
    required this.minutes,
    required this.remainingSeconds,
    required this.totalSeconds,
    required this.running,
    required this.onToggle,
    required this.onReset,
    required this.onAddOneMinute,
    this.onClearManual,
  });

  final int minutes;
  final int remainingSeconds;
  final int totalSeconds;
  final bool running;
  final VoidCallback onToggle;
  final VoidCallback onReset;
  final VoidCallback onAddOneMinute;
  final VoidCallback? onClearManual;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final rem = remainingSeconds;
    final total = totalSeconds > 0 ? totalSeconds : minutes * 60;
    final done = rem == 0;
    final sweep = context.sweep;
    final cs = context.colors;
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final progress = total == 0 ? 0.0 : (rem / total).clamp(0.0, 1.0);

    return Container(
      decoration: BoxDecoration(
        color: done
            ? sweep.successBg
            : cs.primaryContainer.withValues(alpha: 0.34),
        borderRadius: Radii.brLg,
        border: Border.all(
          color: done
              ? sweep.successFg.withValues(alpha: 0.28)
              : cs.primary.withValues(alpha: 0.16),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(Gap.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                SizedBox(
                  width: 42,
                  height: 42,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 3.5,
                        backgroundColor: cs.primary.withValues(alpha: 0.14),
                        valueColor: AlwaysStoppedAnimation(
                          done ? sweep.successFg : cs.primary,
                        ),
                      ),
                      Icon(
                        done ? AppIcons.check : AppIcons.timer,
                        size: 17,
                        color: done ? sweep.successFg : cs.primary,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: Gap.sm + 2),
                Expanded(
                  child: Semantics(
                    liveRegion: done,
                    child: Text(
                      done ? l10n.dishTimerDone : formatClock(rem),
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.fade,
                      style: AppTypography.tabular(
                        context.text.headlineMedium?.copyWith(
                          color: done ? sweep.successFg : cs.onSurface,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l10n.restartTimer,
                  visualDensity: VisualDensity.compact,
                  icon: const ExcludeSemantics(
                    child: Icon(Icons.replay_rounded),
                  ),
                  onPressed: running || rem != total ? onReset : null,
                ),
                if (onClearManual != null)
                  IconButton(
                    tooltip: l10n.timerChoose,
                    visualDensity: VisualDensity.compact,
                    icon: const ExcludeSemantics(
                      child: Icon(AppIcons.close, size: 18),
                    ),
                    onPressed: onClearManual,
                  ),
              ],
            ),
            Gap.gapSm,
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: onToggle,
                    style: FilledButton.styleFrom(
                      backgroundColor:
                          running ? cs.surfaceContainerLowest : cs.primary,
                      foregroundColor: running ? cs.primary : cs.onPrimary,
                      side: running ? BorderSide(color: cs.primary) : null,
                      elevation: 0,
                      minimumSize: const Size(0, 44),
                      shape: const RoundedRectangleBorder(
                        borderRadius: Radii.brMd,
                      ),
                    ),
                    child: Text(
                      running
                          ? l10n.dishTimerPause
                          : rem < total && rem > 0
                          ? l10n.dishTimerResume
                          : l10n.dishTimerStart(minutes),
                      maxLines: 1,
                      softWrap: false,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                if (running || (rem < total && rem > 0)) ...[
                  const SizedBox(width: Gap.xs),
                  OutlinedButton(
                    onPressed: onAddOneMinute,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: cs.primary,
                      backgroundColor: cs.surfaceContainerLowest,
                      side: BorderSide(color: cs.primary.withValues(alpha: 0.35)),
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: Gap.md),
                      shape: const RoundedRectangleBorder(
                        borderRadius: Radii.brMd,
                      ),
                    ),
                    child: Text(
                      isVi ? '+1 phút' : '+1m',
                      maxLines: 1,
                      softWrap: false,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String formatClock(int totalSeconds) {
    final m = totalSeconds ~/ 60;
    final s = totalSeconds % 60;
    final mm = m.toString().padLeft(2, '0');
    final ss = s.toString().padLeft(2, '0');
    return '$mm:$ss';
  }
}
