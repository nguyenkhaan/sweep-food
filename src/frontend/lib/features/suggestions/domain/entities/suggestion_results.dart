import 'dart:collection';

import 'package:sweepfood/features/suggestions/domain/entities/dish_suggestion.dart';
import 'package:sweepfood/shared/domain/safety_diagnostic.dart';

/// Ranked items and, when supplied, the explanation for a blocked candidate.
class SuggestionResults extends ListBase<DishSuggestion> {
  SuggestionResults(List<DishSuggestion> items, {this.safetyDiagnostic})
    : _items = List.unmodifiable(items);

  final List<DishSuggestion> _items;
  final SafetyDiagnostic? safetyDiagnostic;

  @override
  int get length => _items.length;

  @override
  set length(int value) => throw UnsupportedError('Immutable results');

  @override
  DishSuggestion operator [](int index) => _items[index];

  @override
  void operator []=(int index, DishSuggestion value) =>
      throw UnsupportedError('Immutable results');
}
