import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sweepfood/core/config/app_config_provider.dart';
import 'package:sweepfood/core/utils/formatters/ingredient_name.dart';
import 'package:sweepfood/features/dishes/domain/entities/recipe_availability.dart';
import 'package:sweepfood/features/dishes/presentation/controllers/dish_detail_controller.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_health.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item.dart';
import 'package:sweepfood/features/pantry/presentation/controllers/pantry_list_controller.dart';

class SuggestionStock {
  const SuggestionStock({
    required this.readyPercent,
    required this.rescueNames,
    this.availability,
  });
  final int? readyPercent;
  final List<String>? rescueNames;
  final RecipeAvailability? availability;

  bool get readyToCook {
    final items = availability?.items.where((i) => !i.isOptional);
    return items != null &&
        items.isNotEmpty &&
        items.every(
          (i) =>
              i.state == AvailabilityState.sufficient &&
              i.missingQuantity == 0 &&
              i.requiredQuantity?.isFinite == true &&
              i.availableQuantity?.isFinite == true,
        );
  }
}

SuggestionStock suggestionStock(
  RecipeAvailability availability,
  Map<String, PantryItem>? batches, {
  int threshold = 3,
}) {
  final names = <String, String>{};
  if (!availability.hasAllocationEvidence ||
      batches == null ||
      availability.items.isEmpty) {
    return SuggestionStock(
      availability: availability,
      readyPercent: availability.mainReadyPercent,
      rescueNames: null,
    );
  }
  for (final allocation in availability.proposedDeductions) {
    final batch = batches[allocation.batchId];
    if (batch == null) {
      return SuggestionStock(
        availability: availability,
        readyPercent: availability.mainReadyPercent,
        rescueNames: null,
      );
    }
    if (!isRescueBatch(batch, threshold: threshold) ||
        !allocation.quantity.isFinite ||
        allocation.quantity <= 0) {
      continue;
    }
    names[pantryIdentity(batch)] = formatIngredientName(batch.name);
  }
  return SuggestionStock(
    availability: availability,
    readyPercent: availability.mainReadyPercent,
    rescueNames: names.values.toList(growable: false),
  );
}

final _batchesByIdProvider = Provider.autoDispose((ref) {
  final pantry = ref.watch(pantryListControllerProvider);
  final items = pantry.asData?.value;
  return items == null || pantry.isLoading || pantry.hasError
      ? null
      : {for (final item in items) item.id: item};
});

final suggestionStockProvider = Provider.autoDispose
    .family<SuggestionStock?, (String, int)>((ref, portion) {
      final availability = ref.watch(recipeAvailabilityProvider(portion));
      if (availability.isLoading || availability.hasError) return null;
      final data = availability.asData?.value;
      return data == null
          ? null
          : suggestionStock(
              data,
              ref.watch(_batchesByIdProvider),
              threshold: ref.watch(appConfigProvider).nearExpiryDays,
            );
    });
