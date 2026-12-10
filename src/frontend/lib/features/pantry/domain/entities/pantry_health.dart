import 'package:sweepfood/features/pantry/domain/entities/pantry_item.dart';
import 'package:sweepfood/shared/domain/storage_tier.dart';

/// Priority order also assigns an ingredient with several batches to one bucket.
enum PantryHealth {
  soon('Sắp hạn'),
  fresh('Còn tươi'),
  dry('Khô / không hạn');

  const PantryHealth(this.label);
  final String label;

  static PantryHealth of(PantryItem item) {
    final days = item.daysUntilExpiry;
    if (days != null && days <= 2) return soon;
    if (days == null || item.storageTier == StorageTier.pantryShelf) return dry;
    return fresh;
  }
}

/// Same local calendar window on Home and Suggestions; expired stock isn't usable.
bool isRescueBatch(PantryItem item) {
  final days = item.daysUntilExpiry;
  return item.status == PantryItemStatus.active && item.quantity > 0 &&
      days != null && days >= 0 && days <= 2;
}

String pantryIdentity(PantryItem item) => item.ingredientId?.isNotEmpty == true
    ? 'ingredient:${item.ingredientId}'
    : 'batch:${item.id}';

Map<String, PantryHealth> pantryHealthGroups(Iterable<PantryItem> items) {
  final groups = <String, PantryHealth>{};
  for (final item in items.where(
    (i) => i.status == PantryItemStatus.active && i.quantity > 0,
  )) {
    final key = pantryIdentity(item), bucket = PantryHealth.of(item);
    if (bucket.index < (groups[key]?.index ?? PantryHealth.values.length)) {
      groups[key] = bucket;
    }
  }
  return groups;
}
