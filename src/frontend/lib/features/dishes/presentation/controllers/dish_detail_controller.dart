import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:sweepfood/core/error/failure.dart';
import 'package:sweepfood/core/config/app_config_provider.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/features/dishes/data/repositories/recipe_availability_repository.dart';
import 'package:sweepfood/features/dishes/domain/entities/recipe_availability.dart';
import 'package:sweepfood/features/pantry/presentation/controllers/pantry_list_controller.dart';
import 'package:sweepfood/features/dishes/data/repositories/dish_repository_impl.dart';
import 'package:sweepfood/features/dishes/domain/entities/dish.dart';
import 'package:sweepfood/features/dishes/domain/entities/local_dishes.dart';

part 'dish_detail_controller.g.dart';

/// Loads the full recipe once (`GET /dishes/{id}`). Kept at the base serving
/// count - [scaledDish] applies the user's choice from [DishServings].
@riverpod
Future<Dish> dishById(Ref ref, String dishId) async {
  if (!isUuid(dishId)) {
    return getLocalDish(dishId);
  }
  final res = await ref.watch(dishRepositoryProvider).getById(dishId);
  return res.fold((f) => getLocalDish(dishId), (d) => d);
}

/// The serving count chosen on the D-01 stepper. `null` = "use the recipe's own".
@riverpod
class DishServings extends _$DishServings {
  @override
  int? build(String dishId) => null;

  void set(int servings) => state = servings < 1 ? 1 : servings;
}

/// The recipe re-scaled to the chosen servings (quantities + nutrition).
/// Always derived from the base dish, so repeated changes don't drift.
@riverpod
Dish? scaledDish(Ref ref, String dishId) {
  final dish = ref.watch(dishByIdProvider(dishId)).asData?.value;
  if (dish == null) return null;
  final chosen = ref.watch(dishServingsProvider(dishId)) ?? dish.servings;
  return dish.scaledTo(chosen);
}

final recipeAvailabilityProvider = FutureProvider.autoDispose
    .family<RecipeAvailability?, (String, int)>((ref, key) async {
      if (!isUuid(key.$1) && !ref.watch(appConfigProvider).backend.isMock) return null;
      final (isLoading, hasError, userId) = ref.watch(
        sessionControllerProvider.select(
          (s) => (s.isLoading, s.hasError, s.asData?.value?.user.id),
        ),
      );
      ref.watch(pantryListControllerProvider);
      if (isLoading || hasError || userId == null) {
        return null;
      }
      final result = await ref.watch(recipeAvailabilityRepositoryProvider).fetch(key.$1, key.$2);
      return result.fold((failure) => throw failure, (value) {
        if (value.recipeId != key.$1 || value.servings != key.$2) {
          throw StateError('Availability response does not match request');
        }
        return value;
      });
    }, retry: (attempt, error) => error is ConflictFailure
        ? null
        : ProviderContainer.defaultRetry(attempt, error));
