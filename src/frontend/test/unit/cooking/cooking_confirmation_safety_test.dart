import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sweepfood/core/error/failure.dart';
import 'package:sweepfood/features/auth/domain/entities/session.dart';
import 'package:sweepfood/features/auth/domain/entities/user.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/features/cooking/data/models/cooking_preview_dto.dart';
import 'package:sweepfood/features/cooking/data/repositories/cooking_repository_impl.dart';
import 'package:sweepfood/features/cooking/domain/entities/cook_confirmation.dart';
import 'package:sweepfood/features/cooking/domain/entities/cooking_completion.dart';
import 'package:sweepfood/features/cooking/domain/entities/cooking_history.dart';
import 'package:sweepfood/features/cooking/domain/entities/cooking_preview.dart';
import 'package:sweepfood/features/cooking/domain/repositories/cooking_repository.dart';
import 'package:sweepfood/features/cooking/presentation/controllers/cooking_controller.dart';
import 'package:sweepfood/features/dishes/data/repositories/recipe_availability_repository.dart';
import 'package:sweepfood/features/dishes/domain/entities/recipe_availability.dart';
import 'package:sweepfood/features/meal_plan/data/repositories/meal_plan_repository_impl.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_entry.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_target.dart';
import 'package:sweepfood/features/meal_plan/domain/repositories/meal_plan_repository.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item.dart';
import 'package:sweepfood/features/pantry/presentation/controllers/pantry_list_controller.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/safety_sync_controller.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';
import 'package:sweepfood/shared/domain/storage_tier.dart';

class _Session extends SessionController {
  @override
  Future<Session?> build() async => const Session(
    user: User(id: 'user', phone: '1', name: 'Test'),
    accessToken: 'a',
    refreshToken: 'r',
  );
}

class _Safety extends SafetySyncController {
  @override
  Future<SafetySyncStatus> build() async => SafetySyncStatus.clear;
}

class _Pantry extends PantryListController {
  _Pantry(this.items);
  final List<PantryItem> items;
  @override
  Future<List<PantryItem>> build() async => List.of(items);
}

class _MealRepository extends Mock implements MealPlanRepository {}

class _CookingRepository extends Mock implements CookingRepository {}

class _AvailabilityRepository extends Mock
    implements RecipeAvailabilityRepository {}

RecipeAvailability _availability(AvailabilityState state) => RecipeAvailability(
  recipeId: 'd1',
  servings: 2,
  items: [
    RecipeAvailabilityItem(
      id: 'd1-0',
      name: 'Ức gà',
      requiredQuantity: 200,
      unit: 'g',
      availableQuantity: state == AvailabilityState.unknown ? null : 50,
      missingQuantity: state == AvailabilityState.unknown
          ? null
          : state == AvailabilityState.shortage
          ? 150
          : 0,
      state: state,
      isOptional: false,
    ),
  ],
);

PantryItem _item(
  String id,
  String name,
  double quantity,
  MeasurementUnit unit, {
  String? ingredientId,
}) => PantryItem(
  id: id,
  name: name,
  category: '',
  quantity: quantity,
  ingredientId: ingredientId,
  unit: unit,
  storageTier: StorageTier.fridge,
  addedAt: DateTime(2025),
  source: PantrySource.manual,
  status: PantryItemStatus.active,
);

CookingPreview _preview({
  List<MissingIngredientPreview> missing = const [],
  List<ProposedDeduction> deductions = const [],
  double? quantity = 100,
}) => CookingPreview(
  mealPlanItemId: 'meal',
  recipeId: '12345678-1234-1234-1234-123456789abc',
  recipeName: 'Dish',
  servings: 2,
  scaledIngredients: [
    ScaledPreviewIngredient(
      recipeIngredientId: 'ingredient',
      ingredientName: 'Chicken',
      quantity: quantity,
      unit: MeasurementUnit.gram,
    ),
  ],
  missingIngredients: missing,
  proposedDeductions: deductions,
);

