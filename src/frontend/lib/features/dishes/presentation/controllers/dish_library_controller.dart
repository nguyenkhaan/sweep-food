import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sweepfood/core/utils/result.dart';
import 'package:sweepfood/features/dishes/data/repositories/dish_repository_impl.dart';
import 'package:sweepfood/features/dishes/domain/repositories/dish_repository.dart';

typedef DishLibraryQuery = ({String keyword, String? dishType, int page});

final dishLibraryProvider = FutureProvider.autoDispose.family<DishPage, DishLibraryQuery>((ref, query) async {
  final result = await ref.watch(dishRepositoryProvider).searchRecipes(
    query: query.keyword,
    dishType: query.dishType,
    page: query.page,
    forMealPlan: true,
  );
  return result.valueOrThrow;
});
