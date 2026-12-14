import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:sweepfood/core/analytics/analytics_events.dart';
import 'package:sweepfood/core/analytics/analytics_provider.dart';
import 'package:sweepfood/core/utils/result.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/features/meal_plan/data/repositories/meal_plan_repository_impl.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_entry.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/safety_action_guard.dart';
import 'package:sweepfood/features/shopping_list/presentation/controllers/shopping_list_controller.dart';

part 'meal_plan_controller.g.dart';

/// The Monday of the week shown in M-01. `‹ / ›` step it by 7 days.
@riverpod
class MealPlanWeekStart extends _$MealPlanWeekStart {
  @override
  DateTime build() => MealPlan.weekStartOf(DateTime.now());

  void next() => state = state.add(const Duration(days: 7));
  void previous() => state = state.subtract(const Duration(days: 7));
  void thisWeek() => state = MealPlan.weekStartOf(DateTime.now());
}

/// M-01 weekly grid. Re-fetches when the week changes. Assigning an empty
/// cell creates a new `meal-plans/{id}/items` row; re-assigning a filled one
/// PATCHes the existing item instead (keeps its id/status); clearing DELETEs
/// it. Failures roll back by refetching from the server.
@riverpod
class MealPlanController extends _$MealPlanController {
  @override
  Future<MealPlan> build() async {
    final (isLoading, hasError, userId) = ref.watch(
      sessionControllerProvider.select(
        (s) => (s.isLoading, s.hasError, s.asData?.value?.user.id),
      ),
    );
    if (isLoading || hasError || userId == null) {
      throw StateError('Authentication required');
    }
    final weekStart = ref.watch(mealPlanWeekStartProvider);
    final res = await ref.watch(mealPlanRepositoryProvider).forWeek(weekStart);
    return res.valueOrThrow;
  }

  Future<void> assign({
    required DateTime date,
    required MealSlot slot,
    required String dishId,
    required double servings,
    String? itemId,
    String? dishName,
    String? dishImageUrl,
  }) async {
    if (!ref.read(safetyActionsAllowedProvider)) {
      throw StateError('Safety preferences are not confirmed');
    }
    final owner = ref.read(sessionControllerProvider).asData!.value!.user.id;
    final plan = state.asData?.value;
    if (plan == null) throw StateError('Meal plan is not available');
    final existing = itemId == null
        ? null
        : plan.entries.where((entry) => entry.id == itemId).firstOrNull;
    if (itemId != null && existing == null) {
      throw StateError('Meal plan item is no longer available');
    }
    if (existing != null && existing.status != MealPlanItemStatus.planned) {
      throw StateError('Only planned dishes may be replaced');
    }

    ref.read(analyticsProvider).log(AnalyticsEvents.mealPlanEntryAdded, {
      AnalyticsParams.dishId: dishId,
    });

    final repo = ref.read(mealPlanRepositoryProvider);
    final result = existing == null
        ? await repo.addEntry(
            weekStart: plan.weekStart,
            date: date,
            slot: slot,
            dishId: dishId,
            servings: servings,
            dishName: dishName,
            dishImageUrl: dishImageUrl,
          )
        : await repo.updateEntry(
            weekStart: plan.weekStart,
            itemId: existing.id,
            dishId: dishId,
            servings: servings,
            dishName: dishName,
            dishImageUrl: dishImageUrl,
          );
    result.valueOrThrow;
    if (!ref.mounted ||
        ref.read(sessionControllerProvider).asData?.value?.user.id != owner) {
      return;
    }

    if (ref.mounted) {
      ref.invalidate(shoppingListControllerProvider);
      ref.invalidateSelf();
    }
  }

  Future<void> changeSchedule(
    MealPlanEntry entry, {
    DateTime? date,
    MealSlot? slot,
    MealPlanItemStatus? status,
  }) async {
    if (entry.status == MealPlanItemStatus.completed) {
      throw StateError('Cooked dishes cannot change');
    }
    final plan = state.asData?.value;
    final owner = ref.read(sessionControllerProvider).asData?.value?.user.id;
    if (plan == null ||
        owner == null ||
        !ref.read(safetyActionsAllowedProvider)) {
      throw StateError('Meal plan is not available');
    }
    final result = await ref
        .read(mealPlanRepositoryProvider)
        .updateEntry(
          weekStart: plan.weekStart,
          itemId: entry.id,
          dishId: entry.dishId,
          servings: entry.servings,
          date: date,
          slot: slot,
          status: status,
        );
    result.valueOrThrow;
    if (ref.mounted &&
        ref.read(sessionControllerProvider).asData?.value?.user.id == owner) {
      ref.invalidate(shoppingListControllerProvider);
      ref.invalidateSelf();
    }
  }

  Future<void> clear(DateTime date, MealSlot slot, {String? itemId}) async {
    final owner = ref.read(sessionControllerProvider).asData?.value?.user.id;
    if (owner == null) throw StateError('Authentication required');
    final plan = state.asData?.value;
    if (plan == null) return;
    if (itemId == null && plan.entriesAt(date, slot).length > 1) {
      throw StateError('Choose the dish to remove');
    }
    final entry = itemId == null
        ? plan.entryAt(date, slot)
        : plan.entries.where((entry) => entry.id == itemId).firstOrNull;
    if (entry == null) return;

    final result = await ref
        .read(mealPlanRepositoryProvider)
        .removeEntry(weekStart: plan.weekStart, itemId: entry.id);
    result.valueOrThrow;
    if (!ref.mounted ||
        ref.read(sessionControllerProvider).asData?.value?.user.id != owner) {
      return;
    }
    if (ref.mounted) {
      ref.invalidate(shoppingListControllerProvider);
      ref.invalidateSelf();
    }
  }
}
