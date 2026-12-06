import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/core/utils/result.dart';
import 'package:sweepfood/features/pantry/data/repositories/pantry_repository_impl.dart';
import 'package:sweepfood/features/pantry/domain/entities/inventory_ledger.dart';
import 'package:sweepfood/features/pantry/domain/repositories/pantry_repository.dart';
import 'package:sweepfood/features/pantry/presentation/screens/inventory_ledger_screen.dart';
import 'package:sweepfood/l10n/app_localizations.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';
import 'package:sweepfood/shared/domain/paginated.dart';

class _Repository extends Fake implements PantryRepository {
  _Repository(this.pages);
  final List<List<InventoryLedgerEntry>> pages;

  @override
  Future<Result<Paginated<InventoryLedgerEntry>>> ledger({
    String? batchId, LedgerEventType? eventType, int page = 1,
  }) async => Right(Paginated(
    items: pages[page - 1], page: page,
    nextPage: page < pages.length ? page + 1 : null,
  ));
}

void main() {
  final day = DateTime.now();
  InventoryLedgerEntry row(String id, int offset, LedgerEventType type) =>
      InventoryLedgerEntry(
        id: id,
        inventoryBatchId: id,
        ingredientId: 'herb',
        ingredientName: 'Rau ngổ (ngò om)',
        cookingSessionId: type == LedgerEventType.cookingConsumption
            ? 's'
            : null,
        recipeName: 'Canh chua',
        eventType: type,
        quantityBefore: 15,
        quantityDelta: -15,
        quantityAfter: 0,
        unit: MeasurementUnit.gram,
        createdAt: DateTime(day.year, day.month, day.day + offset, 10),
        reason: 'Cooking session completion',
      );
  Future<void> show(
    WidgetTester t,
    List<List<InventoryLedgerEntry>> pages,
  ) async {
    final repo = _Repository(pages);
    await t.pumpWidget(
      ProviderScope(
        overrides: [pantryRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp(
          theme: AppTheme.dark,
          localizationsDelegates: AppL10n.localizationsDelegates,
          supportedLocales: AppL10n.supportedLocales,
          home: const InventoryLedgerScreen(),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets(
    'complete split session before rendering; expand, collapse, filter across older pages',
    (t) async {
      await show(t, [
        [row('a', 0, LedgerEventType.cookingConsumption)],
        [
          row('b', 0, LedgerEventType.cookingConsumption),
          row('c', -1, LedgerEventType.discarded),
        ],
        [row('d', -2, LedgerEventType.manualAdjustment)],
      ]);
      expect(find.text('Nấu Canh chua'), findsOneWidget);
      expect(find.textContaining('HÔM NAY'), findsOneWidget);
      await t.tap(find.text('Nấu Canh chua'));
      await t.pumpAndSettle();
      expect(find.text('−30 g'), findsOneWidget);
      expect(find.textContaining('ngò om'), findsNothing);
      expect(find.textContaining('Cooking session completion'), findsNothing);
      await t.tap(find.text('Nấu Canh chua'));
      await t.pumpAndSettle();
      expect(find.text('−30 g'), findsNothing);
      await t.tap(find.text('Quá hạn'));
      await t.pumpAndSettle();
      expect(find.textContaining('HÔM QUA'), findsOneWidget);
      expect(find.textContaining('Bỏ khỏi kho'), findsOneWidget);
      await t.tap(find.text('Nhập kho'));
      await t.pumpAndSettle();
      expect(find.text('Không có biến động nào trong mục này'), findsOneWidget);
    },
  );
  testWidgets('untouched pantry has its own empty state', (t) async {
    await show(t, [[]]);
    expect(find.text('Chưa có lịch sử biến động kho'), findsOneWidget);
  });
}
