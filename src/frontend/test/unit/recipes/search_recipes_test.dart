import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sweepfood/core/network/api_client.dart';
import 'package:sweepfood/core/network/mock_api_client.dart';
import 'package:sweepfood/features/dishes/data/datasources/dish_remote_data_source.dart';
import 'package:sweepfood/features/dishes/data/repositories/dish_repository_impl.dart';
import 'package:sweepfood/features/dishes/domain/repositories/dish_repository.dart';

class _MockApiClient extends Mock implements ApiClient {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _MockApiClient mockApi;
  late DishRemoteDataSource dataSource;
  late DishRepositoryImpl repo;

  setUp(() {
    mockApi = _MockApiClient();
    dataSource = DishRemoteDataSource(mockApi);
    repo = DishRepositoryImpl(dataSource);
  });

  group('DishRepository searchRecipes', () {
    test('picker requests profile checks and preserves blocked recipe IDs', () async {
      when(() => mockApi.get('/recipes', query: {
        'for_meal_plan': true, 'page': 1, 'per_page': 20,
      })).thenAnswer((_) async => {
        'items': <dynamic>[],
        'plan_blocks': {'a': 'CATALOG', 'b': 'PROFILE'},
      });
      final result = await repo.searchRecipes(forMealPlan: true);
      expect(result.getOrElse((e) => throw e).planBlocks, {
        'a': PlanBlock.catalog,
        'b': PlanBlock.profile,
      });
    });

    test('searchRecipes returns parsed recipes from API', () async {
      when(
        () => mockApi.get(
          '/recipes',
          query: {'q': 'canh chua', 'dish_type': 'Canh', 'page': 1, 'per_page': 20},
        ),
      ).thenAnswer(
        (_) async => {
          'items': [
            {
              'id': 'r1',
              'name': 'Canh chua cá lóc',
              'servings': 4,
              'prep_time_minutes': 15,
              'cook_time_minutes': 25,
              'difficulty': 'MEDIUM',
              'ingredients': [],
              'steps': [],
            },
          ],
          'total': 1,
          'page': 1,
          'per_page': 20,
        },
      );

      final result = await repo.searchRecipes(query: 'canh chua', dishType: 'Canh');
      expect(result.isRight(), isTrue);
      final recipes = result.fold((l) => throw l, (r) => r.items);
      expect(recipes.length, 1);
      expect(recipes.first.id, 'r1');
      expect(recipes.first.name, 'Canh chua cá lóc');
      expect(recipes.first.servings, 4);
    });

    test('category and name filter the catalog before pagination', () async {
      final catalog = DishRepositoryImpl(DishRemoteDataSource(MockApiClient(latency: Duration.zero)));
      final first = (await catalog.searchRecipes(dishType: 'Canh', perPage: 1)).getOrElse((e) => throw e);
      final next = (await catalog.searchRecipes(dishType: 'Canh', page: 2, perPage: 1)).getOrElse((e) => throw e);
      expect(first.total, 2);
      expect({first.items.single.id, next.items.single.id}, {'d2', 'd6'});
      final noMatch = (await catalog.searchRecipes(query: 'cá lóc', dishType: 'Món chính')).getOrElse((e) => throw e);
      expect(noMatch.items, isEmpty);
      final match = (await catalog.searchRecipes(query: 'cá lóc', dishType: 'Canh')).getOrElse((e) => throw e);
      expect(match.items.single.id, 'd2');
    });
  });
}
