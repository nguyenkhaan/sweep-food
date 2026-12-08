import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/app/theme/home_theme.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/widgets/async_value_widget.dart';
import 'package:sweepfood/core/widgets/emerald_split_header.dart';
import 'package:sweepfood/core/widgets/empty_state.dart';
import 'package:sweepfood/core/widgets/loading_skeleton.dart';
import 'package:sweepfood/features/home/presentation/controllers/home_controller.dart';
import 'package:sweepfood/features/home/presentation/widgets/setup_reminder.dart';
import 'package:sweepfood/features/home/presentation/widgets/food_rescue_impact_card.dart';
import 'package:sweepfood/features/home/presentation/widgets/home_header_bar.dart';
import 'package:sweepfood/features/home/presentation/widgets/near_expiry_alert_strip.dart';
import 'package:sweepfood/features/home/presentation/widgets/pantry_health_card.dart';
import 'package:sweepfood/features/home/presentation/widgets/upcoming_meal_spotlight_card.dart';
import 'package:sweepfood/features/home/presentation/widgets/weekly_plan_progress_card.dart';
import 'package:sweepfood/features/ingest/presentation/screens/add_entry_chooser_sheet.dart';
import 'package:sweepfood/features/notifications/presentation/controllers/notifications_controller.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/safety_action_guard.dart';

/// H-01 — Home Personal Kitchen Pulse (Wave 2, Compact Emerald Header).
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final homeAsync = ref.watch(homeDashboardProvider);
    final safetyAllowed = ref.watch(safetyActionsAllowedProvider);
    final unread = ref.watch(unreadNotificationCountProvider);

    return EmeraldSystemOverlay(
      child: Scaffold(
        backgroundColor: context.homeCanvas,
        body: RefreshIndicator(
          color: context.sweep.ctaWarm,
          onRefresh: () => ref.refresh(homeDashboardProvider.future),
          child: AsyncValueWidget<HomeDashboardData>(
            value: homeAsync,
            onRetry: () => ref.invalidate(homeDashboardProvider),
            loading: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                HomeHeaderBar(
                  unread: unread,
                  onQuickAdd: () => showAddEntryChooser(context),
                  onNotifications: () => context.push(Routes.notifications),
                ),
                const Expanded(
                  child: DelayedSkeleton(child: HomeDashboardSkeleton()),
                ),
              ],
            ),
            data: (data) => _HomePulseBody(
              data: data,
              unread: unread,
              safetyAllowed:
                  safetyAllowed && !homeAsync.isLoading && !homeAsync.hasError,
            ),
          ),
        ),
      ),
    );
  }
}

class _HomePulseBody extends StatelessWidget {
  const _HomePulseBody({
    required this.data,
    required this.unread,
    required this.safetyAllowed,
  });

  final HomeDashboardData data;
  final int unread;
  final bool safetyAllowed;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    if (data.isEmpty) {
      return CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: HomeHeaderBar(
              totalItems: 0,
              unread: unread,
              onQuickAdd: () => showAddEntryChooser(context),
              onNotifications: () => context.push(Routes.notifications),
            ),
          ),
          const SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: Gap.md),
            sliver: SliverToBoxAdapter(child: SetupReminder()),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.md, Gap.lg, Gap.xxl),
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
          if (data.weeklyPlan?.entries.isNotEmpty == true && safetyAllowed)
            SliverPadding(
              padding: Insets.card,
              sliver: SliverToBoxAdapter(
                child: UpcomingMealSpotlightCard(
                  weeklyPlan: data.weeklyPlan,
                  suggestions: data.suggestions,
                  dishes: data.plannedDishes,
                  readyPercentByPortion: data.readyPercentByPortion,
                ),
              ),
            ),
          if ((data.rescueSummary?.wasteAvoidedKg ?? 0) > 0)
            SliverPadding(
              padding: Insets.card,
              sliver: SliverToBoxAdapter(
                child: FoodRescueImpactCard(summary: data.rescueSummary),
              ),
            ),
        ],
      );
    }

    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: HomeHeaderBar(
            totalItems: data.ingredientCount,
            unread: unread,
            onQuickAdd: () => showAddEntryChooser(context),
            onNotifications: () => context.push(Routes.notifications),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(Gap.md, Gap.xs, Gap.md, 96),
          sliver: SliverList.list(
            children: [
              if (data.nearExpiryItems.isNotEmpty) ...[
                NearExpiryAlertStrip(
                  items: data.nearExpiryItems,
                  onRescueTap: () =>
                      context.go('${Routes.suggestions}?filter=nearExpiry'),
                ),
                Gap.gapSm,
              ],
              const SetupReminder(),
              UpcomingMealSpotlightCard(
                weeklyPlan: safetyAllowed ? data.weeklyPlan : null,
                suggestions: safetyAllowed ? data.suggestions : const [],
                dishes: safetyAllowed ? data.plannedDishes : const {},
                readyPercentByPortion: data.readyPercentByPortion,
              ),
              Gap.gapSm,
              PantryHealthCard(
                counts: data.health,
                readyCount: safetyAllowed ? data.readyCount : null,
              ),
              Gap.gapSm,
              FoodRescueImpactCard(summary: data.rescueSummary),
              if (data.weeklyPlan != null) ...[
                Gap.gapSm,
                WeeklyPlanProgressCard(weeklyPlan: data.weeklyPlan),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
