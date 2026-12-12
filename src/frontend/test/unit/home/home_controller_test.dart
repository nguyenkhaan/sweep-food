import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sweepfood/core/error/failure.dart';
import 'package:sweepfood/core/utils/result.dart';
import 'package:sweepfood/features/home/presentation/controllers/home_controller.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item.dart';
import 'package:sweepfood/features/pantry/presentation/controllers/pantry_list_controller.dart';
import 'package:sweepfood/features/reports/data/repositories/report_repository_impl.dart';
import 'package:sweepfood/features/reports/domain/entities/waste_reduction_summary.dart';
import 'package:sweepfood/features/reports/domain/repositories/report_repository.dart';
import 'package:sweepfood/features/suggestions/domain/entities/dish_suggestion.dart';
import 'package:sweepfood/features/suggestions/presentation/controllers/suggestion_list_controller.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';
import 'package:sweepfood/shared/domain/storage_tier.dart';

class _Reports extends Mock implements ReportRepository {}

class _Pantry extends PantryListController {
  @override
  Future<List<PantryItem>> build() async => [
    PantryItem(
      id: 'tomato',
      name: 'Cà chua',
      category: '',
      quantity: 500,
      unit: MeasurementUnit.gram,
      storageTier: StorageTier.fridge,
      addedAt: DateTime(2026),
      source: PantrySource.manual,
      status: PantryItemStatus.active,
    ),
  ];
}

class _Filtered extends SuggestionListController {
  @override
  Future<List<DishSuggestion>> build() =>
      throw StateError('unexpected filtered request');
}

void main() {
  late _Reports reports;
  setUp(() {
    reports = _Reports();
    when(
      () => reports.wasteReduction(ReportPeriod.month),
    ).thenAnswer((_) async => const Left(NetworkFailure()));
  });

  ProviderContainer makeContainer(Future<List<DishSuggestion>> result) {
    final container = ProviderContainer(
      overrides: [
        pantryListControllerProvider.overrideWith(_Pantry.new),
        pantrySuggestionsProvider.overrideWith((_) => result),
        suggestionListControllerProvider.overrideWith(() => _Filtered()),
        reportRepositoryProvider.overrideWithValue(reports),
      ],
    );
    final subscription = container.listen(homeDashboardProvider, (_, _) {});
    addTearDown(() {
      subscription.close();
      container.dispose();
    });
    return container;
  }

  test('ingredient prompts do not filter dashboard suggestions', () async {
    final container = makeContainer(Future.value(const []));
    await container.read(homeDashboardProvider.future);
    container
        .read(suggestionFilterControllerProvider.notifier)
        .setPrompt('tomato');
    await container.pump();
    await container.pump();
    expect(container.read(suggestionFilterControllerProvider).prompt, 'tomato');
    final dashboard = await container.read(homeDashboardProvider.future);
    expect(dashboard.suggestions.requireValue, isEmpty);
  });

  test(
    'pending recommendations do not block pantry data and an empty response stays successful',
    () async {
      final result = Completer<List<DishSuggestion>>();
      final container = makeContainer(result.future);
      final loading = await container
          .read(homeDashboardProvider.future)
          .timeout(const Duration(seconds: 2));
      expect(loading.ingredientCount, 1);
      expect(loading.suggestions.isLoading, isTrue);
      result.complete(const []);
      await container.pump();
      final loaded = await container.read(homeDashboardProvider.future);
      expect(loaded.suggestions, const AsyncData<List<DishSuggestion>>([]));
    },
  );

  test('API failure remains an error while the pantry stays visible', () async {
    final result = Completer<List<DishSuggestion>>();
    final container = makeContainer(result.future);
    await container.read(homeDashboardProvider.future);
    result.completeError(const ServerFailure(), StackTrace.empty);
    await container.pump();
    final dashboard = await container.read(homeDashboardProvider.future);
    expect(dashboard.ingredientCount, 1);
    expect(dashboard.suggestions.hasError, isTrue);
    expect(dashboard.suggestions.error, isA<ServerFailure>());
    expect(dashboard.suggestions.hasValue, isFalse);
  });
}
