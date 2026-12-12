import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/features/personalization/domain/entities/personalization_enums.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/segmented_step_bar.dart';

/// Clean, airy wizard scaffold without `EmeraldSplitHeader` for Stage 1 & Stage 2.
/// Handles `PopScope` step-back, directional `AnimatedSwitcher`, and sticky bottom CTA.
class PersonalizationScaffold extends StatelessWidget {
  const PersonalizationScaffold({
    required this.totalSteps,
    required this.currentStep,
    required this.direction,
    required this.stepKey,
    required this.body,
    required this.primaryLabel,
    required this.onPrimaryPressed,
    this.onBack,
    this.trailingAction,
    this.headerPill,
    this.bottomSummary,
    this.secondaryBottomAction,
    this.footer,
    this.isSaving = false,
    this.canPopAtRoot = true,
    this.hideChrome = false,
    super.key,
  });

  final int totalSteps;
  final int currentStep;
  final StepDirection direction;
  final Key stepKey;
  final Widget body;
  final String primaryLabel;
  final VoidCallback? onPrimaryPressed;
  final VoidCallback? onBack;
  final Widget? trailingAction;
  final Widget? headerPill;
  final Widget? bottomSummary;
  final Widget? secondaryBottomAction;
  final Widget? footer;
  final bool isSaving;
  final bool canPopAtRoot;
  final bool hideChrome;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final sweep = context.sweep;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final enterDuration = AppMotion.resolve(context, AppMotion.stepEnter);
    final exitDuration = AppMotion.resolve(context, AppMotion.stepExit);

    return PopScope(
      canPop: currentStep == 0 && canPopAtRoot,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          onBack?.call();
        }
      },
      child: Scaffold(
        backgroundColor: cs.surface,
        resizeToAvoidBottomInset: true,
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!hideChrome) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Gap.sm,
                    Gap.xs,
                    Gap.md,
                    Gap.xs,
                  ),
                  child: Row(
                    children: [
                      if (onBack != null)
                        Semantics(
                          button: true,
                          label: context.l10n.persBackSemantics,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(Radii.pill),
                            onTap: onBack,
                            child: SizedBox(
                              width: 48,
                              height: 48,
                              child: Icon(
                                AppIcons.chevronLeft,
                                size: 22,
                                color: cs.onSurface,
                              ),
                            ),
                          ),
                        )
                      else
                        const SizedBox(width: 48, height: 48),
                      const Spacer(),
                      if (headerPill != null) headerPill!,
                      const Spacer(),
                      if (trailingAction != null)
                        trailingAction!
                      else
                        const SizedBox(width: 48),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
                  child: SegmentedStepBar(
                    totalSteps: totalSteps,
                    currentStep: currentStep,
                  ),
                ),
                const SizedBox(height: Gap.md),
              ],
              Expanded(
                child: AnimatedSwitcher(
                  duration: enterDuration,
                  reverseDuration: exitDuration,
                  switchInCurve: const Interval(
                    .25,
                    1,
                    curve: Curves.easeOutCubic,
                  ),
                  switchOutCurve: Curves.easeInCubic,
                  layoutBuilder: (currentChild, previousChildren) => Stack(
                    alignment: Alignment.topCenter,
                    children: [
                      for (final page in [...previousChildren, ?currentChild])
                        ExcludeFocus(
                          key: page.key,
                          excluding: page != currentChild,
                          child: ExcludeSemantics(
                            excluding: page != currentChild,
                            child: IgnorePointer(
                              ignoring: page != currentChild,
                              child: page,
                            ),
                          ),
                        ),
                    ],
                  ),
                  transitionBuilder: (child, animation) {
                    if (reduceMotion) {
                      return FadeTransition(opacity: animation, child: child);
                    }
                    final isIncoming = child.key == stepKey;
                    final sign = direction == StepDirection.forward
                        ? 1.0
                        : -1.0;
                    final beginOffset = isIncoming
                        ? Offset(0.06 * sign, 0)
                        : Offset(-0.06 * sign, 0);
                    final slide = Tween<Offset>(
                      begin: beginOffset,
                      end: Offset.zero,
                    ).animate(animation);
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(position: slide, child: child),
                    );
                  },
                  child: KeyedSubtree(key: stepKey, child: body),
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: cs.surfaceContainerLowest,
              border: Border(top: BorderSide(color: sweep.hairline)),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                Gap.lg,
                Gap.sm,
                Gap.lg,
                Gap.md,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (bottomSummary != null) ...[
                    bottomSummary!,
                    const SizedBox(height: Gap.xs),
                  ],
                  if (secondaryBottomAction != null) ...[
                    Center(child: secondaryBottomAction!),
                    const SizedBox(height: Gap.xs),
                  ],
                  SizedBox(
                    height: 52,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: sweep.ctaWarm,
                        foregroundColor: sweep.onCtaWarm,
                        disabledBackgroundColor: cs.surfaceContainerHigh,
                        disabledForegroundColor: sweep.textTertiary,
                        shape: const RoundedRectangleBorder(
                          borderRadius: Radii.brMd,
                        ),
                      ),
                      onPressed: isSaving ? null : onPrimaryPressed,
                      child: isSaving
                          ? SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: sweep.onCtaWarm,
                              ),
                            )
                          : Text(
                              primaryLabel,
                              style: context.text.labelLarge?.copyWith(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: onPrimaryPressed == null
                                    ? sweep.textTertiary
                                    : sweep.onCtaWarm,
                              ),
                            ),
                    ),
                  ),
                  if (footer != null) ...[Gap.gapXs, footer!],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
