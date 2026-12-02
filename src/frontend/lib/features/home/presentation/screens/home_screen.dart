import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/widgets/async_value_widget.dart';
import 'package:sweepfood/core/widgets/emerald_split_header.dart';
import 'package:sweepfood/core/widgets/empty_state.dart';
import 'package:sweepfood/core/widgets/loading_skeleton.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/features/home/presentation/controllers/home_controller.dart';
import 'package:sweepfood/features/home/presentation/widgets/food_rescue_impact_card.dart';
import 'package:sweepfood/features/home/presentation/widgets/home_header_bar.dart';
import 'package:sweepfood/features/home/presentation/widgets/near_expiry_alert_strip.dart';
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
    final userName = ref
        .watch(sessionControllerProvider)
        .asData
        ?.value
        ?.user
        .name;
    final cs = context.colors;

    return EmeraldSystemOverlay(
      child: Scaffold(
        backgroundColor: cs.surface,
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
                  userName: userName,
                  unread: unread,
                  onQuickAdd: () => showAddEntryChooser(context),
                  onNotifications: () => context.push(Routes.notifications),
                ),
                const Expanded(
                  child: DelayedSkeleton(child: HomeDashboardSkeleton()),
                ),
              ],
            ),
            data: (data) =>
                _HomePulseBody(data: data, userName: userName, unread: unread, safetyAllowed: safetyAllowed && !homeAsync.isLoading && !homeAsync.hasError),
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
    this.userName,
  });

  final HomeDashboardData data;
  final int unread;
  final bool safetyAllowed;
  final String? userName;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    if (data.isEmpty) {
      return CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: HomeHeaderBar(
              userName: userName,
              unread: unread,
              onQuickAdd: () => showAddEntryChooser(context),
              onNotifications: () => context.push(Routes.notifications),
            ),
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
        ],
      );
    }

    final fallbackSuggestion =
        safetyAllowed && data.suggestions.isNotEmpty ? data.suggestions.first : null;

    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: HomeHeaderBar(
            userName: userName,
            unread: unread,
            onQuickAdd: () => showAddEntryChooser(context),
            onNotifications: () => context.push(Routes.notifications),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.xs, Gap.lg, 96),
          sliver: SliverList.list(
            children: [
              if (data.nearExpiryItems.isNotEmpty) ...[
                NearExpiryAlertStrip(
                  items: data.nearExpiryItems,
                  onRescueTap: () => context.go(Routes.suggestions),
                ),
                const SizedBox(height: Gap.md),
              ],
              UpcomingMealSpotlightCard(
                weeklyPlan: safetyAllowed ? data.weeklyPlan : null,
                fallbackSuggestion: fallbackSuggestion,
              ),
              const SizedBox(height: Gap.md),
              WeeklyPlanProgressCard(weeklyPlan: data.weeklyPlan),
              const SizedBox(height: Gap.md),
              FoodRescueImpactCard(summary: data.rescueSummary),
            ],
          ),
        ),
      ],
    );
  }
}
