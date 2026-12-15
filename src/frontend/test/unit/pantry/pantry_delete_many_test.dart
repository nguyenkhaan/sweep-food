import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sweepfood/core/error/failure.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/features/pantry/data/repositories/pantry_repository_impl.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_summary.dart';
import 'package:sweepfood/features/pantry/presentation/controllers/pantry_list_controller.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';
import 'package:sweepfood/shared/domain/paginated.dart';
import 'package:sweepfood/shared/domain/storage_tier.dart';

import '../../helpers/mocks.dart';
import '../../helpers/test_providers.dart';

void main() {
  PantryItem makeItem(String id, String name) => PantryItem(
    id: id,
    name: name,
    category: 'Rau',
    quantity: 100,
    unit: MeasurementUnit.gram,
    storageTier: StorageTier.fridge,
    addedAt: DateTime(2026, 12, 15),
    source: PantrySource.manual,
    status: PantryItemStatus.active,
  );

  test('deleteMany removes all succeeded items and keeps failed items', () async {
    final repo = MockPantryRepository();
    final items = [
      makeItem('id-1', 'Cải xanh'),
      makeItem('id-2', 'Cà chua'),
      makeItem('id-3', 'Hành lá'),
    ];
    when(() => repo.list()).thenAnswer(
      (_) async => Right(Paginated(items: items, total: 3, page: 1)),
    );
    when(() => repo.summary()).thenAnswer(
      (_) async => const Right(
        PantrySummary(
          totalCount: 3,
          countByTier: {},
          nearExpiry: [],
          wasteReductionCount: 0,
        ),
      ),
    );
    when(() => repo.delete('id-1')).thenAnswer((_) async => const Right(null));
    when(() => repo.delete('id-2')).thenAnswer(
      (_) async => const Left(NetworkFailure()),
    );
    when(() => repo.delete('id-3')).thenAnswer((_) async => const Right(null));

    final container = ProviderContainer(
      overrides: [
        ...confirmedSafetyOverrides(),
        pantryRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(container.dispose);
    container.listen(pantryListControllerProvider, (_, _) {});

    await container.read(sessionControllerProvider.future);
    final loaded = await container.read(pantryListControllerProvider.future);
    expect(loaded, hasLength(3));

    final res = await container
        .read(pantryListControllerProvider.notifier)
        .deleteMany(['id-1', 'id-2', 'id-3', 'id-1']);

    expect(res.deletedCount, 2);
    expect(res.failedCount, 1);
    final remaining = container.read(pantryListControllerProvider).requireValue;
    expect(remaining.map((i) => i.id), ['id-2']);
    verify(() => repo.delete('id-1')).called(1);
    verify(() => repo.delete('id-2')).called(1);
    verify(() => repo.delete('id-3')).called(1);
  });
}
