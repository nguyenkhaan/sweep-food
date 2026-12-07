import 'package:sweepfood/core/utils/formatters/ingredient_name.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/cart_target.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_list_item.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';

enum MarketAisle { protein, produce, dairy, dry, other }

enum ShoppingSection { needed, picked, transferred, stocked }

MarketAisle _aisle(String category, String name) {
  MarketAisle? match(String s) {
    s = s.toLowerCase();
    if ([
      'gia vị',
      'nước mắm',
      'nước tương',
      'hạt nêm',
      'ngũ cốc',
      'đường',
      'muối',
      'đồ khô',
      'gạo',
      'spice',
      'grain',
      'dầu',
    ].any(s.contains))
      return MarketAisle.dry;
    if (['sữa', 'trứng', 'phô mai', 'dairy', 'egg'].any(s.contains))
      return MarketAisle.dairy;
    if ([
      'thịt',
      'cá',
      'hải sản',
      'thủy sản',
      'thuỷ sản',
      'tôm',
      'mực',
      'gia cầm',
      'meat',
      'fish',
      'seafood',
    ].any(s.contains))
      return MarketAisle.protein;
    if ([
      'rau',
      'lá ',
      'măng',
      'củ',
      'quả',
      'trái',
      'cải',
      'hành',
      'nấm',
      'cà chua',
      'vegetable',
      'produce',
      'fruit',
    ].any(s.contains))
      return MarketAisle.produce;
    return null;
  }

  return match(category) ?? match(name) ?? MarketAisle.other;
}

class ShoppingGroup {
  ShoppingGroup(this.item, this.ids, this.aisle, this.section);
  final ShoppingListItem item;
  final List<String> ids;
  final MarketAisle aisle;
  final ShoppingSection section;
}

List<ShoppingGroup> shoppingGroups(List<ShoppingListItem> lines) {
  final groups =
      <(String, MeasurementUnit, ShoppingSection), List<ShoppingListItem>>{};
  for (final line in lines) {
    final section = line.checked
        ? ShoppingSection.transferred
        : line.picked
        ? ShoppingSection.picked
        : line.alreadyInPantry
        ? ShoppingSection.stocked
        : ShoppingSection.needed;
    final unit = line.unit.isWeight
        ? MeasurementUnit.gram
        : line.unit.isVolume
        ? MeasurementUnit.milliliter
        : line.unit;
    final key = (
      line.ingredientId == null
          ? 'name:${line.name.trim().toLowerCase()}'
          : 'id:${line.ingredientId}',
      unit,
      section,
    );
    (groups[key] ??= []).add(line);
  }
  return [
    for (final entry in groups.entries) _group(entry.key.$3, entry.value),
  ];
}

ShoppingGroup _group(ShoppingSection section, List<ShoppingListItem> lines) {
  final first = lines.first;
  final amount =
      lines.fold(
        0.0,
        (sum, i) => sum + i.quantity * CartTarget.factor(i.unit),
      ) /
      CartTarget.factor(first.unit);
  return ShoppingGroup(
    first.copyWith(
      name: formatIngredientName(first.name),
      quantity: amount,
      checked:
          section == ShoppingSection.picked ||
          section == ShoppingSection.transferred,
      isGenerated: lines.any((i) => i.isGenerated),
      fromDishIds: {for (final i in lines) ...i.fromDishIds}.toList(),
    ),
    [for (final i in lines) i.id],
    _aisle(first.category, first.name),
    section,
  );
}
