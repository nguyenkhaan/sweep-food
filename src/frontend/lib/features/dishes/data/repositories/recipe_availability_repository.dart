import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sweepfood/core/network/api_client.dart';
import 'package:sweepfood/core/network/api_paths.dart';
import 'package:sweepfood/core/network/api_result.dart';
import 'package:sweepfood/core/network/network_providers.dart';
import 'package:sweepfood/core/utils/result.dart';
import 'package:sweepfood/features/dishes/domain/entities/recipe_availability.dart';

final recipeAvailabilityRepositoryProvider = Provider<RecipeAvailabilityRepository>(
  (ref) => RecipeAvailabilityRepository(ref.watch(apiClientProvider)),
);

class RecipeAvailabilityRepository {
  const RecipeAvailabilityRepository(this._api);
  final ApiClient _api;

  Future<Result<RecipeAvailability>> fetch(String recipeId, int servings) =>
      runGuarded(() async {
        final json = await _api.post(
          ApiPaths.recipeAvailability,
          body: {'recipe_id': recipeId, 'servings': servings},
        );
        return RecipeAvailability.fromJson(json as Map<String, dynamic>);
      });
}
