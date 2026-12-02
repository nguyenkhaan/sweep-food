import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sweepfood/core/utils/result.dart';
import 'package:sweepfood/features/meal_plan/data/repositories/meal_plan_proposal_repository.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_proposal.dart';
import 'package:sweepfood/features/meal_plan/presentation/controllers/meal_plan_controller.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/personalization_controller.dart';

final mealPlanProposalControllerProvider = AsyncNotifierProvider.autoDispose<
    MealPlanProposalController, MealPlanProposal?>(MealPlanProposalController.new);

class MealPlanProposalController extends AsyncNotifier<MealPlanProposal?> {
  @override
  Future<MealPlanProposal?> build() async => null;

  Future<void> generate(DateTime weekStart, int servings) async {
    state = const AsyncLoading();
    final pers = ref.read(personalizationControllerProvider);
    final mp = pers.mealPlan;
    final result = await AsyncValue.guard(() async {
      List<DateTime>? plannedDates;
      if (mp.completed) {
        plannedDates = [
          for (var i = 0; i < 7; i++)
            if (mp.schedule.plannedWeekdays.contains(weekStart.add(Duration(days: i)).weekday))
              weekStart.add(Duration(days: i)),
        ];
      }
      final response = await ref.read(mealPlanProposalRepositoryProvider).generate(
        weekStart,
        mp.completed ? 1 : servings,
        slots: mp.completed ? mp.schedule.effectiveApiSlots : null,
        plannedDates: plannedDates,
        repeatPreference: mp.completed ? mp.schedule.repeatPreference.wire : null,
        targetDailyKcal: mp.completed ? mp.targets.dailyKcal : null,
        targetDailyProteinG: mp.completed ? mp.targets.dailyProteinG : null,
        cookingStyles: mp.completed ? [for (final s in pers.personalization.cookingStyles) s.wire] : null,
        lovedIngredients: mp.completed ? pers.personalization.lovedIngredients : null,
      );
      return response.valueOrThrow;
    });
    if (ref.mounted) state = result;
  }

  Future<bool> confirm(String planId) async {
    final proposal = state.asData?.value;
    if (proposal == null || !proposal.canConfirm) return false;
    state = const AsyncLoading();
    final result = await ref.read(mealPlanProposalRepositoryProvider).confirm(planId, proposal);
    if (!ref.mounted) return false;
    return result.fold((failure) {
      state = AsyncError(failure, StackTrace.current);
      return false;
    }, (_) {
      ref.invalidate(mealPlanControllerProvider);
      state = const AsyncData(null);
      return true;
    });
  }
}
