import 'package:sweepfood/core/network/api_client.dart';
import 'package:sweepfood/core/network/api_paths.dart';
import 'package:sweepfood/features/dishes/data/models/recipe_dto.dart';

/// Reads the full recipe for the Dish detail screen from the real backend
/// (`GET /recipes/{id}`). Throws on failure — the repository catches and maps.
class DishRemoteDataSource {
  DishRemoteDataSource(this._api);

  final ApiClient _api;

  Future<RecipeDto> getById(String id) async {
    final json = await _api.get(ApiPaths.recipe(id));
    return RecipeDto.fromJson(json as Map<String, dynamic>);
  }

  Future<RecipeListResponseDto> searchRecipes({
    String? query,
    String? tag,
    String? dishType,
    int? maxCookingMinutes,
    int page = 1,
    int perPage = 20,
    bool forMealPlan = false,
  }) async {
    final json = await _api.get(
      ApiPaths.recipes,
      query: {
        if (query != null && query.isNotEmpty) 'q': query,
        if (tag != null && tag.isNotEmpty) 'tag': tag,
        if (dishType != null) 'dish_type': dishType,
        if (maxCookingMinutes != null) 'max_cooking_minutes': maxCookingMinutes,
        if (forMealPlan) 'for_meal_plan': true,
        'page': page,
        'per_page': perPage,
      },
    );
    return RecipeListResponseDto.fromJson(json as Map<String, dynamic>);
  }
}
