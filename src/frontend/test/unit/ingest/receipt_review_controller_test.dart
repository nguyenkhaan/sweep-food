import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sweepfood/core/error/failure.dart';
import 'package:sweepfood/core/utils/result.dart';
import 'package:sweepfood/features/ingest/domain/entities/parsed_item_draft.dart';
import 'package:sweepfood/features/ingest/domain/entities/scan_job.dart';
import 'package:sweepfood/features/ingest/domain/entities/scan_type.dart';
import 'package:sweepfood/features/ingest/presentation/controllers/receipt_review_controller.dart';
import 'package:sweepfood/features/pantry/data/repositories/pantry_repository_impl.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item_draft.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';
import 'package:sweepfood/shared/domain/storage_tier.dart';

import '../../helpers/ingest_fixtures.dart';
import '../../helpers/mocks.dart';
import '../../helpers/test_providers.dart';

void main() {
  setUpAll(() {
    registerFallbackValue(
      const PantryItemDraft(
        name: 'test',
        category: 'test',
        quantity: 1,
        unit: MeasurementUnit.piece,
        storageTier: StorageTier.fridge,
        source: PantrySource.receiptScan,
      ),
    );
  });

  final job = receiptScanJob();

  group('ReceiptReviewController', () {
    test('seeds store + every line selected by default', () {
      final container = createContainer();
      final state = container.read(receiptReviewControllerProvider(job));

      expect(state.storeName, 'Bách Hóa Xanh');
      expect(state.items, hasLength(6));
      expect(state.selectedCount, 6);
      expect(state.isSelected(0), isTrue);
      expect(state.isSelected(5), isTrue);
    });

    test('toggleItem, selectAll, deselectAll operate properly', () {
      final container = createContainer();
      final notifier = container.read(
        receiptReviewControllerProvider(job).notifier,
      );

      notifier.toggleItem(0);
      expect(
        container.read(receiptReviewControllerProvider(job)).selectedCount,
        5,
      );

      notifier.toggleItem(0);
      expect(
        container.read(receiptReviewControllerProvider(job)).isSelected(0),
        isTrue,
      );

      notifier.deselectAll();
      expect(
        container.read(receiptReviewControllerProvider(job)).selectedCount,
        0,
      );

      notifier.selectAll();
      expect(
        container.read(receiptReviewControllerProvider(job)).selectedCount,
        6,
      );
    });

    test(
      'updateItem and removeItem modify the list + keep selection aligned',
      () {
        final container = createContainer();
        final notifier = container.read(
          receiptReviewControllerProvider(job).notifier,
        );

        notifier.updateItem(
          0,
          const ParsedItemDraft(
            name: 'Cà chua organic',
            category: 'Rau củ',
            quantity: 600,
          ),
        );
        var state = container.read(receiptReviewControllerProvider(job));
        expect(state.items[0].name, 'Cà chua organic');
        expect(state.items[0].quantity, 600);

        notifier.removeItem(0);
        state = container.read(receiptReviewControllerProvider(job));
        expect(state.items, hasLength(5));
        expect(state.items[0].name, 'Trứng gà');
      },
    );

    test('saveSelectedToPantry adds only the selected lines', () async {
      final repo = MockPantryRepository();
      when(() => repo.add(any())).thenAnswer((inv) async {
        final draft = inv.positionalArguments.first as PantryItemDraft;
        return Right(
          PantryItem(
            id: 'id-${draft.name}',
            name: draft.name,
            category: draft.category,
            quantity: draft.quantity,
            unit: draft.unit,
            storageTier: draft.storageTier,
            source: draft.source,
            status: PantryItemStatus.active,
            addedAt: DateTime.now(),
          ),
        );
      });

      final container = createContainer(
        overrides: [pantryRepositoryProvider.overrideWithValue(repo)],
      );
      final notifier =
          container.read(receiptReviewControllerProvider(job).notifier)
            ..deselectAll()
            ..toggleItem(0)
            ..toggleItem(1);

      final saved = await notifier.saveSelectedToPantry();

      expect(saved, hasLength(2));
      expect(saved[0].name, 'Cà chua bi');
      expect(saved[1].name, 'Trứng gà');
      verify(() => repo.add(any())).called(2);
    });

    test('fridge validates selected drafts before any write', () async {
      const fridge = ScanJob(
        id: 'fridge',
        type: ScanType.fridge,
        items: [ParsedItemDraft(name: 'Tomato')],
      );
      final repo = MockPantryRepository();
      final container = createContainer(
        overrides: [pantryRepositoryProvider.overrideWithValue(repo)],
      );
      final controller = container.read(receiptReviewControllerProvider(fridge).notifier);
      await expectLater(controller.saveSelectedToPantry(), throwsA(isA<MissingFridgeDetailsException>()));
      verifyNever(() => repo.add(any(), idempotencyKey: any(named: 'idempotencyKey')));
    });

    test('fridge retry keeps the failed key and excludes saved items', () async {
      const fridge = ScanJob(
        id: 'retry',
        type: ScanType.fridge,
        items: [
          ParsedItemDraft(name: 'Tomato', quantity: 2, mediaUrl: 'tomato.jpg'),
          ParsedItemDraft(name: 'Egg', quantity: 3, mediaUrl: 'egg.jpg'),
        ],
      );
      final repo = MockPantryRepository();
      final keys = <String>[];
      var attempts = 0;
      when(() => repo.add(any(), idempotencyKey: any(named: 'idempotencyKey')))
          .thenAnswer((inv) async {
        final draft = inv.positionalArguments.first as PantryItemDraft;
        expect(draft.mediaUrl, attempts == 0 ? 'tomato.jpg' : 'egg.jpg');
        keys.add(inv.namedArguments[#idempotencyKey] as String);
        attempts++;
        if (attempts == 2) return const Left(NetworkFailure());
        return Right(PantryItem(
          id: draft.name,
          name: draft.name,
          category: draft.category,
          quantity: draft.quantity,
          unit: draft.unit,
          storageTier: draft.storageTier,
          source: draft.source,
          status: PantryItemStatus.active,
          addedAt: DateTime(2026),
        ));
      });
      final container = createContainer(
        overrides: [pantryRepositoryProvider.overrideWithValue(repo)],
      );
      final provider = receiptReviewControllerProvider(fridge);
      final controller = container.read(provider.notifier);
      await expectLater(controller.saveSelectedToPantry(), throwsA(isA<NetworkFailure>()));
      expect(container.read(provider).items.single.name, 'Egg');
      await controller.saveSelectedToPantry();
      expect(keys[0], isNot(keys[1]));
      expect(keys[1], keys[2]);
      expect(container.read(provider).items, isEmpty);
    });

    test('setItemStorageTier updates tier and addItem appends selected draft', () {
      const fridge = ScanJob(
        id: 'tier-and-add',
        type: ScanType.fridge,
        items: [ParsedItemDraft(name: 'Cà chua', quantity: 2)],
      );
      final container = createContainer();
      final provider = receiptReviewControllerProvider(fridge);
      final controller = container.read(provider.notifier);

      controller.setItemStorageTier(0, StorageTier.freezer);
      expect(container.read(provider).items.first.storageTier, StorageTier.freezer);

      controller.addItem(
        const ParsedItemDraft(
          name: 'Hành lá',
          quantity: 100,
          unit: MeasurementUnit.gram,
          storageTier: StorageTier.fridge,
        ),
      );
      final state = container.read(provider);
      expect(state.items, hasLength(2));
      expect(state.items.last.name, 'Hành lá');
      expect(state.isSelected(1), isTrue);
    });
  });
}
