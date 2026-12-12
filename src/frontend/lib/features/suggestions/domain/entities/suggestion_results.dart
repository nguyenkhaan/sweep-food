import 'dart:collection';

import 'package:sweepfood/features/suggestions/domain/entities/dish_suggestion.dart';
import 'package:sweepfood/shared/domain/safety_diagnostic.dart';

/// Ranked items and the safety information returned for this request.
class SuggestionResults extends ListBase<DishSuggestion> {
  SuggestionResults(
    List<DishSuggestion> items, {
    this.safetyDiagnostic,
    List<String> warnings = const [],
  }) : warnings = List.unmodifiable(warnings),
       _items = List.unmodifiable(items);

  final List<DishSuggestion> _items;
  final SafetyDiagnostic? safetyDiagnostic;
  final List<String> warnings;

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

extension RecommendationMetadata on List<DishSuggestion>? {
  List<String> get responseWarnings => switch (this) {
    SuggestionResults(:final warnings) => warnings,
    _ => const [],
  };

  SafetyDiagnostic? get blockedDiagnostic => switch (this) {
    SuggestionResults(isEmpty: true, :final safetyDiagnostic) => safetyDiagnostic,
    _ => null,
  };
}