Future<ProviderContainer> _container(
  _CookingRepository repo,
  List<PantryItem> items, [
  _AvailabilityRepository? availability,
  _MealRepository? meals,
]) async {
  final container = ProviderContainer(
    overrides: [
      sessionControllerProvider.overrideWith(_Session.new),
      safetySyncControllerProvider.overrideWith(_Safety.new),
      pantryListControllerProvider.overrideWith(() => _Pantry(items)),
      cookingRepositoryProvider.overrideWithValue(repo),
      if (meals != null) mealPlanRepositoryProvider.overrideWithValue(meals),
      if (availability != null)
        recipeAvailabilityRepositoryProvider.overrideWithValue(availability),
    ],
  );
  await container.read(sessionControllerProvider.future);
  await container.read(safetySyncControllerProvider.future);
  container.listen(pantryListControllerProvider, (_, __) {});
  await container.read(pantryListControllerProvider.future);
  return container;
}

CookingCompletion _receipt(double used, double after) => CookingCompletion(
  sessionId: 'session',
  consumptions: [
    if (used > 0)
      CookingConsumption(
        inventoryBatchId: 'batch',
        quantity: used,
        unit: MeasurementUnit.gram,
      ),
  ],
  balances: [
    if (used > 0)
      CookingBatchBalance(
        batchId: 'batch',
        quantity: after,
        unit: MeasurementUnit.gram,
      ),
  ],
);

