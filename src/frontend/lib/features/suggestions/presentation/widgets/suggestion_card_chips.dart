import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/utils/formatters/ingredient_name.dart';
import 'package:sweepfood/core/widgets/suggestion_card.dart';
import 'package:sweepfood/features/dishes/domain/entities/recipe_availability.dart';
import 'package:sweepfood/features/suggestions/domain/entities/dish_suggestion.dart';
import 'package:sweepfood/features/suggestions/presentation/controllers/suggestion_stock.dart';
import 'package:sweepfood/l10n/app_localizations.dart';

/// Maps a [DishSuggestion] to the chip list of a [SuggestionCard].
///
/// Shared by S-01 (`suggestion_list_screen`) and the H-01 Home preview
/// (`home_screen`) so the two never show different chips for the same dish.
extension SuggestionCardChips on DishSuggestion {
  List<SuggestionChip> cardChips(AppL10n l10n) => [
    (label: statusLabel, tone: SuggestionChipTone.toBuy),
    if (personalizationTier == 'ADAPTABLE')
      (label: l10n.adaptationCardTitle, tone: SuggestionChipTone.toBuy),
    if (toBuyCount > 0)
      (label: l10n.chipToBuy(toBuyCount), tone: SuggestionChipTone.toBuy),
  ];
}

/// Only label measured ingredients. A missing response cannot establish a shortage.
class SuggestionIngredients extends ConsumerWidget {
  const SuggestionIngredients({required this.suggestion, super.key});
  final DishSuggestion suggestion;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (suggestion.id, suggestion.dish.servings);
    final stock = ref.watch(suggestionStockProvider(key));
    final availability = stock?.availability;
    if (availability == null) {
      return const SizedBox.shrink();
    }
    final urgent = stock?.rescueNames ?? const <String>[];
    final ready = <String>{};
    final missing = <String>{};
    for (final item in availability.items.where((i) => i.isChecklistMain)) {
      final name = formatIngredientName(item.name);
      if (item.state == AvailabilityState.sufficient &&
          item.availableQuantity?.isFinite == true) {
        ready.add(name);
      } else if (item.state == AvailabilityState.shortage &&
          (item.missingQuantity ?? 0) > 0) {
        missing.add(name);
      }
    }
    final l10n = context.l10n;
    final lines = [
      if (urgent.isNotEmpty)
        (l10n.stockRescue, urgent)
      else if (ready.isNotEmpty)
        (l10n.stockReady, ready.toList()),
      if (missing.isNotEmpty) (l10n.stockShortage, missing.toList()),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (label, names) in lines)
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.xs),
            child: Text.rich(
              TextSpan(
                style: context.text.bodyMedium,
                children: [
                  TextSpan(
                    text: '$label · ',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  TextSpan(text: names.take(3).join(', ')),
                  if (names.length > 3) TextSpan(text: ' +${names.length - 3}'),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
