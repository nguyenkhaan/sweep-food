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
import 'package:sweepfood/core/widgets/app_snackbar.dart';
import 'package:sweepfood/core/widgets/async_value_widget.dart';
import 'package:sweepfood/core/widgets/empty_state.dart';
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
import 'package:sweepfood/features/meal_plan/presentation/controllers/meal_slot_times_controller.dart';
import 'package:sweepfood/features/meal_plan/presentation/widgets/dish_picker_sheet.dart';
import 'package:sweepfood/features/notifications/presentation/controllers/notifications_controller.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_health.dart';
import 'package:sweepfood/features/pantry/presentation/controllers/pantry_list_controller.dart';
import 'package:sweepfood/features/pantry/presentation/widgets/pantry_item_tile.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/personalization_controller.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/safety_action_guard.dart';
import 'package:sweepfood/features/suggestions/domain/entities/dish_suggestion.dart';
import 'package:sweepfood/features/suggestions/presentation/controllers/suggestion_list_controller.dart';
import 'package:sweepfood/l10n/app_localizations.dart';

/// H-01 — Home kitchen hub.
///
/// The single screen carrying SweepFood's deep-emerald signature header,
/// paired with flat Material 3 cards, real filter shortcuts, in-place meal
/// replacement, and unified Pantry cards for near-expiry rescue.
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
          color: cs.primary,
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
    final expiredCount = data.health[PantryHealth.expired] ?? 0;
    final hasExpired = expiredCount > 0;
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
            onPantryTap: () => context.go(Routes.pantry),
            onNearTap: () => context.go('${Routes.pantry}?health=soon'),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.xs, Gap.lg, 96),
          sliver: SliverList.list(
            children: [
              const SetupReminder(),
              if (hasExpired) ...[
                _ExpiredWarningBanner(
                  label: l10n.homeCheckExpired,
                  count: expiredCount,
                  onTap: () => context.go('${Routes.pantry}?health=expired'),
                ),
                Gap.gapMd,
              ],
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
              // Compact 2-action quick dock (Meal Plan lives cleanly on Spotlight above).
              Material(
                color: cs.surfaceContainerLowest,
                shape: RoundedRectangleBorder(
                  borderRadius: Radii.brLg,
                  side: BorderSide(color: sweep.hairline),
                ),
                clipBehavior: Clip.antiAlias,
                child: Row(
                  children: [
                    Expanded(
                      child: _QuickDockTile(
                        icon: AppIcons.scan,
                        iconBg: sweep.culinaryAccentBg,
                        iconFg: sweep.culinaryAccent,
                        label: l10n.homeQuickAdd,
                        sublabel: isVi ? 'Quét · Gõ' : 'Scan · Type',
                        onTap: () => showAddEntryChooser(context),
                      ),
                    ),
                    Container(width: 1, height: 40, color: sweep.hairline),
                    Expanded(
                      child: _QuickDockTile(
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

              Gap.gapLg,

              SectionHeader(
                title: l10n.homeUseSoon,
                actionLabel: l10n.navPantry,
                onAction: () => context.go(
                  nearCount > 0
                      ? '${Routes.pantry}?health=soon'
                      : Routes.pantry,
                ),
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
                    child: PantryItemTile(
                      item: item,
                      onTap: () =>
                          context.push('${Routes.pantry}/item/${item.id}'),
                    ),
                  ),
                if (safetyAllowed)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      onPressed: () =>
                          context.go('${Routes.suggestions}?filter=nearExpiry'),
                      icon: const Icon(AppIcons.arrowRight, size: 18),
                      label: Text(l10n.rescueAction),
                    ),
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
        const AppLogo(size: 28),
        const SizedBox(width: Gap.xs + 2),
        Expanded(
          child: Text(
            'SweepFood',
            maxLines: 1,
            style: context.text.titleMedium?.copyWith(
              color: sweep.onHeroSurface,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
            ),
          ),
        ),
      ],
    ),
    actions: [
      Padding(
        padding: const EdgeInsets.only(right: Gap.md),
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
          padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.xs, Gap.md, Gap.xs),
          child: Row(
            children: [
              const AppLogo(size: 28),
              const SizedBox(width: Gap.xs + 2),
              Expanded(
                child: Text(
                  'SweepFood',
                  maxLines: 1,
                  style: context.text.titleMedium?.copyWith(
                    color: sweep.onHeroSurface,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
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

/// Slim deep-emerald Home signature hero with meal-time aware kitchen copy
/// synced to the user's configured Sáng/Trưa/Tối/Ăn vặt schedule.
class _HomeEmeraldHeroBody extends ConsumerWidget {
  const _HomeEmeraldHeroBody({
    this.userName,
    this.pantryCount,
    this.nearCount,
    this.onPantryTap,
    this.onNearTap,
  });

  final String? userName;
  final int? pantryCount;
  final int? nearCount;
  final VoidCallback? onPantryTap;
  final VoidCallback? onNearTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final sweep = context.sweep;
    final cs = context.colors;
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final slotTimes = ref.watch(mealSlotTimesProvider);
    final now = DateTime.now();

    final baseGreeting = _greeting(l10n, now.hour);
    final trimmedName = userName?.trim() ?? '';
    final mealTag = _mealTagForNow(now: now, slotTimes: slotTimes, isVi: isVi);
    final greetingBase = trimmedName.isEmpty
        ? baseGreeting
        : '$baseGreeting, $trimmedName';
    final greetingLine =
        mealTag == null ? greetingBase : '$greetingBase · $mealTag';

    return DecoratedBox(
      decoration: BoxDecoration(color: sweep.heroSurface),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  greetingLine,
                  style: context.text.bodySmall?.copyWith(
                    color: sweep.onHeroMuted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.homeWhatToEat,
                  style: context.text.headlineSmall?.copyWith(
                    color: sweep.onHeroSurface,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (pantryCount != null) ...[
                  const SizedBox(height: Gap.sm),
                  Wrap(
                    spacing: Gap.xs,
                    runSpacing: Gap.xs,
                    children: [
                      _HeroStatusPill(
                        icon: AppIcons.pantry,
                        label: '$pantryCount ${l10n.homeInStock}',
                        onTap: onPantryTap,
                      ),
                      if ((nearCount ?? 0) > 0)
                        _HeroStatusPill(
                          icon: AppIcons.clock,
                          label: '$nearCount ${l10n.homeSoon}',
                          emphasize: true,
                          onTap: onNearTap,
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          Container(
            height: 16,
            decoration: BoxDecoration(
              color: cs.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(Radii.lg),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String? _mealTagForNow({
    required DateTime now,
    required Map<MealSlot, TimeOfDay?> slotTimes,
    required bool isVi,
  }) {
    final nowMin = now.hour * 60 + now.minute;
    int toMin(MealSlot s, int fallbackMin) {
      final t = slotTimes[s];
      return t == null ? fallbackMin : t.hour * 60 + t.minute;
    }

    final breakfast = toMin(MealSlot.breakfast, 7 * 60);
    final lunch = toMin(MealSlot.lunch, 12 * 60);
    final snack = toMin(MealSlot.snack, 15 * 60 + 30);
    final dinner = toMin(MealSlot.dinner, 18 * 60 + 30);

    if (nowMin >= 5 * 60 && nowMin <= breakfast + 150) {
      return isVi ? 'Bữa sáng' : 'Breakfast time';
    }
    if (nowMin > breakfast + 150 && nowMin <= lunch + 120) {
      return isVi ? 'Bữa trưa' : 'Lunch time';
    }
    if (nowMin < dinner - 90 && (nowMin - snack).abs() <= 90) {
      return isVi ? 'Ăn vặt chiều' : 'Snack time';
    }
    if (nowMin >= dinner - 90 && nowMin <= dinner + 180) {
      return isVi ? 'Bữa tối' : 'Dinner time';
    }
    return null;
  }

  static String _greeting(AppL10n l10n, int hour) {
    if (hour < 11) return l10n.greetingMorning;
    if (hour < 14) return l10n.greetingNoon;
    if (hour < 18) return l10n.greetingAfternoon;
    return l10n.greetingEvening;
  }
}

class _HeroStatusPill extends StatelessWidget {
  const _HeroStatusPill({
    required this.icon,
    required this.label,
    this.emphasize = false,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final bool emphasize;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final sweep = context.sweep;
    return Material(
      color: emphasize ? sweep.ctaWarm : sweep.heroSurfaceElevated,
      borderRadius: BorderRadius.circular(Radii.pill),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap == null
            ? null
            : () {
                AppHaptics.selection();
                onTap!();
              },
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Gap.sm,
            vertical: Gap.xs,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeSemantics(
                child: Icon(
                  icon,
                  size: 14,
                  color: emphasize ? sweep.onCtaWarm : sweep.onHeroMuted,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: AppTypography.tabular(
                  context.text.labelMedium?.copyWith(
                    color: emphasize ? sweep.onCtaWarm : sweep.onHeroSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ExpiredWarningBanner extends StatelessWidget {
  const _ExpiredWarningBanner({
    required this.label,
    required this.count,
    required this.onTap,
  });

  final String label;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final exp = context.sweep.expired;
    return Material(
      color: exp.bg,
      shape: RoundedRectangleBorder(
        borderRadius: Radii.brLg,
        side: BorderSide(color: exp.fg.withValues(alpha: 0.25)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          AppHaptics.selection();
          onTap();
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: kMinTapTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Gap.md,
              vertical: Gap.sm,
            ),
            child: Row(
              children: [
                ExcludeSemantics(
                  child: Icon(AppIcons.warning, size: 18, color: exp.fg),
                ),
                const SizedBox(width: Gap.sm),
                Expanded(
                  child: Text(
                    '$label ($count)',
                    style: context.text.labelLarge?.copyWith(
                      color: exp.fg,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                ExcludeSemantics(
                  child: Icon(AppIcons.chevronRight, size: 18, color: exp.fg),
                ),
              ],
            ),
          ),
        ),
      ),
    );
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
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: Material(
          color: sweep.heroSurfaceElevated,
          shape: RoundedRectangleBorder(
            borderRadius: Radii.brMd,
            side: BorderSide(
              color: sweep.onHeroSurface.withValues(alpha: 0.14),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              AppHaptics.selection();
              onPressed();
            },
            child: SizedBox(
              width: kMinTapTarget,
              height: kMinTapTarget,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Icon(AppIcons.bell, size: 20, color: sweep.onHeroSurface),
                  if (unread > 0)
                    Positioned(
                      top: 11,
                      right: 11,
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
      ),
    );
  }
}

class _QuickDockTile extends StatelessWidget {
  const _QuickDockTile({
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
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Gap.sm + 2,
            vertical: Gap.sm,
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: Radii.brMd,
                ),
                child: ExcludeSemantics(
                  child: Icon(icon, size: 17, color: iconFg),
                ),
              ),
              const SizedBox(width: Gap.xs + 2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.labelLarge?.copyWith(
                        color: context.colors.onSurface,
                      ),
                    ),
                    Text(
                      sublabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.tabular(
                        context.text.bodySmall?.copyWith(
                          color: context.sweep.textSecondary,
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
    );
  }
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
        borderRadius: Radii.brLg,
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

class _Spotlight extends ConsumerWidget {
  const _Spotlight({
    this.meals = const [],
    this.suggestion,
    this.compact = false,
  });
  final List<MealPlanEntry> meals;
  final DishSuggestion? suggestion;
  final bool compact;

  Future<void> _replaceDish(
    BuildContext context,
    WidgetRef ref,
    MealPlanEntry entry,
  ) async {
    bool canReplace() =>
        ref.read(personalizationControllerProvider).mealPlan.allows(entry.date, entry.slot.wire) &&
        !mealSlotHasPassed(entry.date, entry.slot, now: ref.read(mealClockProvider)());
    if (!canReplace()) return;
    final pick = await DishPickerSheet.show(context, (
      day: entry.date, slot: entry.slot, replacingId: entry.id,
    ));
    if (pick == null || !context.mounted) return;
    if (!canReplace()) return;
    try {
      await ref
          .read(mealPlanControllerProvider.notifier)
          .assign(
            date: entry.date,
            slot: entry.slot,
            itemId: entry.id,
            dishId: pick.dishId,
            servings: pick.servings,
            dishName: pick.name,
            dishImageUrl: pick.imageUrl,
          );
    } catch (e) {
      if (context.mounted) {
        AppSnack.show(context, context.saveErrorMessage(e));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
                  aspectRatio: compact ? 1.85 : 2.1,
                  child: RecipeImage(
                    imageUrl: entry?.dishImageUrl ?? dish?.imageUrl,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(Gap.md - 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: compact
                            ? context.text.titleSmall
                            : context.text.titleLarge,
                        maxLines: compact ? 2 : null,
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
                  if (entry != null &&
                      entry.status == MealPlanItemStatus.planned &&
                      ref.watch(personalizationControllerProvider).mealPlan.allows(entry.date, entry.slot.wire) &&
                      !mealSlotHasPassed(entry.date, entry.slot, now: ref.watch(mealWindowProvider)))
                    TextButton(
                      onPressed: () => _replaceDish(context, ref, entry),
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
