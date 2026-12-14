import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/app/theme/app_typography.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/utils/formatters/quantity_format.dart';
import 'package:sweepfood/core/widgets/app_logo.dart';
import 'package:sweepfood/core/widgets/async_value_widget.dart';
import 'package:sweepfood/core/widgets/empty_state.dart';
import 'package:sweepfood/core/widgets/freshness_bar.dart';
import 'package:sweepfood/core/widgets/loading_skeleton.dart';
import 'package:sweepfood/core/widgets/recipe_image.dart';
import 'package:sweepfood/core/widgets/section_header.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/features/home/presentation/controllers/home_controller.dart';
import 'package:sweepfood/features/home/presentation/widgets/home_suggestions_feedback.dart';
import 'package:sweepfood/features/home/presentation/widgets/setup_reminder.dart';
import 'package:sweepfood/features/ingest/presentation/screens/add_entry_chooser_sheet.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_entry.dart';
import 'package:sweepfood/features/meal_plan/presentation/controllers/meal_clock.dart';
import 'package:sweepfood/features/meal_plan/presentation/controllers/meal_plan_controller.dart';
import 'package:sweepfood/features/notifications/presentation/controllers/notifications_controller.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_health.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item.dart';
import 'package:sweepfood/features/pantry/presentation/controllers/pantry_list_controller.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/safety_action_guard.dart';
import 'package:sweepfood/features/suggestions/domain/entities/dish_suggestion.dart';

import 'package:sweepfood/features/suggestions/presentation/controllers/suggestion_list_controller.dart';
import 'package:sweepfood/l10n/app_localizations.dart';
import 'package:sweepfood/shared/domain/expiry_status.dart';

/// H-01 — Home kitchen hub (Concept B · Format 1: Culinary Spotlight Home).
///
/// A scheduled meal takes precedence over recommendations.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final homeAsync = ref.watch(homeDashboardProvider);
    final unread = ref.watch(unreadNotificationCountProvider);
    final safetyAllowed =
        ref.watch(safetyActionsAllowedProvider) &&
        !homeAsync.isLoading &&
        !homeAsync.hasError;
    final userName = ref.watch(
      sessionControllerProvider.select(
        (value) => value.asData?.value?.user.name,
      ),
    );
    final cs = context.colors;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: cs.surfaceContainerLowest,
        systemNavigationBarIconBrightness:
            Theme.of(context).brightness == Brightness.dark
            ? Brightness.light
            : Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: cs.surface,
        body: RefreshIndicator(
          color: context.sweep.ctaWarm,
          onRefresh: () async {
            ref.invalidate(pantryListControllerProvider);
            ref.invalidate(mealPlanForWeekProvider);
            ref.invalidate(pantrySuggestionsProvider);
            try {
              final refresh = ref.refresh(homeDashboardProvider.future);
              await refresh;
            } catch (_) {
              // AsyncValueWidget displays the failed refresh and retry action.
            }
          },
          child: AsyncValueWidget<HomeDashboardData>(
            value: homeAsync,
            onRetry: () {
              ref.invalidate(pantryListControllerProvider);
              ref.invalidate(homeDashboardProvider);
            },
            loading: _HomeLoadingView(unread: unread, userName: userName),
            data: (data) => _HomeContent(
              data: data,
              userName: userName,
              unread: unread,
              safetyAllowed: safetyAllowed,
              onRetrySuggestions: () =>
                  ref.invalidate(pantrySuggestionsProvider),
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeLoadingView extends StatelessWidget {
  const _HomeLoadingView({required this.unread, this.userName});

  final int unread;
  final String? userName;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _HomeTopBarContainer(unread: unread),
        _HomeEmeraldHeroBody(userName: userName),
        const Expanded(child: DelayedSkeleton(child: HomeDashboardSkeleton())),
      ],
    );
  }
}

class _HomeContent extends ConsumerWidget {
  const _HomeContent({
    required this.data,
    required this.unread,
    required this.safetyAllowed,
    required this.onRetrySuggestions,
    this.userName,
  });

  final HomeDashboardData data;
  final int unread;
  final bool safetyAllowed;
  final VoidCallback onRetrySuggestions;
  final String? userName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final sweep = context.sweep;
    final cs = context.colors;

