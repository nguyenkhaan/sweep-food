import 'package:sweepfood/core/utils/formatters/ingredient_name.dart';
import 'package:sweepfood/features/pantry/domain/entities/inventory_ledger.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';

enum MovementKind {
  cooking('Đã nấu'),
  intake('Nhập kho'),
  discard('Quá hạn'),
  manual('Chỉnh tay');

  const MovementKind(this.filterLabel);
  final String filterLabel;

  static MovementKind of(LedgerEventType type) => switch (type) {
    LedgerEventType.cookingConsumption => cooking,
    LedgerEventType.initialStock || LedgerEventType.leftoverCreated => intake,
    LedgerEventType.discarded => discard,
    _ => manual,
  };
}

DateTime ledgerDay(DateTime time) {
  final t = time.toLocal();
  return DateTime(t.year, t.month, t.day);
}

class MovementLine {
  const MovementLine(
    this.name,
    this.unit,
    this.before,
    this.change,
    this.after,
  );
  final String name;
  final MeasurementUnit unit;
  final double before, change, after;
  bool get depleted => change < 0 && after.abs() < 1e-9;
}

class MovementEvent {
  const MovementEvent(
    this.id,
    this.time,
    this.kind,
    this.context,
    this.lines, {
    required this.grouped,
    required this.hasQuantity,
    required this.ingredientCount,
  });
  final String id, context;
  final DateTime time;
  final MovementKind kind;
  final bool grouped, hasQuantity;
  final List<MovementLine> lines;
  final int ingredientCount;
}

String _context(InventoryLedgerEntry entry, String? recipeName) =>
    switch (entry.eventType) {
      LedgerEventType.cookingConsumption =>
        recipeName == null ? 'Phiên nấu ăn' : 'Nấu $recipeName',
      LedgerEventType.initialStock =>
        entry.shoppingSessionId != null ? 'Nhập từ Mua sắm' : 'Nhập kho',
      LedgerEventType.manualAdjustment ||
      LedgerEventType.correction => 'Chỉnh tay',
      LedgerEventType.manualConsumption => 'Ghi nhận đã dùng',
      LedgerEventType.discarded => switch (entry.reason?.trim().toLowerCase()) {
        'expired' || 'bỏ do quá hạn' || 'quá hạn' => 'Bỏ do quá hạn',
        _ => 'Bỏ khỏi kho',
      },
      _ => entry.eventType.label,
    };

/// Input may include overlapping pages. Batch IDs identify physical stock, never a cooking session.
Map<DateTime, List<MovementEvent>> inventoryTimeline(
  Iterable<InventoryLedgerEntry> entries, {
  String? batchName,
}) {
  final seen = <String>{};
  final sorted = entries.where((e) => seen.add(e.id)).toList()
    ..sort((a, b) {
      final byTime = b.createdAt.compareTo(a.createdAt);
      return byTime == 0 ? b.id.compareTo(a.id) : byTime;
    });
  final groups = <(DateTime, String), List<InventoryLedgerEntry>>{};
  final windows = <(DateTime, String), (DateTime, String)>{};
  for (final row in sorted) {
    final day = ledgerDay(row.createdAt);
    var key = 'entry:${row.id}';
    if (row.eventType == LedgerEventType.cookingConsumption) {
      if (row.cookingSessionId != null) {
        key = 'cook:${row.cookingSessionId}';
      } else if (row.recipeId != null) {
        final subject = (day, row.recipeId!);
        final window = windows[subject];
        if (window != null &&
            window.$1.difference(row.createdAt) <= const Duration(seconds: 5)) {
          key = window.$2;
        } else {
          windows[subject] = (row.createdAt, key);
        }
      }
    } else if (row.eventType == LedgerEventType.initialStock &&
        row.shoppingSessionId != null) {
      key = 'shop:${row.shoppingSessionId}';
    }
    (groups[(day, key)] ??= []).add(row);
  }
  final days = <DateTime, List<MovementEvent>>{};
  for (final group in groups.entries) {
    final rows = group.value, first = rows.first;
    final byIngredient =
        <(String, MeasurementUnit), List<InventoryLedgerEntry>>{};
    for (final e in rows) {
      final family = e.unit.isWeight
          ? MeasurementUnit.gram
          : e.unit.isVolume
          ? MeasurementUnit.milliliter
          : e.unit;
      (byIngredient[(
                e.ingredientId ?? 'batch:${e.inventoryBatchId}',
                family,
              )] ??=
              [])
          .add(e);
    }
    final lines = <MovementLine>[];
    for (final ingredient in byIngredient.entries) {
      final values = ingredient.value;
      final unit = values.every((e) => e.unit == values.first.unit)
          ? values.first.unit
          : ingredient.key.$2;
      final balances = <String, (double, double)>{};
      var change = 0.0;
      // Newest first: keep last balance and replace first balance per batch, never sum intermediate states.
      for (final e in values) {
        final factor = e.unit == unit ? 1.0 : 1000.0;
        final old = balances[e.inventoryBatchId];
        balances[e.inventoryBatchId] = (
          e.quantityBefore * factor,
          old?.$2 ?? e.quantityAfter * factor,
        );
        change += e.quantityDelta * factor;
      }
      final name =
          values
              .map((r) => r.ingredientName?.trim())
              .nonNulls
              .where((n) => n.isNotEmpty)
              .firstOrNull ??
          batchName ??
          'Nguyên liệu chưa rõ tên';
      lines.add(
        MovementLine(
          formatIngredientName(name),
          unit,
          balances.values.fold(0.0, (n, b) => n + b.$1),
          change,
          balances.values.fold(0.0, (n, b) => n + b.$2),
        ),
      );
    }
    final recipe = rows
        .map((e) => e.recipeName?.trim())
        .nonNulls
        .where((n) => n.isNotEmpty)
        .firstOrNull;
    (days[group.key.$1] ??= []).add(
      MovementEvent(
        group.key.$2,
        first.createdAt.toLocal(),
        MovementKind.of(first.eventType),
        _context(first, recipe),
        lines,
        ingredientCount: byIngredient.keys.map((k) => k.$1).toSet().length,
        grouped:
            rows.length > 1 ||
            first.eventType == LedgerEventType.cookingConsumption,
        hasQuantity: first.eventType.affectsQuantity,
      ),
    );
  }
  return days;
}
