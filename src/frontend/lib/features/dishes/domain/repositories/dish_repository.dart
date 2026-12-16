import 'package:sweepfood/core/utils/result.dart';
import 'package:sweepfood/features/dishes/domain/entities/dish.dart';

enum PlanBlock { catalog, profile }

typedef DishPage = ({
  List<Dish> items,
  int total,
  int page,
  int perPage,
  Map<String, PlanBlock> planBlocks,
});

abstract interface class DishRepository {
  /// Full recipe for the detail screen (`GET /dishes/{id}`).
  Future<Result<Dish>> getById(String id);

  /// Search recipes from catalog (`GET /recipes`).
  Future<Result<DishPage>> searchRecipes({
    String? query,
    String? tag,
    String? dishType,
    int? maxCookingMinutes,
    int page = 1,
    int perPage = 20,
    bool forMealPlan = false,
  });
}