    final planned = safetyAllowed
        ? _nextMeal(ref.watch(todayMealPlanProvider), ref.watch(mealWindowProvider))
        : const <MealPlanEntry>[];
    if (data.isEmpty && planned.isEmpty) {
      return CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          _buildPinnedBrandSliver(context, unread: unread),
          SliverToBoxAdapter(child: _HomeEmeraldHeroBody(userName: userName)),
          const SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: Gap.lg),
            sliver: SliverToBoxAdapter(child: SetupReminder()),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.xs, Gap.lg, Gap.xxl),
            sliver: SliverToBoxAdapter(
              child: EmptyState(
                illustrationAsset: 'assets/illustrations/empty_pantry.svg',
                title: l10n.homeEmptyTitle,
                message: l10n.homeEmptyBody,
                actionLabel: l10n.homeAddFirst,
                onAction: () =>
                    context.push('${Routes.pantry}/${Routes.addIngredient}'),
              ),
            ),
          ),
        ],
      );
    }

    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final nearCount = data.nearExpiryItems.length;
    final hasExpired = data.health.containsKey(PantryHealth.expired);
    final suggestions = data.suggestions.when(
      data: (items) => items,
      loading: () => const <DishSuggestion>[],
      error: (_, _) => const <DishSuggestion>[],
    );
    final visibleSuggestions = safetyAllowed
        ? suggestions
        : const <DishSuggestion>[];
    final firstSuggestion = planned.isEmpty
        ? visibleSuggestions.firstOrNull
        : null;
    final moreSuggestions = visibleSuggestions
        .where(
          (s) =>
              s != firstSuggestion &&
              !planned.any((entry) => entry.dishId == s.id),
        )
        .toList();
    final wasteLabel = data.rescueSummary == null
        ? '—'
        : formatSavedMass(data.rescueSummary!.wasteAvoidedKg);

    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        _buildPinnedBrandSliver(context, unread: unread),
        SliverToBoxAdapter(
          child: _HomeEmeraldHeroBody(
            userName: userName,
            pantryCount: data.ingredientCount,
            nearCount: nearCount,
            suggestionCount: safetyAllowed && data.suggestions.hasValue
                ? visibleSuggestions.length
                : null,
            onPantryTap: () => context.go(Routes.pantry),
            onSuggestionsTap: () => context.go(Routes.suggestions),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, 96),
          sliver: SliverList.list(
            children: [
              const SetupReminder(),
              if (hasExpired)
                TextButton.icon(
                  onPressed: () =>
                      context.go('${Routes.pantry}?health=expired'),
                  icon: const ExcludeSemantics(child: Icon(AppIcons.info)),
                  label: Text(l10n.homeCheckExpired),
                ),
              if (safetyAllowed) ...[
                SectionHeader(
                  title: planned.isEmpty
                      ? l10n.suggestionsTitle
                      : '${l10n.planTodayLabel} · ${planned.first.slot.label(l10n)}',
                  actionLabel: planned.isEmpty
                      ? l10n.seeAll
                      : l10n.homeFullWeekScheduleCta,
                  onAction: () {
                    if (planned.isEmpty) {
                      context.go(Routes.suggestions);
                    } else {
                      context.push(Routes.mealPlan);
                    }
                  },
                ),
                Gap.gapXs,
                if (planned.isNotEmpty)
                  _Spotlight(meals: planned)
                else if (firstSuggestion != null)
                  _Spotlight(suggestion: firstSuggestion)
                else
                  HomeSuggestionsFeedback(
                    value: data.suggestions,
                    onRetry: onRetrySuggestions,
                    onViewSuggestions: () => context.go(Routes.suggestions),
                  ),
                Gap.gapMd,
              ],
              // 2. 3-Button Compact Quick Action Dock
              Material(
                color: cs.surfaceContainerLowest,
                shape: RoundedRectangleBorder(
                  borderRadius: Radii.brLg,
                  side: BorderSide(color: sweep.hairline),
                ),
                clipBehavior: Clip.antiAlias,
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _QuickDockButton(
                          icon: AppIcons.scan,
                          iconBg: sweep.culinaryAccentBg,
                          iconFg: sweep.ctaWarm,
                          label: l10n.homeQuickAdd,
                          sublabel: isVi ? 'Quét · Nói' : 'Scan · Voice',
                          onTap: () => showAddEntryChooser(context),
                        ),
                      ),
                      VerticalDivider(
                        width: 1,
                        indent: Gap.sm,
                        endIndent: Gap.sm,
                        color: sweep.hairline,
                      ),
                      Expanded(
                        child: _QuickDockButton(
                          icon: AppIcons.calendar,
                          iconBg: cs.primaryContainer,
                          iconFg: cs.primary,
                          label: isVi ? 'Thực đơn' : 'Meal plan',
                          sublabel: isVi ? 'Lên lịch ăn' : 'Schedule',
                          onTap: () => context.push(Routes.mealPlan),
                        ),
                      ),
                      VerticalDivider(
                        width: 1,
                        indent: Gap.sm,
                        endIndent: Gap.sm,
                        color: sweep.hairline,
                      ),
                      Expanded(
                        child: _QuickDockButton(
                          icon: AppIcons.leaf,
                          iconBg: sweep.successBg,
                          iconFg: sweep.successFg,
                          label: isVi ? 'Tiết kiệm' : 'Saved',
                          sublabel: wasteLabel,
                          onTap: () => context.push(Routes.reports),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              Gap.gapLg,

              SectionHeader(
                title: l10n.homeUseSoon,
                actionLabel: l10n.navPantry,
                onAction: () => context.go(Routes.pantry),
              ),
              Gap.gapXs,
              if (nearCount == 0 && !hasExpired)
                const _AllFreshBanner()
              else if (nearCount == 0)
                Text(l10n.noUrgentStock)
              else ...[
                for (final item in data.nearExpiryItems.take(3))
                  Padding(
                    padding: const EdgeInsets.only(bottom: Gap.xs),
                    child: _HomePantryTicket(item: item),
                  ),
                if (safetyAllowed)
                  TextButton.icon(
                    onPressed: () =>
                        context.go('${Routes.suggestions}?filter=nearExpiry'),
                    icon: const Icon(AppIcons.arrowRight, size: 18),
                    label: Text(l10n.rescueAction),
                  ),
              ],
              if (moreSuggestions.isNotEmpty) ...[
                Gap.gapMd,
                SectionHeader(
                  title: l10n.homeBrowse,
                  actionLabel: l10n.seeAll,
                  onAction: () => context.go(Routes.suggestions),
                ),
                Gap.gapXs,
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final item in moreSuggestions)
                        Padding(
                          padding: const EdgeInsets.only(right: Gap.sm),
                          child: SizedBox(
                            width:
                                MediaQuery.sizeOf(
                                  context,
                                ).width.clamp(260, 480) *
                                .6,
                            child: _Spotlight(suggestion: item, compact: true),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

SliverAppBar _buildPinnedBrandSliver(
  BuildContext context, {
  required int unread,
}) {
  final sweep = context.sweep;
  final l10n = context.l10n;
  return SliverAppBar(
    pinned: true,
    automaticallyImplyLeading: false,
    backgroundColor: sweep.heroSurface,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    scrolledUnderElevation: 0,
    toolbarHeight: 56,
    titleSpacing: Gap.lg,
    title: Row(
      children: [
        const AppLogo(size: 30),
        const SizedBox(width: Gap.xs + 2),
        Expanded(
          child: Text(
            'SweepFood',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.text.titleMedium?.copyWith(
              color: sweep.onHeroSurface,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
        ),
      ],
    ),
    actions: [
      Padding(
        padding: const EdgeInsets.only(right: Gap.lg),
        child: _HeroNotificationButton(
          unread: unread,
          tooltip: l10n.notifTitle,
          onPressed: () => context.push(Routes.notifications),
        ),
      ),
    ],
  );
}

class _HomeTopBarContainer extends StatelessWidget {
  const _HomeTopBarContainer({required this.unread});

  final int unread;

  @override
  Widget build(BuildContext context) {
    final sweep = context.sweep;
    final l10n = context.l10n;
    return ColoredBox(
      color: sweep.heroSurface,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.xs, Gap.lg, Gap.xs),
          child: Row(
            children: [
              const AppLogo(size: 30),
              const SizedBox(width: Gap.xs + 2),
              Expanded(
                child: Text(
                  'SweepFood',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.titleMedium?.copyWith(
                    color: sweep.onHeroSurface,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              _HeroNotificationButton(
                unread: unread,
                tooltip: l10n.notifTitle,
                onPressed: () => context.push(Routes.notifications),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact deep-emerald Concept B hero body: greeting, headline, optional
/// 3-pill KPI strip, and rising 26dp rounded sheet transition.
class _HomeEmeraldHeroBody extends StatelessWidget {
  const _HomeEmeraldHeroBody({
    this.userName,
    this.pantryCount,
    this.nearCount,
    this.suggestionCount,
    this.onPantryTap,
    this.onSuggestionsTap,
  });

  final String? userName;
  final int? pantryCount;
  final int? nearCount;
  final int? suggestionCount;
  final VoidCallback? onPantryTap;
  final VoidCallback? onSuggestionsTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sweep = context.sweep;
    final cs = context.colors;

    final baseGreeting = _greeting(l10n, DateTime.now().hour);
    final trimmedName = userName?.trim() ?? '';
    final greetingLine = trimmedName.isEmpty
        ? baseGreeting
        : '$baseGreeting, $trimmedName';

    return DecoratedBox(
      decoration: BoxDecoration(color: sweep.heroSurface),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.lg, 2, Gap.lg, Gap.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  greetingLine,
                  style: context.text.labelLarge?.copyWith(
                    color: sweep.onHeroMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.homeWhatToEat,
                  style: context.text.headlineMedium?.copyWith(
                    color: sweep.onHeroSurface,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (pantryCount != null) ...[
                  Gap.gapMd,
                  Material(
                    color: sweep.heroSurfaceElevated,
                    borderRadius: Radii.brMd,
                    clipBehavior: Clip.antiAlias,
                    child: IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final (value, label, tap) in [
                            ('$pantryCount', l10n.homeInStock, onPantryTap),
                            ('${nearCount ?? 0}', l10n.homeSoon, onPantryTap),
                            (
                              suggestionCount?.toString() ?? '—',
                              l10n.homePicks,
                              onSuggestionsTap,
                            ),
                          ]) ...[
                            if (label != l10n.homeInStock)
                              VerticalDivider(
                                width: 1,
                                indent: Gap.sm,
                                endIndent: Gap.sm,
                                color: sweep.onHeroSurface.withValues(
                                  alpha: .22,
                                ),
                              ),
                            Expanded(
                              child: InkWell(
                                onTap: tap,
                                child: Container(
                                  alignment: Alignment.center,
                                  constraints: const BoxConstraints(
                                    minHeight: 48,
                                  ),
                                  padding: const EdgeInsets.all(Gap.xxs),
                                  child: Text.rich(
                                    TextSpan(
                                      style: context.text.bodySmall?.copyWith(
                                        color: sweep.onHeroMuted,
                                      ),
                                      children: [
                                        TextSpan(
                                          text: '$value ',
                                          style: context.text.titleMedium
                                              ?.copyWith(
                                                color: sweep.onHeroSurface,
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                        TextSpan(text: label),
                                      ],
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ],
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

  static String _greeting(AppL10n l10n, int hour) {
    if (hour < 11) return l10n.greetingMorning;
    if (hour < 14) return l10n.greetingNoon;
    if (hour < 18) return l10n.greetingAfternoon;
    return l10n.greetingEvening;
  }
}

class _HeroNotificationButton extends StatelessWidget {
  const _HeroNotificationButton({
    required this.unread,
    required this.tooltip,
    required this.onPressed,
  });

  final int unread;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final sweep = context.sweep;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: sweep.heroSurfaceElevated,
        shape: RoundedRectangleBorder(
          borderRadius: Radii.brMd,
          side: BorderSide(color: sweep.onHeroSurface.withValues(alpha: 0.14)),
        ),
        child: InkWell(
          borderRadius: Radii.brMd,
          onTap: () {
            AppHaptics.selection();
            onPressed();
          },
          child: SizedBox(
            width: 44,
            height: 44,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(AppIcons.bell, size: 20, color: sweep.onHeroSurface),
                if (unread > 0)
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: sweep.ctaWarm,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: sweep.heroSurfaceElevated,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickDockButton extends StatelessWidget {
  const _QuickDockButton({
    required this.icon,
    required this.iconBg,
    required this.iconFg,
    required this.label,
    required this.sublabel,
    required this.onTap,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconFg;
  final String label;
  final String sublabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        AppHaptics.selection();
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Gap.xxs,
          vertical: Gap.sm,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: Radii.brMd,
              ),
              child: Icon(icon, size: 18, color: iconFg),
            ),
            const SizedBox(height: 7),
            Text(
              label,
              textAlign: TextAlign.center,
              style: context.text.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: context.colors.onSurface,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              sublabel,
              textAlign: TextAlign.center,
              style: context.text.labelSmall?.copyWith(
                letterSpacing: 0,
                color: context.sweep.textTertiary,
                fontSize: 10.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact Pantry Ticket for the Home "Cần dùng sớm" list — matches
/// PantryItemCard Format 1 (urgency stripe, category icon, freshness bar,
/// dashed divider + countdown stub).
class _HomePantryTicket extends StatelessWidget {
  const _HomePantryTicket({required this.item});

  final PantryItem item;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sweep = context.sweep;
    final cs = context.colors;
    final level = Expiry.levelFromDays(item.daysUntilExpiry);
    final expColors = sweep.expiry(level);
    final catColors = sweep.categoryForLabel(
      item.category,
      fallbackName: item.name,
    );

    final (stubMain, stubSub) = _countdownStub(item.daysUntilExpiry);

    return Material(
      color: cs.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: Radii.brXl,
        side: BorderSide(color: sweep.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          AppHaptics.selection();
          context.push('${Routes.pantry}/item/${item.id}');
        },
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 4.5, color: expColors.fg),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Gap.sm + 4,
                    Gap.sm + 2,
                    Gap.sm + 2,
                    Gap.sm + 2,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: catColors.bg,
                          borderRadius: Radii.brMd,
                        ),
                        child: Icon(
                          AppIcons.forCategory(
                            item.category,
                            fallbackName: item.name,
                          ),
                          size: 19,
                          color: catColors.fg,
                        ),
                      ),
                      const SizedBox(width: Gap.sm + 2),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              item.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${item.quantityLabel} · ${item.storageTier.shortLabel(l10n)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.bodySmall?.copyWith(
                                color: sweep.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            FreshnessBar(
                              daysUntilExpiry: item.daysUntilExpiry,
                              referenceDays: item.referenceShelfLifeDays,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              CustomPaint(
                painter: _DashedVerticalPainter(color: sweep.hairline),
                child: const SizedBox(width: 1),
              ),
              Container(
                width: 82,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                color: expColors.bg.withValues(alpha: 0.45),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      stubMain,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: AppTypography.tabular(
                        context.text.labelLarge?.copyWith(
                          color: expColors.fg,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      stubSub,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: context.text.labelSmall?.copyWith(
                        letterSpacing: 0,
                        color: expColors.fg.withValues(alpha: 0.85),
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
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

  static (String, String) _countdownStub(int? days) {
    if (days == null) return ('—', 'Chưa rõ');
    if (days < 0) return ('Quá hạn', '${days.abs()} ngày');
    if (days == 0) return ('Hôm nay', 'Dùng ngay');
    return ('$days ngày', 'Còn lại');
  }
}

class _DashedVerticalPainter extends CustomPainter {
  const _DashedVerticalPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2;
    const dash = 4.0;
    const gap = 3.0;
    var y = 6.0;
    while (y < size.height - 6) {
      canvas.drawLine(
        Offset(0, y),
        Offset(0, (y + dash).clamp(0, size.height - 6)),
        paint,
      );
      y += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedVerticalPainter old) =>
      old.color != color;
}

class _AllFreshBanner extends StatelessWidget {
  const _AllFreshBanner();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sweep = context.sweep;
    return Container(
      padding: const EdgeInsets.all(Gap.md),
      decoration: BoxDecoration(
        color: sweep.successBg,
        borderRadius: Radii.brXl,
        border: Border.all(color: sweep.successFg.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          ExcludeSemantics(
            child: SvgPicture.asset(
              'assets/illustrations/home_all_fresh.svg',
              width: 54,
              height: 54,
            ),
          ),
          const SizedBox(width: Gap.sm + 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.homeAllFreshTitle,
                  style: context.text.titleSmall?.copyWith(
                    color: sweep.successFg,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  l10n.homeNoNearExpiry,
                  style: context.text.bodySmall?.copyWith(
                    color: sweep.textSecondary,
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

List<MealPlanEntry> _nextMeal(AsyncValue<MealPlan> plan, DateTime now) {
  final week = plan.asData?.value;
  if (week == null) return const [];
  final today = vietnamMealDate(now);
  List<MealPlanEntry> lastCooked = const [];
  for (final slot in MealSlot.values) {
    final entries = week.entriesAt(today, slot)
        .where((e) => e.status != MealPlanItemStatus.skipped).toList();
    if (entries.isEmpty) continue;
    if (!mealSlotHasPassed(today, slot, now: now)) return entries;
    final cooked = entries.where((e) => e.status == MealPlanItemStatus.completed).toList();
    if (cooked.isNotEmpty) lastCooked = cooked;
  }
  return lastCooked;
}

class _Spotlight extends StatelessWidget {
  const _Spotlight({
    this.meals = const [],
    this.suggestion,
    this.compact = false,
  });
  final List<MealPlanEntry> meals;
  final DishSuggestion? suggestion;
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final entry = meals.firstOrNull;
    final dish = suggestion?.dish;
    final title = entry?.dishName ?? dish?.name ?? l.homeMealSelectedFallback;
    void openMeal(MealPlanEntry meal) => context.push(
      Uri(path: '${Routes.suggestions}/dish/${meal.dishId}',
          queryParameters: {'mealPlanItemId': meal.id}).toString(),
    );
    void open() {
      if (entry != null) {
        openMeal(entry);
      } else {
        context.push('${Routes.suggestions}/dish/${dish!.id}', extra: suggestion);
      }
    }
    return Material(
      color: context.colors.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: Radii.brLg,
        side: BorderSide(color: context.sweep.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: open,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AspectRatio(
                  aspectRatio: compact ? 1.85 : 2.2,
                  child: RecipeImage(
                    imageUrl: entry?.dishImageUrl ?? dish?.imageUrl,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(Gap.sm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: compact
                            ? context.text.titleSmall
                            : context.text.titleLarge,
                        maxLines: compact ? 2 : null,
                        overflow: compact ? TextOverflow.ellipsis : null,
                      ),
                      Gap.gapXxs,
                      Text(
                        entry != null
                            ? '${entry.servingsLabel(l)} · ${entry.status.label(l)}'
                            : dish!.shortMeta(l),
                        style: context.text.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (!compact) ...[
            for (final extra in meals.skip(1))
              ListTile(
                dense: true,
                title: Text(extra.dishName ?? l.homeMealSelectedFallback),
                subtitle: Text('${extra.servingsLabel(l)} · ${extra.status.label(l)}'),
                trailing: const Icon(AppIcons.chevronRight),
                onTap: () => openMeal(extra),
              ),
            Divider(height: 1, color: context.sweep.hairline),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Gap.sm,
                vertical: Gap.xs,
              ),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: Gap.xs,
                children: [
                  if (entry?.status == MealPlanItemStatus.planned)
                    TextButton(
                      onPressed: () => context.push(Routes.mealPlan),
                      child: Text(l.mealReplaceDish),
                    )
                  else if (entry == null && suggestion!.toBuyCount > 0)
                    TextButton(
                      onPressed: open,
                      child: Text(l.chipToBuy(suggestion!.toBuyCount)),
                    )
                  else if (entry == null)
                    TextButton(
                      onPressed: open,
                      child: Text(l.dishTabIngredients),
                    ),
                  FilledButton(onPressed: open, child: Text(l.homeRecipe)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
