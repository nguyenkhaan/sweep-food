import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:sweepfood/core/network/api_result.dart';
import 'package:sweepfood/core/network/network_providers.dart';
import 'package:sweepfood/core/utils/extensions/date_time_x.dart';
import 'package:sweepfood/core/utils/result.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/features/meal_plan/data/datasources/meal_plan_remote_data_source.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_entry.dart';
import 'package:sweepfood/features/meal_plan/domain/repositories/meal_plan_repository.dart';

part 'meal_plan_repository_impl.g.dart';

@Riverpod(keepAlive: true)
MealPlanRepository mealPlanRepository(Ref ref) {
  // A cached plan belongs to one account, never to the device.
  ref.watch(sessionControllerProvider.select((session) => session.asData?.value?.user.id));
  return MealPlanRepositoryImpl(
    MealPlanRemoteDataSource(ref.watch(apiClientProvider)),
  );
}

/// The backend has no "current week" concept — a plan is just an id with a
/// date range. This repository resolves each Monday-anchored week to a plan
/// id (scanning `GET /meal-plans/` for a `starts_on` match, creating one if
/// none exists) and caches the mapping in memory for the app session.
///
class MealPlanRepositoryImpl implements MealPlanRepository {
  MealPlanRepositoryImpl(this._remote);

  final MealPlanRemoteDataSource _remote;
  final Map<DateTime, String> _planIdByWeek = {};

  final Map<DateTime, Future<String>> _resolving = {};

  Future<String> _resolvePlanId(DateTime weekStart) async {
    final key = weekStart.dateOnly;
    final pending = _resolving.putIfAbsent(key, () => _findOrCreatePlan(key));
    try {
      return await pending;
    } finally {
      if (identical(_resolving[key], pending)) _resolving.remove(key);
    }
  }

  Future<String> _findOrCreatePlan(DateTime weekStart) async {
    final key = weekStart.dateOnly;
    final cached = _planIdByWeek[key];
    if (cached != null) return cached;

    for (var offset = 0; ; offset += 100) {
      final plans = await _remote.listPlans(offset: offset);
      for (final plan in plans) {
        if (plan.startsOn.isSameDay(key)) {
          _planIdByWeek[key] = plan.id;
          return plan.id;
        }
      }
      if (plans.length < 100) break;
    }
    final created = await _remote.createPlan(
      startsOn: key,
      endsOn: key.add(const Duration(days: 6)),
    );
    _planIdByWeek[key] = created.id;
    return created.id;
  }

  @override
  Future<Result<MealPlan>> forWeek(DateTime weekStart) => runGuarded(() async {
    final key = weekStart.dateOnly;
    final id = await _resolvePlanId(key);
    final dto = await _remote.getPlan(id);
    return MealPlan(
      id: dto.id,
      weekStart: key,
      entries: [for (final item in dto.items) item.toEntity()],
    );
  });

  @override
  Future<Result<MealPlanEntry>> addEntry({
    required DateTime weekStart,
    required DateTime date,
    required MealSlot slot,
    required String dishId,
    required double servings,
    String? dishName,
    String? dishImageUrl,
  }) => runGuarded(() async {
    final planId = await _resolvePlanId(weekStart);
    final dto = await _remote.addItem(
      planId,
      recipeId: dishId,
      plannedFor: date,
      slot: slot,
      servings: servings,
    );
    return dto.toEntity(dishName: dishName, dishImageUrl: dishImageUrl);
  });

  @override
  Future<Result<MealPlanEntry>> updateEntry({
    required DateTime weekStart,
    required String itemId,
    required String dishId,
    DateTime? date,
    MealSlot? slot,
    MealPlanItemStatus? status,
    required double servings,
    String? dishName,
    String? dishImageUrl,
  }) => runGuarded(() async {
    final planId = await _resolvePlanId(weekStart);
    final dto = await _remote.updateItem(
      planId,
      itemId,
      recipeId: dishId,
      date: date,
      slot: slot,
      status: status,
      servings: servings,
    );
    return dto.toEntity(dishName: dishName, dishImageUrl: dishImageUrl);
  });

  @override
  Future<Result<void>> removeEntry({
    required DateTime weekStart,
    required String itemId,
  }) => guardVoid(() async {
    final planId = await _resolvePlanId(weekStart);
    await _remote.deleteItem(planId, itemId);
  });
}
