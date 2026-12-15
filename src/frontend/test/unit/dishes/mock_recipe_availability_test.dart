import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/core/network/api_paths.dart';
import 'package:sweepfood/core/network/mock_api_client.dart';
import 'package:sweepfood/features/dishes/domain/entities/local_dishes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('scoped shopping does not spend the same batch for two meals', () async {
    final client = MockApiClient(latency: Duration.zero);
    final day = DateTime.now().toUtc().add(const Duration(days: 20)).toIso8601String().substring(0, 10);
    final plan = await client.post(ApiPaths.mealPlans, body: {'starts_on': day, 'ends_on': day});
    await client.post(ApiPaths.inventoryBatches, body: {
      'master_ingredient_id': 'i5', 'quantity': 100, 'unit': 'GRAM',
      'storage_mode': 'REFRIGERATED', 'expires_at': '${day}T16:30:00Z',
    });
    for (final slot in ['BREAKFAST', 'DINNER']) {
      await client.post(ApiPaths.mealPlanItems(plan['id']), body: {
        'recipe_id': 'd1', 'planned_for': day, 'meal_slot': slot, 'servings': 1,
      });
    }
    Future<Map> chicken(String? slot) async {
      final response = await client.post(ApiPaths.shoppingListsPreview, body: {
        'meal_plan_id': plan['id'],
        if (slot != null) 'meal_scope': [{'planned_for': day, 'meal_slot': slot}],
      });
      return (response['items'] as List).whereType<Map>().singleWhere((i) => i['name'] == 'Ức gà');
    }
    expect((await chicken('BREAKFAST'))['missing_quantity'], 0);
    expect((await chicken('DINNER'))['missing_quantity'], 100);
    final week = await chicken(null);
    expect([week['required_quantity'], week['available_quantity'], week['missing_quantity']], [200, 100, 100]);
  });

  test('shopping counts a measured ingredient even without a mock inventory identity', () async {
    final client = MockApiClient(latency: Duration.zero);
    final day = DateTime.now().toUtc().add(const Duration(days: 20)).toIso8601String().substring(0, 10);
    final plan = await client.post(ApiPaths.mealPlans, body: {'starts_on': day, 'ends_on': day});
    await client.post(ApiPaths.mealPlanItems(plan['id']), body: {
      'recipe_id': 'd4', 'planned_for': day, 'meal_slot': 'DINNER', 'servings': 1,
    });
    final response = await client.post(ApiPaths.shoppingListsPreview, body: {'meal_plan_id': plan['id']});
    final items = (response['items'] as List).whereType<Map>();
    expect(items.map((i) => i['name']), unorderedEquals(['Thịt ba chỉ', 'Hành tím']));
    final shallot = items.singleWhere((i) => i['name'] == 'Hành tím');
    expect([shallot['required_quantity'], shallot['available_quantity'], shallot['missing_quantity']], [1, 0, 1]);
  });

  test('mock stock responds to servings and inventory changes', () async {
    final client = MockApiClient(latency: Duration.zero);
    Future<Map<String, dynamic>> chicken(int servings) async {
      final response = await client.post(ApiPaths.recipeAvailability, body: {'recipe_id': 'd1', 'servings': servings}) as Map<String, dynamic>;
      return (response['items'] as List).cast<Map<String, dynamic>>().firstWhere((item) => item['ingredient_name'] == 'Ức gà');
    }
    final two = await chicken(2);
    expect(two['state'], 'sufficient');
    expect(two['required_quantity'], 200);
    expect(two['available_quantity'], 300);
    final four = await chicken(4);
    expect(four['state'], 'shortage');
    expect(four['missing_quantity'], 100);
    await client.post(ApiPaths.inventoryBatchAdjustments('b3'), body: {'quantity_delta': 150});
    final updated = await chicken(4);
    expect(updated['state'], 'sufficient');
    expect(updated['available_quantity'], 450);
  });

  test('all local recipes use their own quantities and identities', () async {
    final client = MockApiClient(latency: Duration.zero);
    Future<List<Map<String, dynamic>>> rows(String id, int servings) async {
      final result = await client.post(ApiPaths.recipeAvailability, body: {'recipe_id': id, 'servings': servings}) as Map<String, dynamic>;
      return (result['items'] as List).cast<Map<String, dynamic>>();
    }
    for (final id in ['d1', 'd2', 'd3', 'd4', 'd5', 'd6']) {
      final recipe = getLocalDish(id);
      final items = await rows(id, recipe.servings);
      expect(items.map((item) => item['ingredient_name']), recipe.ingredients.map((item) => item.name));
      expect(items.map((item) => item['required_quantity']), recipe.ingredients.map((item) => item.quantity));
    }
    final d2 = await rows('d2', 3);
    expect(d2.firstWhere((item) => item['ingredient_name'] == 'Cá lóc')['state'], 'unknown');
    // The seeded bunch expired at local midnight. Only the newly added one can be used.
    expect(d2.firstWhere((item) => item['ingredient_name'] == 'Cải bó xôi')['missing_quantity'], 1);
    await client.post(ApiPaths.inventoryBatches, body: {
      'master_ingredient_id': 'i6', 'quantity': 1, 'unit': 'bo', 'storage_mode': 'REFRIGERATED',
    });
    final fresh = (await rows('d2', 3)).firstWhere((item) => item['ingredient_name'] == 'Cải bó xôi');
    expect([fresh['available_quantity'], fresh['state']], [1, 'sufficient']);
    final d3 = await rows('d3', 2);
    expect(d3.firstWhere((item) => item['ingredient_name'] == 'Trứng gà')['state'], 'sufficient');
    final more = await rows('d3', 8);
    expect(more.firstWhere((item) => item['ingredient_name'] == 'Trứng gà')['missing_quantity'], 2);
    await client.post(ApiPaths.inventoryBatchAdjustments('b6'), body: {'quantity_delta': 3});
    final updated = await rows('d3', 8);
    expect(updated.firstWhere((item) => item['ingredient_name'] == 'Trứng gà')['state'], 'sufficient');
  });

  test('FEFO proposals split stock across batches and ignore unknown optional lines', () async {
    final client = MockApiClient(latency: Duration.zero);
    final created = await client.post(ApiPaths.inventoryBatches, body: {
      'master_ingredient_id': 'i5', 'custom_name': 'Ức gà',
      'quantity': 50, 'unit': 'g', 'storage_mode': 'REFRIGERATED',
      'expires_at': DateTime.now().add(const Duration(days: 1)).toIso8601String(),
    }) as Map<String, dynamic>;
    final result = await client.post(ApiPaths.recipeAvailability, body: {'recipe_id': 'd1', 'servings': 2}) as Map<String, dynamic>;
    expect(result['state'], 'sufficient');
    final lines = (result['proposed_deductions'] as List).cast<Map<String, dynamic>>();
    final chicken = lines.where((line) => line['master_ingredient_id'] == 'i5').toList();
    expect(chicken.map((line) => line['batch_id']), [created['id'], 'b3']);
    expect(chicken.map((line) => line['quantity']), [50, 150]);
    expect(chicken.map((line) => line['recipe_quantity']), [50, 150]);
    expect(lines.any((line) => line['recipe_ingredient_id'] == 'd1-4'), isFalse);
  });

  test('mock completion persists balances and rejects stale or duplicate proposals atomically', () async {
    final client = MockApiClient(latency: Duration.zero);
    Future<Map<String, dynamic>> preview() async => await client.post(
      ApiPaths.recipeAvailability, body: {'recipe_id': 'd1', 'servings': 2},
    ) as Map<String, dynamic>;
    Future<Map<String, dynamic>> stock() async => await client.get(ApiPaths.inventoryBatches) as Map<String, dynamic>;
    final original = await preview();
    final proposal = original['proposed_deductions'] as List;
    final before = await stock();
    await expectLater(
      client.post('/mock/cooking/complete', body: {
        'recipe_id': 'd1', 'servings': 2, 'consumption_mode': 'EXACT',
        'expected_deductions': [...proposal, proposal.first],
      }),
      throwsA(isA<Exception>()),
    );
    expect(await stock(), before);
    await client.post(ApiPaths.inventoryBatchAdjustments('b3'), body: {'quantity_delta': -125});
    final changed = await stock();
    await expectLater(
      client.post('/mock/cooking/complete', body: {
        'recipe_id': 'd1', 'servings': 2, 'consumption_mode': 'EXACT',
        'expected_deductions': proposal,
      }),
      throwsA(isA<Exception>()),
    );
    expect(await stock(), changed);
    await client.post(ApiPaths.inventoryBatchAdjustments('b3'), body: {'quantity_delta': 75});
    final fresh = await preview();
    final completion = await client.post('/mock/cooking/complete', body: {
      'recipe_id': 'd1', 'servings': 2, 'consumption_mode': 'EXACT',
      'expected_deductions': fresh['proposed_deductions'],
    }) as Map<String, dynamic>;
    final updated = (completion['updated_batches'] as List).cast<Map<String, dynamic>>();
    expect(updated.firstWhere((item) => item['id'] == 'b3')['current_quantity'], 50);
    final reloaded = await stock();
    final batches = (reloaded['items'] as List).cast<Map<String, dynamic>>();
    expect(batches.firstWhere((item) => item['id'] == 'b3')['current_quantity'], 50);
  });

  test('half completion consumes half the recipe and unsupported modes do not mutate', () async {
    final client = MockApiClient(latency: Duration.zero);
    final preview = await client.post(ApiPaths.recipeAvailability, body: {'recipe_id': 'd1', 'servings': 2}) as Map<String, dynamic>;
    final request = {
      'recipe_id': 'd1',
      'servings': 2,
      'expected_deductions': preview['proposed_deductions'],
    };
    final before = await client.get(ApiPaths.inventoryBatches);
    await expectLater(
      client.post('/mock/cooking/complete', body: {...request, 'consumption_mode': 'CUSTOM'}),
      throwsA(isA<Exception>()),
    );
    expect(await client.get(ApiPaths.inventoryBatches), before);
    final response = await client.post('/mock/cooking/complete', body: {...request, 'consumption_mode': 'HALF'}) as Map<String, dynamic>;
    final updates = (response['updated_batches'] as List).cast<Map<String, dynamic>>();
    expect(updates.firstWhere((item) => item['id'] == 'b3')['current_quantity'], 200);
  });

  for (final mode in ['CUSTOM', 'USE_ALL_MATCHED']) {
    test('$mode validates selected batches and persists actual consumption', () async {
      final client = MockApiClient(latency: Duration.zero);
      final preview = await client.post(ApiPaths.recipeAvailability, body: {'recipe_id': 'd1', 'servings': 2}) as Map<String, dynamic>;
      final proposal = (preview['proposed_deductions'] as List).cast<Map<String, dynamic>>();
      final selections = [
        for (final line in proposal)
          {
            'recipe_ingredient_id': line['recipe_ingredient_id'],
            'inventory_batch_id': line['batch_id'],
            if (mode == 'CUSTOM') 'quantity': line['quantity'],
          },
      ];
      final request = {
        'recipe_id': 'd1', 'servings': 2, 'consumption_mode': mode,
        'expected_deductions': proposal,
      };
      final original = await client.get(ApiPaths.inventoryBatches);
      final wrongLine = [
        {...selections.first, 'recipe_ingredient_id': 'd1-1'},
        ...selections.skip(1),
      ];
      await expectLater(client.post('/mock/cooking/complete', body: {...request, 'consumptions': wrongLine}), throwsA(isA<Exception>()));
      expect(await client.get(ApiPaths.inventoryBatches), original);
      await expectLater(client.post('/mock/cooking/complete', body: {...request, 'consumptions': [...selections, selections.first]}), throwsA(isA<Exception>()));
      expect(await client.get(ApiPaths.inventoryBatches), original);
      if (mode != 'CUSTOM') {
        await expectLater(client.post('/mock/cooking/complete', body: {...request, 'consumptions': selections.skip(1).toList()}), throwsA(isA<Exception>()));
        expect(await client.get(ApiPaths.inventoryBatches), original);
      }
      await client.post(ApiPaths.inventoryBatchAdjustments('b3'), body: {'quantity_delta': -125});
      final staleStock = await client.get(ApiPaths.inventoryBatches);
      await expectLater(client.post('/mock/cooking/complete', body: {...request, 'consumptions': selections}), throwsA(isA<Exception>()));
      expect(await client.get(ApiPaths.inventoryBatches), staleStock);
      await client.post(ApiPaths.inventoryBatchAdjustments('b3'), body: {'quantity_delta': 125});
      final result = await client.post('/mock/cooking/complete', body: {...request, 'consumptions': selections}) as Map<String, dynamic>;
      final actual = (result['consumptions'] as List).cast<Map<String, dynamic>>();
      final chicken = actual.firstWhere((line) => line['inventory_batch_id'] == 'b3');
      expect(chicken['quantity'], mode == 'CUSTOM' ? 200 : 300);
      final reloaded = await client.get(ApiPaths.inventoryBatches) as Map<String, dynamic>;
      final batch = (reloaded['items'] as List).cast<Map<String, dynamic>>().firstWhere((item) => item['id'] == 'b3');
      expect(batch['current_quantity'], mode == 'CUSTOM' ? 100 : 0);
    });
  }
}
