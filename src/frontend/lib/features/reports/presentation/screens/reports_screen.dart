import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/app/theme/app_typography.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/utils/formatters/quantity_format.dart';
import 'package:sweepfood/core/widgets/animated_counter.dart';
import 'package:sweepfood/core/widgets/async_value_widget.dart';
import 'package:sweepfood/core/widgets/emerald_split_header.dart';
import 'package:sweepfood/core/widgets/empty_state.dart';
import 'package:sweepfood/core/widgets/staggered_reveal.dart';
import 'package:sweepfood/core/widgets/tactile_card.dart';
import 'package:sweepfood/features/reports/domain/entities/waste_reduction_summary.dart';
import 'package:sweepfood/features/reports/presentation/controllers/reports_controller.dart';
import 'package:sweepfood/features/reports/presentation/widgets/period_selector.dart';
import 'package:sweepfood/features/reports/presentation/widgets/report_bar_chart.dart';

/// R-01 Báo cáo chống lãng phí (Concept B · Format 1: Big Emerald Hero Counter
/// + Clean Weekly Chart & Category Breakdown Cards).
class ReportsScreen extends ConsumerWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final sweep = context.sweep;
    final cs = context.colors;
    final period = ref.watch(reportPeriodControllerProvider);
    final async = ref.watch(reportsControllerProvider);
    final summary = async.asData?.value;

    return EmeraldSystemOverlay(
      child: Scaffold(
        backgroundColor: cs.surface,
        body: Column(
          children: [
            _ReportsEmeraldHero(
              title: l10n.reportsTitle,
              period: period,
              summary: summary,
              onPeriodChanged: (p) {
                AppHaptics.selection();
                ref.read(reportPeriodControllerProvider.notifier).set(p);
              },
            ),
            Expanded(
              child: AsyncValueWidget<WasteReductionSummary>(
                value: async,
                onRetry: () => ref.invalidate(reportsControllerProvider),
                data: (r) {
                  if (r.isEmpty && r.dishesCooked == 0) {
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(
                        Gap.lg,
                        Gap.xl,
                        Gap.lg,
                        Gap.xxl,
                      ),
                      children: [
                        EmptyState(
                          illustrationAsset:
                              'assets/illustrations/welcome_zero_waste.svg',
                          title: l10n.reportsEmptyTitle,
                          message: l10n.reportsEmptyBody,
                        ),
                      ],
                    );
                  }

                  final maxCatCount = r.byCategory.fold<int>(
                    1,
                    (m, c) => c.count > m ? c.count : m,
                  );

                  return ListView(
                    padding: EdgeInsets.fromLTRB(
                      Gap.lg,
                      Gap.xs,
                      Gap.lg,
                      Gap.lg + MediaQuery.paddingOf(context).bottom,
                    ),
                    children: [
                      _KitchenStory(summary: r, period: period),
                      Gap.gapMd,
                      if (r.weeklyBars.isNotEmpty && !r.isEmpty)
                        StaggeredReveal(
                          index: 0,
                          child: _ReportSectionCard(
                            title: l10n.weeklySavedMass,
                            child: ReportBarChart(bars: r.weeklyBars),
                          ),
                        ),
                      Gap.gapMd,
                      if (r.byCategory.isNotEmpty)
                        StaggeredReveal(
                          index: 1,
                          child: _ReportSectionCard(
                            title: l10n.savedFoods,
                            child: Column(
                              children: [
                                for (final c in r.byCategory)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: Gap.xs,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              width: 10,
                                              height: 10,
                                              decoration: BoxDecoration(
                                                color: Color(c.colorValue),
                                                borderRadius:
                                                    BorderRadius.circular(3),
                                              ),
                                            ),
                                            const SizedBox(width: Gap.sm),
                                            Expanded(
                                              child: Text(
                                                c.category,
                                                style: context.text.bodyMedium,
                                              ),
                                            ),
                                            Text(
                                              formatSavedMass(c.count / 1000),
                                              style: AppTypography.tabular(
                                                context.text.bodyMedium
                                                    ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            Radii.pill,
                                          ),
                                          child: TweenAnimationBuilder<double>(
                                            tween: Tween(
                                              begin: 0,
                                              end: (c.count / maxCatCount)
                                                  .clamp(0.08, 1.0),
                                            ),
                                            duration: AppMotion.resolve(
                                              context,
                                              context.motion.medium,
                                            ),
                                            curve: AppMotion.resolveCurve(
                                              context,
                                              context.motion.enterCurve,
                                            ),
                                            builder: (_, v, __) =>
                                                LinearProgressIndicator(
                                                  value: v,
                                                  minHeight: 6,
                                                  backgroundColor:
                                                      sweep.subtleFill,
                                                  valueColor:
                                                      AlwaysStoppedAnimation(
                                                        Color(c.colorValue),
                                                      ),
                                                ),
                                          ),
                                        ),
                                      ],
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
          ],
        ),
      ),
    );
  }
}

class _ReportsEmeraldHero extends StatelessWidget {
  const _ReportsEmeraldHero({
    required this.title,
    required this.period,
    required this.onPeriodChanged,
    this.summary,
  });

  final String title;
  final ReportPeriod period;
  final WasteReductionSummary? summary;
  final ValueChanged<ReportPeriod> onPeriodChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sweep = context.sweep;
    final cs = context.colors;
    final canPop = Navigator.of(context).canPop();

    return DecoratedBox(
      decoration: BoxDecoration(color: sweep.heroSurface),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                Gap.lg,
                Gap.sm,
                Gap.lg,
                Gap.lg,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final selector = Material(
                        color: sweep.heroSurfaceElevated,
                        borderRadius: BorderRadius.circular(Radii.pill),
                        child: PeriodSelector(
                          value: period,
                          foregroundColor: sweep.onHeroSurface,
                          onChanged: onPeriodChanged,
                        ),
                      );
                      final stacked =
                          constraints.maxWidth < 320 ||
                          MediaQuery.textScalerOf(context).scale(16) > 18;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              if (canPop)
                                IconButton(
                                  tooltip: MaterialLocalizations.of(
                                    context,
                                  ).backButtonTooltip,
                                  onPressed: () =>
                                      Navigator.of(context).maybePop(),
                                  icon: ExcludeSemantics(
                                    child: Icon(
                                      AppIcons.arrowLeft,
                                      color: sweep.onHeroSurface,
                                    ),
                                  ),
                                ),
                              Expanded(
                                child: Text(
                                  title,
                                  style: context.text.titleLarge?.copyWith(
                                    color: sweep.onHeroSurface,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              if (!stacked) selector,
                            ],
                          ),
                          if (stacked) ...[Gap.gapXs, selector],
                        ],
                      );
                    },
                  ),
                  if (summary != null) ...[
                    Gap.gapMd,
                    Row(
                      children: [
                        Icon(AppIcons.leaf, size: 15, color: sweep.onHeroMuted),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            l10n.reportsHeroPeriod(summary!.periodLabel),
                            style: context.text.labelMedium?.copyWith(
                              color: sweep.onHeroMuted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    AnimatedCounter(
                      value: summary!.wasteAvoidedKg,
                      formatter: formatSavedMass,
                      style: context.text.displayMedium?.copyWith(
                        color: sweep.onHeroSurface,
                        fontWeight: FontWeight.w800,
                        height: 1.05,
                      ),
                    ),
                    const SizedBox(height: Gap.xs),
                  ],
                ],
              ),
            ),
          ),
          Container(
            height: 20,
            decoration: BoxDecoration(
              color: cs.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(26),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportSectionCard extends StatelessWidget {
  const _ReportSectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TactileCard(
      color: context.colors.surfaceContainerLowest,
      borderColor: context.sweep.hairline,
      boxShadow: Shadows.e1,
      padding: const EdgeInsets.all(Gap.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.toUpperCase(),
            style: context.text.labelSmall?.copyWith(
              letterSpacing: 0.7,
              fontWeight: FontWeight.w800,
              color: context.sweep.textTertiary,
            ),
          ),
          Gap.gapSm,
          child,
        ],
      ),
    );
  }
}

class _KitchenStory extends StatelessWidget {
  const _KitchenStory({required this.summary, required this.period});
  final WasteReductionSummary summary;
  final ReportPeriod period;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final top = summary.byCategory
        .where((item) => item.count > 0)
        .fold<WasteReductionCategory?>(
          null,
          (best, item) => best == null || item.count > best.count ? item : best,
        );
    if (summary.dishesCooked == 0 && top == null) {
      return const SizedBox.shrink();
    }
    return _ReportSectionCard(
      title: period == ReportPeriod.week
          ? l10n.weekHighlights
          : l10n.monthHighlights,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (summary.dishesCooked > 0)
            Text(
              '${l10n.cookedCount} · ${summary.dishesCooked}',
              style: context.text.titleMedium,
            ),
          if (summary.isEmpty) ...[
            Gap.gapSm,
            Text(l10n.noSavedWeight),
          ] else if (top != null) ...[
            Gap.gapSm,
            Text(l10n.mostSavedIngredient, style: context.text.bodyMedium),
            Text(
              '${top.category} · ${formatSavedMass(top.count / 1000)}',
              style: context.text.titleMedium?.copyWith(
                color: context.colors.primary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
