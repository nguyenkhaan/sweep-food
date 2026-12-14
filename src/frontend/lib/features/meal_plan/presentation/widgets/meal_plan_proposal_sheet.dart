import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/app/theme/app_typography.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/widgets/app_bottom_sheet.dart';
import 'package:sweepfood/core/widgets/async_value_widget.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_entry.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_proposal.dart';
import 'package:sweepfood/features/meal_plan/presentation/controllers/meal_clock.dart';
import 'package:sweepfood/features/meal_plan/presentation/controllers/meal_plan_proposal_controller.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/safety_action_guard.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/safety_sync_banner.dart';
import 'package:sweepfood/l10n/app_localizations.dart';
import 'package:sweepfood/shared/presentation/allergy_warning_banner.dart';
import 'package:sweepfood/shared/presentation/safety_diagnostic_view.dart';

class MealPlanProposalSheet extends ConsumerStatefulWidget {
  const MealPlanProposalSheet({
    required this.planId,
    required this.weekStart,
    required this.servings,
    super.key,
  });

  final String planId;
  final DateTime weekStart;
  final int servings;

  @override
  ConsumerState<MealPlanProposalSheet> createState() =>
      _MealPlanProposalSheetState();
}

class _MealPlanProposalSheetState extends ConsumerState<MealPlanProposalSheet> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) {
        ref
            .read(mealPlanProposalControllerProvider.notifier)
            .generate(widget.weekStart, widget.servings);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cs = context.colors;
    final sweep = context.sweep;
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final proposal = ref.watch(mealPlanProposalControllerProvider);
    final allowed = ref.watch(safetyActionsAllowedProvider);
    final now = ref.watch(mealWindowProvider);
    final loaded = proposal.asData?.value;
    final canConfirm =
        allowed &&
        !proposal.isLoading &&
        loaded != null &&
        loaded.canConfirm &&
        !loaded.hasElapsedMeal(now) &&
        !loaded.warnings.contains('NO_EMPTY_MEAL_SLOTS');

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.84,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.xs, Gap.md, Gap.sm),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: cs.primaryContainer,
                    borderRadius: Radii.brMd,
                  ),
                  child: Icon(AppIcons.sparkles, size: 19, color: cs.primary),
                ),
                const SizedBox(width: Gap.sm + 2),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        l10n.mealPlanProposalTitle,
                        style: context.text.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (canConfirm)
                        Text(
                          isVi
                              ? '${loaded.items.length} món gợi ý cho tuần này'
                              : '${loaded.items.length} suggested meals this week',
                          style: context.text.bodySmall?.copyWith(
                            color: sweep.textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: l10n.commonClose,
                  icon: const Icon(AppIcons.close, size: 20),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: sweep.hairline),
          Expanded(
            child: !allowed
                ? const Padding(
                    padding: EdgeInsets.all(Gap.lg),
                    child: SafetySyncBanner(),
                  )
                : AsyncValueWidget<MealPlanProposal?>(
                    value: proposal.isLoading ? const AsyncLoading() : proposal,
                    delaySkeleton: false,
                    onRetry: () => ref
                        .read(mealPlanProposalControllerProvider.notifier)
                        .generate(widget.weekStart, widget.servings),
                    data: (value) {
                      if (value == null) {
                        return Center(
                          child: TextButton(
                            onPressed: () => ref
                                .read(
                                  mealPlanProposalControllerProvider.notifier,
                                )
                                .generate(widget.weekStart, widget.servings),
                            child: Text(l10n.safetySyncRetry),
                          ),
                        );
                      }
                      if (value.warnings.contains('ALL_MEAL_SLOTS_PASSED')) {
                        return _ProposalNoticeCard(icon: AppIcons.clock, message: l10n.mealSlotsAllPassed);
                      }
                      if (value.warnings.contains('NO_EMPTY_MEAL_SLOTS')) {
                        return _ProposalNoticeCard(
                          icon: AppIcons.badgeCheck,
                          message: l10n.mealAlreadyPlanned,
                        );
                      }
                      if (!value.canConfirm) {
                        if (value.safetyDiagnostic != null) {
                          return SingleChildScrollView(
                            padding: const EdgeInsets.all(Gap.lg),
                            child: SafetyDiagnosticView(
                              diagnostic: value.safetyDiagnostic!,
                            ),
                          );
                        }
                        final message =
                            value.warnings.contains(
                              'NO_ACCOUNTABLE_SAFE_RECIPES',
                            )
                            ? l10n.mealPlanNoAccountableRecipes
                            : value.status == 'NO_DATES'
                            ? l10n.mealPlanNoDates
                            : value.status == 'INFEASIBLE'
                            ? l10n.mealPlanProposalInfeasible
                            : l10n.mealPlanProposalUnknown;
                        return _ProposalNoticeCard(
                          icon: AppIcons.info,
                          message: message,
                        );
                      }

                      if (value.hasElapsedMeal(now)) {
                        return Column(children: [
                          _ProposalNoticeCard(icon: AppIcons.clock, message: l10n.mealProposalExpired),
                          TextButton(
                            onPressed: () => ref.read(mealPlanProposalControllerProvider.notifier).generate(widget.weekStart, widget.servings),
                            child: Text(l10n.mealPlanProposalButton),
                          ),
                        ]);
                      }
                      final grouped = <DateTime, List<ProposedMeal>>{};
                      for (final item in value.items) {
                        final key = DateTime(
                          item.date.year,
                          item.date.month,
                          item.date.day,
                        );
                        (grouped[key] ??= []).add(item);
                      }
                      final days = grouped.keys.toList()..sort();
                      final noteLines = <String>[
                        l10n.mealPlanProposalReview,
                        l10n.mealNutritionBasis,
                        if (value.warnings.contains('PARTIAL_NUTRITION_DATA'))
                          l10n.mealPlanPartialNutrition,
                        if (value.warnings.isNotEmpty)
                          l10n.mealPlanProposalWarnings,
                      ];

                      return ListView(
                        padding: const EdgeInsets.fromLTRB(
                          Gap.lg,
                          Gap.md,
                          Gap.lg,
                          Gap.lg,
                        ),
                        children: [
                          if (value.warnings.isNotEmpty) ...[
                            AllergyWarningBanner(warnings: value.warnings),
                            Gap.gapSm,
                          ],
                          _CompactNotesCard(lines: noteLines),
                          Gap.gapMd,
                          for (var d = 0; d < days.length; d++) ...[
                            if (d > 0) Gap.gapMd,
                            _ProposalDaySection(
                              date: days[d],
                              meals: grouped[days[d]]!,
                              l10n: l10n,
                            ),
                          ],
                        ],
                      );
                    },
                  ),
          ),
          if (canConfirm)
            DecoratedBox(
              decoration: BoxDecoration(
                color: cs.surfaceContainerLowest,
                border: Border(top: BorderSide(color: sweep.hairline)),
              ),
              child: SafeArea(
                top: false,
                minimum: const EdgeInsets.fromLTRB(
                  Gap.lg,
                  Gap.sm,
                  Gap.lg,
                  Gap.sm,
                ),
                child: SizedBox(
                  height: kMinTapTarget,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: cs.primary,
                      foregroundColor: cs.onPrimary,
                      elevation: 0,
                      shape: const RoundedRectangleBorder(
                        borderRadius: Radii.brLg,
                      ),
                    ),
                    onPressed: () async {
                      AppHaptics.medium();
                      final saved = await ref
                          .read(mealPlanProposalControllerProvider.notifier)
                          .confirm(widget.planId);
                      if (saved && context.mounted) {
                        AppHaptics.success();
                        Navigator.of(context).pop();
                      }
                    },
                    icon: const Icon(AppIcons.check, size: 18),
                    label: Text(
                      l10n.mealPlanProposalConfirm,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CompactNotesCard extends StatelessWidget {
  const _CompactNotesCard({required this.lines});

  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final sweep = context.sweep;
    final cs = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: Gap.md,
        vertical: Gap.sm + 2,
      ),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: Radii.brMd,
        border: Border.all(color: sweep.hairline),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(AppIcons.info, size: 15, color: sweep.textSecondary),
          ),
          const SizedBox(width: Gap.xs + 2),
          Expanded(
            child: Text(
              lines.join(' '),
              style: context.text.bodySmall?.copyWith(
                color: sweep.textSecondary,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProposalNoticeCard extends StatelessWidget {
  const _ProposalNoticeCard({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final sweep = context.sweep;
    return Padding(
      padding: const EdgeInsets.all(Gap.lg),
      child: Center(
        child: Container(
          padding: const EdgeInsets.all(Gap.lg),
          decoration: BoxDecoration(
            color: cs.surfaceContainerLowest,
            borderRadius: Radii.brLg,
            border: Border.all(color: sweep.hairline),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: cs.primaryContainer,
                  borderRadius: Radii.brMd,
                ),
                child: Icon(icon, size: 22, color: cs.primary),
              ),
              Gap.gapSm,
              Text(
                message,
                textAlign: TextAlign.center,
                style: context.text.bodyMedium?.copyWith(
                  color: sweep.textSecondary,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProposalDaySection extends StatelessWidget {
  const _ProposalDaySection({
    required this.date,
    required this.meals,
    required this.l10n,
  });

  final DateTime date;
  final List<ProposedMeal> meals;
  final AppL10n l10n;

  String _weekdayShort(DateTime d) => switch (d.weekday) {
    DateTime.monday => l10n.wdMon,
    DateTime.tuesday => l10n.wdTue,
    DateTime.wednesday => l10n.wdWed,
    DateTime.thursday => l10n.wdThu,
    DateTime.friday => l10n.wdFri,
    DateTime.saturday => l10n.wdSat,
    _ => l10n.wdSun,
  };

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final sweep = context.sweep;
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final dayTitle =
        '${_weekdayShort(date)}, ${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, Gap.xs),
          child: Row(
            children: [
              Text(
                dayTitle.toUpperCase(),
                style: context.text.labelSmall?.copyWith(
                  letterSpacing: 0.6,
                  fontWeight: FontWeight.w800,
                  color: sweep.textSecondary,
                ),
              ),
              const Spacer(),
              Text(
                isVi ? '${meals.length} bữa' : '${meals.length} meals',
                style: context.text.labelSmall?.copyWith(
                  letterSpacing: 0,
                  color: sweep.textTertiary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        SheetGroupCard(
          child: Column(
            children: [
              for (var i = 0; i < meals.length; i++) ...[
                if (i > 0) Divider(height: 1, color: sweep.hairline),
                _ProposalMealRow(item: meals[i], l10n: l10n, cs: cs),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ProposalMealRow extends StatelessWidget {
  const _ProposalMealRow({
    required this.item,
    required this.l10n,
    required this.cs,
  });

  final ProposedMeal item;
  final AppL10n l10n;
  final ColorScheme cs;

  @override
  Widget build(BuildContext context) {
    final sweep = context.sweep;
    final (Color bg, Color fg) = switch (item.slot) {
      MealSlot.breakfast => (sweep.soon.bg, sweep.soon.fg),
      MealSlot.lunch => (cs.primaryContainer, cs.primary),
      MealSlot.dinner => (
        sweep.ctaWarm.withValues(alpha: 0.12),
        sweep.ctaWarm,
      ),
      MealSlot.snack => (sweep.subtleFill, sweep.textSecondary),
    };

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Gap.md,
        vertical: Gap.sm + 2,
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(Radii.pill),
            ),
            child: Text(
              item.slot.label(l10n),
              style: context.text.labelSmall?.copyWith(
                letterSpacing: 0,
                color: fg,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: Gap.sm + 2),
          Expanded(
            child: Text(
              item.recipeName,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.text.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: cs.onSurface,
              ),
            ),
          ),
          const SizedBox(width: Gap.xs),
          Text(
            l10n.servingsCount(item.servings.round().clamp(1, 99)),
            style: AppTypography.tabular(
              context.text.labelSmall?.copyWith(
                letterSpacing: 0,
                color: sweep.textTertiary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
