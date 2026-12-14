import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/core/error/failure.dart';
import 'package:sweepfood/core/network/api_client.dart';
import 'package:sweepfood/core/utils/result.dart';
import 'package:sweepfood/features/auth/domain/entities/session.dart';
import 'package:sweepfood/features/auth/domain/entities/user.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/features/dishes/data/repositories/recipe_availability_repository.dart';
import 'package:sweepfood/features/dishes/data/models/recipe_dto.dart';
import 'package:sweepfood/features/dishes/domain/entities/local_dishes.dart';
import 'package:sweepfood/features/dishes/domain/entities/recipe_availability.dart';
import 'package:sweepfood/features/dishes/presentation/controllers/dish_detail_controller.dart';
import 'package:sweepfood/features/dishes/presentation/screens/dish_detail_screen.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item.dart';
import 'package:sweepfood/features/pantry/presentation/controllers/pantry_list_controller.dart';
import 'package:sweepfood/l10n/app_localizations.dart';

import '../../helpers/test_providers.dart';

const recipeId = '12345678-1234-1234-1234-123456789012';

class FakeApi extends Mock implements ApiClient {}

class FakeAvailability extends RecipeAvailabilityRepository {
  FakeAvailability() : super(FakeApi());
  final requests = <num, Completer<Result<RecipeAvailability>>>{};

  @override
  Future<Result<RecipeAvailability>> fetch(String recipeId, num servings) {
    final completer = Completer<Result<RecipeAvailability>>();
    requests[servings] = completer;
    return completer.future;
  }
}

class FakeSession extends SessionController {
  @override
  Future<Session?> build() async => session('first');

  void change(String id) => state = AsyncData(session(id));

  static Session session(String id) => Session(
    user: User(id: id, phone: '1', name: id),
    accessToken: id,
    refreshToken: id,
  );
}

class FakePantry extends PantryListController {
  @override
  Future<List<PantryItem>> build() async => [];
}

RecipeAvailability availability(num servings) => RecipeAvailability(
  recipeId: recipeId,
  servings: servings.toDouble(),
  items: [
    RecipeAvailabilityItem(
      id: 'egg', name: 'Trứng gà', requiredQuantity: 140.0 * servings,
      unit: 'GRAM', availableQuantity: 900, missingQuantity: 0,
      state: AvailabilityState.sufficient, isOptional: false,
    ),
    RecipeAvailabilityItem(
      id: 'sauce', name: 'Nước mắm', requiredQuantity: servings * 2.5,
      unit: 'GRAM', availableQuantity: 0, missingQuantity: servings * 2.5,
      state: AvailabilityState.shortage, isOptional: true,
    ),
  ],
);

void main() {
  testWidgets('serving change, request failure and session switch clear readiness', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 2000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = FakeAvailability();
    final container = ProviderContainer(overrides: [
      ...confirmedSafetyOverrides().skip(1),
      sessionControllerProvider.overrideWith(FakeSession.new),
      pantryListControllerProvider.overrideWith(FakePantry.new),
      recipeAvailabilityRepositoryProvider.overrideWithValue(repository),
      dishByIdProvider(recipeId).overrideWith(
        (ref) async => getLocalDish('d1').copyWith(
          id: recipeId, servings: 3, ingredients: [
            const RecipeIngredientDto(
              recipeIngredientId: 'egg', name: 'Trứng gà', requiredQuantity: 420,
              unit: 'GRAM', displayQuantity: 6, displayUnit: 'quả',
            ).toDishIngredient(),
          ],
        ),
      ),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: const Locale('vi'),
        supportedLocales: AppL10n.supportedLocales,
        localizationsDelegates: AppL10n.localizationsDelegates,
        theme: AppTheme.light,
        home: const DishDetailScreen(dishId: recipeId, initialServings: 3),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Dữ liệu minh họa — không phải tủ thực tế'), findsOneWidget);
    final initial = repository.requests.keys.single;
    expect(find.text('Đủ 1/1 nguyên liệu chính'), findsNothing);
    expect(find.text('Có 900 g'), findsNothing);
    final firstUserRequest = repository.requests[initial]!;
    firstUserRequest.complete(Right(availability(initial)));
    await tester.pumpAndSettle();
    expect(find.text('Đủ 1/1 nguyên liệu chính'), findsOneWidget);
    expect(find.text('6 quả'), findsOneWidget);
    expect(find.text('Có 900 g'), findsOneWidget);
    expect(find.text('Nước mắm'), findsNothing);
    await tester.tap(find.byType(ExpansionTile));
    await tester.pumpAndSettle();
    expect(find.text('Nước mắm'), findsOneWidget);
    await tester.tap(find.byTooltip('Tăng khẩu phần'));
    await tester.pump();
    expect(find.text('Đủ 1/1 nguyên liệu chính'), findsNothing);
    expect(find.text('Có 900 g'), findsNothing);
    expect(find.text('8 quả'), findsOneWidget);
    final next = initial + 1;
    expect(repository.requests.containsKey(next), isTrue);
    repository.requests[next]!.complete(const Left(NetworkFailure()));
    await tester.pumpAndSettle();
    expect(find.text('Đủ 1/1 nguyên liệu chính'), findsNothing);
    expect(find.text('Có 900 g'), findsNothing);
    expect(find.text('Món không phù hợp với chế độ ăn chay'), findsNothing);
    (container.read(sessionControllerProvider.notifier) as FakeSession).change('second');
    await tester.pump();
    expect(find.text('Đủ 1/1 nguyên liệu chính'), findsNothing);
    expect(find.text('Có 900 g'), findsNothing);
    // Changing accounts resets the servings to the new user's default.
    final secondUserRequest = repository.requests[initial]!;
    expect(secondUserRequest, isNot(same(firstUserRequest)));
    secondUserRequest.complete(const Left(ConflictFailure(
      message: 'Recipe $recipeId: vegetarian (CONFLICT): animal ingredient',
    )));
    await tester.pumpAndSettle();
    expect(find.text('Món không phù hợp với chế độ ăn chay'), findsOneWidget);
    expect(find.text('Trứng gà'), findsOneWidget);
    expect(find.text('6 quả'), findsOneWidget);
    expect(find.textContaining('Chưa xác định'), findsNothing);
    expect(find.text('Đủ 1/1 nguyên liệu chính'), findsNothing);
  });
}