void main() {
  setUpAll(() => registerFallbackValue(<Map<String, dynamic>>[]));
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final fails in [false, true]) {
    test(
      'use all sends unique matched batches without quantities; failure=$fails',
      () async {
        final repo = _CookingRepository();
        final pantry = [_item('batch', 'Chicken', 200, MeasurementUnit.gram)];
        final preview = _preview(
          deductions: const [
            ProposedDeduction(
              recipeIngredientId: 'a',
              batchId: 'batch',
              quantity: 40,
              unit: MeasurementUnit.gram,
            ),
            ProposedDeduction(
              recipeIngredientId: 'b',
              batchId: 'batch',
              quantity: 60,
              unit: MeasurementUnit.gram,
            ),
          ],
        );
        when(
          () => repo.preview('meal'),
        ).thenAnswer((_) async => Right(preview));
        when(
          () => repo.createSession('meal'),
        ).thenAnswer((_) async => const Right('session'));
        when(
          () => repo.complete(
            'session',
            CookMode.all,
            consumptions: any(named: 'consumptions'),
          ),
        ).thenAnswer(
          (_) async =>
              fails ? const Left(ValidationFailure()) : Right(_receipt(200, 0)),
        );
        final container = await _container(repo, pantry);
        addTearDown(container.dispose);
        final controller = container.read(cookingControllerProvider.notifier);
        await controller.previewForItem('meal');
        final future = controller.confirm(
          preview: preview,
          mode: CookMode.all,
          dishName: 'Dish',
        );
        if (fails) {
          await expectLater(future, throwsA(isA<ValidationFailure>()));
          expect(
            container.read(pantryListControllerProvider).requireValue,
            pantry,
          );
          expect(container.read(cookingControllerProvider), isNull);
        } else {
          final result = await future;
          expect(result.changes.single.before, 200);
          expect(result.changes.single.after, 0);
          expect(result.depletedItemIds, ['batch']);
        }
        final sent =
            verify(
                  () => repo.complete(
                    'session',
                    CookMode.all,
                    consumptions: captureAny(named: 'consumptions'),
                  ),
                ).captured.single
                as List<ConsumptionLine>;
        expect(sent.map((line) => line.toBody()).toList(), [
          {'recipe_ingredient_id': 'a', 'inventory_batch_id': 'batch'},
        ]);
        await expectLater(
          controller.confirm(
            preview: preview,
            mode: CookMode.all,
            dishName: 'Dish',
          ),
          throwsStateError,
        );
        verify(() => repo.createSession('meal')).called(1);
      },
    );
  }

  test('adding to an occupied meal preserves every existing item', () async {
    final repo = _CookingRepository();
    final meals = _MealRepository();
    final day = DateTime(2026, 12, 12);
    final week = MealPlan.weekStartOf(day);
    final occupied = [
      for (final slot in MealSlot.values)
        MealPlanEntry(
          id: slot.wire,
          date: day,
          slot: slot,
          dishId: 'old',
          servings: 1,
          status: MealPlanItemStatus.completed,
        ),
    ];
    final added = MealPlanEntry(
      id: 'new',
      date: day,
      slot: MealSlot.lunch,
      dishId: 'recipe',
      servings: 4,
    );
    when(() => meals.forWeek(week)).thenAnswer(
      (_) async => Right(MealPlan(weekStart: week, entries: occupied)),
    );
    when(
      () => meals.addEntry(
        weekStart: week,
        date: day,
        slot: MealSlot.lunch,
        dishId: 'recipe',
        servings: 4,
      ),
    ).thenAnswer((_) async => Right(added));
    final container = await _container(repo, [], null, meals);
    addTearDown(container.dispose);
    final id = await container
        .read(cookingControllerProvider.notifier)
        .scheduleDish(
          dishId: 'recipe',
          servings: 4,
          target: MealTarget(date: day, slot: MealSlot.lunch),
        );
    expect(id, 'new');
    expect(occupied.length, 4);
    verify(
      () => meals.addEntry(
        weekStart: week,
        date: day,
        slot: MealSlot.lunch,
        dishId: 'recipe',
        servings: 4,
      ),
    ).called(1);
    await expectLater(
      container
          .read(cookingControllerProvider.notifier)
          .scheduleDish(
            dishId: 'recipe',
            servings: 4,
            target: MealTarget(
              date: day,
              slot: MealSlot.lunch,
              replaceItemId: 'LUNCH',
            ),
          ),
      throwsStateError,
    );
  });

  test(
    'completion uses persisted balance even when preview and local stock differ',
    () async {
      final repo = _CookingRepository();
      final preview = _preview(
        deductions: const [
          ProposedDeduction(
            recipeIngredientId: 'ingredient',
            batchId: 'batch',
            quantity: 100,
            unit: MeasurementUnit.gram,
          ),
        ],
      );
      when(() => repo.preview('meal')).thenAnswer((_) async => Right(preview));
      when(
        () => repo.createSession('meal'),
      ).thenAnswer((_) async => const Right('session'));
      when(
        () => repo.complete('session', CookMode.exact, consumptions: null),
      ).thenAnswer((_) async => Right(_receipt(70, 110)));
      final container = await _container(repo, [
        _item('batch', 'Chicken', 200, MeasurementUnit.gram),
      ]);
      addTearDown(container.dispose);
      final controller = container.read(cookingControllerProvider.notifier);
      await controller.previewForItem('meal');
      final result = await controller.confirm(
        preview: preview,
        mode: CookMode.exact,
        dishName: 'Dish',
      );
      expect(result.changes.single.before, 180);
      expect(result.changes.single.after, 110);
    },
  );

  test(
    'use all without matched batches fails before creating a session',
    () async {
      final repo = _CookingRepository();
      final preview = _preview();
      when(() => repo.preview('meal')).thenAnswer((_) async => Right(preview));
      final container = await _container(repo, []);
      addTearDown(container.dispose);
      final controller = container.read(cookingControllerProvider.notifier);
      await controller.previewForItem('meal');
      await expectLater(
        controller.confirm(
          preview: preview,
          mode: CookMode.all,
          dishName: 'Dish',
        ),
        throwsStateError,
      );
      verifyNever(() => repo.createSession(any()));
    },
  );

  test(
    'automatic modes reject an insufficient preview without side effects',
    () async {
      final repo = _CookingRepository();
      final pantry = [_item('batch', 'Chicken', 40, MeasurementUnit.gram)];
      final preview = _preview(
        missing: const [
          MissingIngredientPreview(
            recipeIngredientId: 'ingredient',
            ingredientName: 'Chicken',
            missingQuantity: 60,
            unit: MeasurementUnit.gram,
          ),
        ],
      );
      when(() => repo.preview('meal')).thenAnswer((_) async => Right(preview));
      final container = await _container(repo, pantry);
      addTearDown(container.dispose);
      final controller = container.read(cookingControllerProvider.notifier);
      final reviewed = await controller.previewForItem('meal');
      for (final mode in CookMode.values.where(
        (mode) => mode != CookMode.custom,
      )) {
        await expectLater(
          controller.confirm(preview: reviewed, mode: mode, dishName: 'Dish'),
          throwsStateError,
        );
      }
      expect(container.read(pantryListControllerProvider).requireValue, pantry);
      expect(container.read(cookingControllerProvider), isNull);
      verifyNever(() => repo.createSession('meal'));
    },
  );

  for (final actual in [0.0, 20.0]) {
    test('custom actual use $actual is allowed with partial stock', () async {
      final repo = _CookingRepository();
      final pantry = [_item('batch', 'Chicken', 40, MeasurementUnit.gram)];
      final preview = _preview(
        missing: const [
          MissingIngredientPreview(
            recipeIngredientId: 'ingredient',
            ingredientName: 'Chicken',
            missingQuantity: 60,
            unit: MeasurementUnit.gram,
          ),
        ],
        deductions: const [
          ProposedDeduction(
            recipeIngredientId: 'ingredient',
            batchId: 'batch',
            quantity: 40,
            unit: MeasurementUnit.gram,
          ),
        ],
      );
      when(() => repo.preview('meal')).thenAnswer((_) async => Right(preview));
      when(
        () => repo.createSession('meal'),
      ).thenAnswer((_) async => const Right('session'));
      when(
        () => repo.complete(
          'session',
          CookMode.custom,
          consumptions: any(named: 'consumptions'),
        ),
      ).thenAnswer((_) async => Right(_receipt(actual, 40 - actual)));
      final container = await _container(repo, pantry);
      addTearDown(container.dispose);
      final controller = container.read(cookingControllerProvider.notifier);
      await controller.previewForItem('meal');
      final selections = [
        if (actual > 0)
          ConsumptionLine(
            recipeIngredientId: 'ingredient',
            batchId: 'batch',
            quantity: actual,
          ),
      ];
      final result = await controller.confirm(
        preview: preview,
        mode: CookMode.custom,
        dishName: 'Dish',
        consumptions: selections,
      );
      if (actual == 0) {
        expect(result.changes, isEmpty);
      } else {
        expect(result.changes.single.before, 40);
        expect(result.changes.single.after, 20);
      }
      expect(result.wasteAvoidedGrams, 0);
      verify(
        () =>
            repo.complete('session', CookMode.custom, consumptions: selections),
      ).called(1);
    });
  }

  test('unknown incompatible stock cannot be reviewed or deducted', () async {
    final repo = _CookingRepository();
    final availability = _AvailabilityRepository();
    when(
      () => availability.fetch('d1', 2),
    ).thenAnswer((_) async => Right(_availability(AvailabilityState.unknown)));
    final pantry = [
      _item('chicken', 'Ức gà', 1000, MeasurementUnit.milliliter),
    ];
    final container = await _container(repo, pantry, availability);
    addTearDown(container.dispose);
    final controller = container.read(cookingControllerProvider.notifier);
    await expectLater(
      controller.previewForDish(dishId: 'd1', servings: 2),
      throwsStateError,
    );
    expect(container.read(pantryListControllerProvider).requireValue, pantry);
    verifyNever(() => repo.createSession(any()));
  });

  test('local shortage uses authoritative remaining quantity', () async {
    final repo = _CookingRepository();
    final availability = _AvailabilityRepository();
    when(
      () => availability.fetch('d1', 2),
    ).thenAnswer((_) async => Right(_availability(AvailabilityState.shortage)));
    final pantry = [_item('wrong', 'Ức gà', 1000, MeasurementUnit.gram)];
    final container = await _container(repo, pantry, availability);
    addTearDown(container.dispose);
    final controller = container.read(cookingControllerProvider.notifier);
    final preview = await controller.previewForDish(dishId: 'd1', servings: 2);
    expect(preview.missingIngredients.single.missingQuantity, 150);
    expect(preview.proposedDeductions, isEmpty);
    await expectLater(
      controller.confirm(
        preview: preview,
        mode: CookMode.exact,
        dishName: 'Dish',
      ),
      throwsStateError,
    );
    expect(container.read(pantryListControllerProvider).requireValue, pantry);
  });

  test(
    'sufficient availability without batch allocation cannot deduct a namesake',
    () async {
      final repo = _CookingRepository();
      final availability = _AvailabilityRepository();
      when(() => availability.fetch('d1', 2)).thenAnswer(
        (_) async => Right(_availability(AvailabilityState.sufficient)),
      );
      final pantry = [_item('wrong', 'Ức gà', 1000, MeasurementUnit.gram)];
      final container = await _container(repo, pantry, availability);
      addTearDown(container.dispose);
      final controller = container.read(cookingControllerProvider.notifier);
      await expectLater(
        controller.previewForDish(dishId: 'd1', servings: 2),
        throwsStateError,
      );
      expect(container.read(pantryListControllerProvider).requireValue, pantry);
      verifyNever(() => repo.createSession(any()));
    },
  );

  test(
    'local shared batch uses allocations and survives pantry reload',
    () async {
      final repo = _CookingRepository();
      final availability = _AvailabilityRepository();
      final rows = <PantryItem>[
        _item(
          'batch',
          'unrelated label',
          300,
          MeasurementUnit.gram,
          ingredientId: 'i5',
        ),
      ];
      const data = RecipeAvailability(
        recipeId: 'd1',
        servings: 2,
        items: [
          RecipeAvailabilityItem(
            id: 'a',
            name: 'Chicken',
            requiredQuantity: 100,
            unit: 'g',
            availableQuantity: 300,
            missingQuantity: 0,
            state: AvailabilityState.sufficient,
            isOptional: false,
          ),
          RecipeAvailabilityItem(
            id: 'b',
            name: 'Chicken',
            requiredQuantity: 100,
            unit: 'g',
            availableQuantity: 200,
            missingQuantity: 0,
            state: AvailabilityState.sufficient,
            isOptional: false,
          ),
        ],
        proposedDeductions: [
          RecipeAvailabilityAllocation(
            recipeIngredientId: 'a',
            batchId: 'batch',
            quantity: 100,
            unit: 'GRAM',
            masterIngredientId: 'i5',
          ),
          RecipeAvailabilityAllocation(
            recipeIngredientId: 'b',
            batchId: 'batch',
            quantity: 100,
            unit: 'GRAM',
            masterIngredientId: 'i5',
          ),
        ],
      );
      when(
        () => availability.fetch('d1', 2),
      ).thenAnswer((_) async => const Right(data));
      final container = await _container(repo, rows, availability);
      addTearDown(container.dispose);
      final controller = container.read(cookingControllerProvider.notifier);
      final preview = await controller.previewForDish(
        dishId: 'd1',
        servings: 2,
      );
      when(
        () => repo.completeMock(
          preview,
          CookMode.exact,
          any(),
          consumptions: null,
        ),
      ).thenAnswer((_) async {
        rows[0] = rows[0].copyWith(quantity: 100);
        return Right([rows[0]]);
      });
      final result = await controller.confirm(
        preview: preview,
        mode: CookMode.exact,
        dishName: 'Dish',
      );
      expect(result.changes.single.before, 300);
      expect(result.changes.single.after, 100);
      expect(
        (await container.read(
          pantryListControllerProvider.future,
        )).single.quantity,
        100,
      );
      final captured =
          verify(
                () => repo.completeMock(
                  preview,
                  CookMode.exact,
                  captureAny(),
                  consumptions: null,
                ),
              ).captured.single
              as List;
      expect(captured.length, 2);
    },
  );

  test('mock stale rejection leaves pantry unchanged', () async {
    final repo = _CookingRepository();
    final availability = _AvailabilityRepository();
    final rows = [
      _item('batch', 'Chicken', 300, MeasurementUnit.gram, ingredientId: 'i5'),
    ];
    const data = RecipeAvailability(
      recipeId: 'd1',
      servings: 2,
      items: [
        RecipeAvailabilityItem(
          id: 'a',
          name: 'Chicken',
          requiredQuantity: 200,
          unit: 'g',
          availableQuantity: 300,
          missingQuantity: 0,
          state: AvailabilityState.sufficient,
          isOptional: false,
        ),
      ],
      proposedDeductions: [
        RecipeAvailabilityAllocation(
          recipeIngredientId: 'a',
          batchId: 'batch',
          quantity: 200,
          unit: 'GRAM',
          masterIngredientId: 'i5',
        ),
      ],
    );
    when(
      () => availability.fetch('d1', 2),
    ).thenAnswer((_) async => const Right(data));
    final container = await _container(repo, rows, availability);
    addTearDown(container.dispose);
    final controller = container.read(cookingControllerProvider.notifier);
    final preview = await controller.previewForDish(dishId: 'd1', servings: 2);
    when(
      () =>
          repo.completeMock(preview, CookMode.exact, any(), consumptions: null),
    ).thenAnswer((_) async => const Left(ConflictFailure()));
    await expectLater(
      controller.confirm(
        preview: preview,
        mode: CookMode.exact,
        dishName: 'Dish',
      ),
      throwsA(isA<ConflictFailure>()),
    );
    expect(
      container.read(pantryListControllerProvider).requireValue.single.quantity,
      300,
    );
    expect(container.read(cookingControllerProvider), isNull);
  });

  test(
    'duplicate batch deductions are combined once in result and pantry',
    () async {
      final repo = _CookingRepository();
      final pantry = [_item('batch', 'Chicken', 200, MeasurementUnit.gram)];
      final preview = _preview(
        deductions: const [
          ProposedDeduction(
            recipeIngredientId: 'a',
            batchId: 'batch',
            quantity: 40,
            unit: MeasurementUnit.gram,
          ),
          ProposedDeduction(
            recipeIngredientId: 'b',
            batchId: 'batch',
            quantity: 60,
            unit: MeasurementUnit.gram,
          ),
        ],
      );
      when(() => repo.preview('meal')).thenAnswer((_) async => Right(preview));
      when(
        () => repo.createSession('meal'),
      ).thenAnswer((_) async => const Right('session'));
      when(
        () => repo.complete('session', CookMode.exact, consumptions: null),
      ).thenAnswer((_) async => Right(_receipt(100, 100)));
      final container = await _container(repo, pantry);
      addTearDown(container.dispose);
      final controller = container.read(cookingControllerProvider.notifier);
      final reviewed = await controller.previewForItem('meal');
      final result = await controller.confirm(
        preview: reviewed,
        mode: CookMode.exact,
        dishName: 'Dish',
      );
      expect(result.changes.single.before, 200);
      expect(result.changes.single.after, 100);
      expect(result.updatedPantryItems.single.quantity, 100);
      expect(result.depletedItemIds, isEmpty);
    },
  );

  for (final changed in [false, true]) {
    test('exact confirmation after pantry reload (changed: $changed)', () async {
      final repo = _CookingRepository();
      final pantry = [
        _item('batch', 'Chicken', 200, MeasurementUnit.gram),
        _item('other', 'Rice', 300, MeasurementUnit.gram),
      ];
      final preview = _preview(
        deductions: const [
          ProposedDeduction(
            recipeIngredientId: 'ingredient',
            batchId: 'batch',
            quantity: 100,
            unit: MeasurementUnit.gram,
          ),
        ],
      );
      when(() => repo.preview('meal')).thenAnswer((_) async => Right(preview));
      when(
        () => repo.createSession('meal'),
      ).thenAnswer((_) async => const Right('session'));
      when(
        () => repo.complete('session', CookMode.exact, consumptions: null),
      ).thenAnswer((_) async => Right(_receipt(100, 100)));
      final container = await _container(repo, pantry);
      addTearDown(container.dispose);
      final controller = container.read(cookingControllerProvider.notifier);
      final reviewed = await controller.previewForItem('meal');
      final chicken = pantry.removeAt(0);
      pantry.add(chicken.copyWith(quantity: changed ? 150 : 200));
      await container.refresh(pantryListControllerProvider.future);

      final result = controller.confirm(
        preview: reviewed,
        mode: CookMode.exact,
        dishName: 'Dish',
      );
      if (changed) {
        await expectLater(result, throwsStateError);
        verifyNever(() => repo.createSession(any()));
      } else {
        expect((await result).changes.single.after, 100);
        verify(() => repo.createSession('meal')).called(1);
      }
    });
  }

  test('an older preview cannot confirm or create a session', () async {
    final repo = _CookingRepository();
    final first = _preview();
    final second = _preview();
    var calls = 0;
    when(
      () => repo.preview('meal'),
    ).thenAnswer((_) async => Right(calls++ == 0 ? first : second));
    final container = await _container(repo, []);
    addTearDown(container.dispose);
    final controller = container.read(cookingControllerProvider.notifier);
    final stale = await controller.previewForItem('meal');
    await controller.previewForItem('meal');
    await expectLater(
      controller.confirm(
        preview: stale,
        mode: CookMode.exact,
        dishName: 'Dish',
      ),
      throwsStateError,
    );
    expect(container.read(pantryListControllerProvider).requireValue, isEmpty);
    verifyNever(() => repo.createSession(any()));
  });

  test('unknown preview cannot be reviewed or create a session', () async {
    final repo = _CookingRepository();
    when(
      () => repo.preview('meal'),
    ).thenAnswer((_) async => Right(_preview(quantity: null)));
    final container = await _container(repo, []);
    addTearDown(container.dispose);
    final controller = container.read(cookingControllerProvider.notifier);
    await expectLater(controller.previewForItem('meal'), throwsStateError);
    expect(container.read(pantryListControllerProvider).requireValue, isEmpty);
    verifyNever(() => repo.createSession(any()));
  });

  test('wire preview rejects absent shortage data and unknown units', () {
    final json = <String, dynamic>{
      'recipe_id': 'recipe',
      'recipe_name': 'Dish',
      'servings': 2.0,
      'scaled_ingredients': <Map<String, dynamic>>[],
      'proposed_deductions': <Map<String, dynamic>>[],
    };
    expect(
      () => CookingPreviewResponseDto.fromJson(json),
      throwsFormatException,
    );
    json['missing_ingredients'] = <Map<String, dynamic>>[];
    json['scaled_ingredients'] = [
      {
        'recipe_ingredient_id': 'ingredient',
        'ingredient_name': 'Chicken',
        'required_quantity': 1,
        'unit': 'mystery',
      },
    ];
    expect(
      () => CookingPreviewResponseDto.fromJson(json).toEntity('meal'),
      throwsFormatException,
    );
  });
}
