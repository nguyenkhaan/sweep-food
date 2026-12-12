import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/features/meal_plan/data/models/meal_plan_dto.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item.dart';
import 'package:sweepfood/features/pantry/presentation/controllers/pantry_list_controller.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';
import 'package:sweepfood/shared/domain/storage_tier.dart';

class _Stock extends PantryListController {
  @override
  Future<List<PantryItem>> build() async => [
    for (final source in [PantrySource.cooked, PantrySource.manual])
      PantryItem(
        id: source.name,
        name: source.name,
        category: '',
        quantity: 1,
        unit: MeasurementUnit.piece,
        storageTier: StorageTier.fridge,
        addedAt: DateTime(2026),
        source: source,
        status: PantryItemStatus.active,
      ),
  ];
}

void main() {
  test(
    'cooked filter uses source, can search and reset back to storage',
    () async {
      final container = ProviderContainer(
        overrides: [pantryListControllerProvider.overrideWith(_Stock.new)],
      );
      addTearDown(container.dispose);
      container.listen(pantryListViewProvider, (_, _) {});
      await container.read(pantryListControllerProvider.future);
      final filter = container.read(pantryFilterControllerProvider.notifier);
      filter.showCooked();
      expect(
        container.read(pantryListViewProvider).single.source,
        PantrySource.cooked,
      );
      filter.setQuery('manual');
      expect(container.read(pantryListViewProvider), isEmpty);
      filter.setQuery('');
      filter.setTier(StorageTier.fridge);
      expect(container.read(pantryListViewProvider), hasLength(2));
    },
  );

  test('plan uses recipe media and falls back for legacy responses', () {
    final json = <String, dynamic>{
      'id': 'm',
      'recipe_id': 'r',
      'meal_slot': 'DINNER',
      'planned_for': '2026-12-13',
      'servings': 2,
    };
    expect(
      MealPlanItemDto.fromJson(
        json,
      ).toEntity(dishImageUrl: 'local').dishImageUrl,
      'local',
    );
    json['media_url'] = 'https://example.org/r.webp';
    expect(
      MealPlanItemDto.fromJson(json).toEntity().dishImageUrl,
      json['media_url'],
    );
  });
}
