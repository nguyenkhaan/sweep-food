import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sweepfood/core/utils/result.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/features/meal_plan/data/repositories/meal_plan_proposal_repository.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_entry.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_proposal.dart';
import 'package:sweepfood/features/meal_plan/presentation/controllers/meal_clock.dart';
import 'package:sweepfood/features/meal_plan/presentation/controllers/meal_plan_controller.dart';
import 'package:sweepfood/features/personalization/domain/entities/personalization_enums.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/personalization_controller.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/safety_action_guard.dart';
import 'package:sweepfood/features/shopping_list/presentation/controllers/shopping_list_controller.dart';

typedef MealChoiceQuery = ({DateTime day, MealSlot slot, String? replacingId});

final mealChoicesProvider = FutureProvider.autoDispose.family<MealPlanProposal, MealChoiceQuery>((ref, query) async {
  final profile = ref.watch(personalizationControllerProvider);
  if (!ref.watch(safetyActionsAllowedProvider) || !profile.mealPlan.allows(query.day, query.slot.wire)) {
    throw StateError('Meal planning is unavailable');
  }
  final result = await ref.watch(mealPlanProposalRepositoryProvider).generate(
    query.day, profile.nutrition.householdSize, slots: [query.slot.wire],
    slotChoices: true, replacingItemId: query.replacingId,
  );
  return result.valueOrThrow;
});

final mealPlanProposalControllerProvider = AsyncNotifierProvider.autoDispose<
    MealPlanProposalController, MealPlanProposal?>(MealPlanProposalController.new);

class MealPlanProposalController extends AsyncNotifier<MealPlanProposal?> {
  int _generation = 0;

  @override
  Future<MealPlanProposal?> build() async {
    _generation++;
    ref.watch(safetyActionsAllowedProvider);
    ref.watch(sessionControllerProvider);
    return null;
  }

  Future<void> generate(DateTime weekStart, int servings) async {
    if (!ref.read(safetyActionsAllowedProvider)) return;
    final link = ref.keepAlive();
    try {
      await future;
      if (!ref.mounted) return;
      final generation = ++_generation;
      state = const AsyncLoading();
      final pers = ref.read(personalizationControllerProvider);
      final mp = pers.mealPlan;
      final result = await AsyncValue.guard(() async {
        List<DateTime>? plannedDates;
        if (mp.completed) {
          final firstDay = vietnamMealDate(ref.read(mealClockProvider)())
              .add(Duration(days: mp.schedule.startOffsetDays));
          plannedDates = [
            for (var i = 0; i < 7; i++)
              if (!weekStart.add(Duration(days: i)).isBefore(firstDay) &&
                  mp.schedule.effectiveApiSlots.any((slot) => mp.allows(weekStart.add(Duration(days: i)), slot)))
                weekStart.add(Duration(days: i)),
          ];
          if (plannedDates.isEmpty) {
            return const MealPlanProposal(status: 'NO_DATES', items: [], warnings: []);
          }
        }
        final response = await ref.read(mealPlanProposalRepositoryProvider).generate(
          weekStart,
          servings,
          slots: mp.completed ? mp.schedule.effectiveApiSlots : null,
          plannedDates: plannedDates,
          repeatPreference: mp.completed ? mp.schedule.repeatPreference.wire : null,
          breakfastSelfManaged: mp.completed ? mp.schedule.breakfastOffReason == BreakfastOffReason.selfManaged && !mp.schedule.hasBreakfast : null,
          lunchStyle: mp.completed ? mp.schedule.lunchStyle.wire : null,
          targetDailyKcal: mp.completed ? mp.targets.dailyKcal : null,
          targetDailyProteinG: mp.completed ? mp.targets.dailyProteinG : null,
          cookingStyles: [for (final s in pers.personalization.cookingStyles) s.wire],
          lovedIngredients: pers.personalization.lovedIngredients,
        );
        return response.valueOrThrow;
      });
      if (ref.mounted && generation == _generation) state = result;
    } finally {
      link.close();
    }
  }

  Future<bool> confirm(String planId) async {
    if (!ref.read(safetyActionsAllowedProvider)) return false;
    final link = ref.keepAlive();
    try {
      final owner = ref.read(sessionControllerProvider).asData!.value!.user.id;
      final generation = _generation;
      final proposal = state.asData?.value;
      if (proposal == null || !proposal.canConfirm ||
          proposal.hasElapsedMeal(ref.read(mealClockProvider)())) return false;
      state = const AsyncLoading();
      final result = await ref
          .read(mealPlanProposalRepositoryProvider)
          .confirm(planId, proposal);
      if (!ref.mounted ||
          generation != _generation ||
          ref.read(sessionControllerProvider).asData?.value?.user.id != owner) {
        return false;
      }
      final confirmed = result.fold((failure) {
        state = AsyncError(failure, StackTrace.current);
        return false;
      }, (_) {
        ref.invalidate(mealPlanForWeekProvider);
        ref.invalidate(shoppingListControllerProvider);
        state = const AsyncData(null);
        return true;
      });
      return confirmed;
    } finally {
      link.close();
    }
  }
}
