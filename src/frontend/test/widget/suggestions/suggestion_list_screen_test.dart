// Widget tests for S-01 suggestions list, fit_reasons on cards & S-02 sheet,
// medical disclaimer, and filtered-empty state.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/core/error/failure.dart';
import 'package:sweepfood/core/network/api_paths.dart';
import 'package:sweepfood/core/network/network_providers.dart';
import 'package:sweepfood/core/utils/result.dart';
import 'package:sweepfood/features/dishes/domain/entities/local_dishes.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item.dart';
import 'package:sweepfood/features/pantry/presentation/controllers/pantry_list_controller.dart';
import 'package:sweepfood/features/suggestions/data/datasources/suggestion_remote_data_source.dart';
import 'package:sweepfood/features/suggestions/data/repositories/suggestion_repository_impl.dart';
import 'package:sweepfood/features/suggestions/domain/entities/dish_suggestion.dart';
import 'package:sweepfood/features/suggestions/domain/entities/score_breakdown.dart';
import 'package:sweepfood/features/suggestions/domain/entities/suggestion_request.dart';
import 'package:sweepfood/features/suggestions/presentation/controllers/suggestion_list_controller.dart';
import 'package:sweepfood/features/suggestions/presentation/controllers/suggestion_stock.dart';
import 'package:sweepfood/features/suggestions/presentation/screens/suggestion_list_screen.dart';
import 'package:sweepfood/l10n/app_localizations.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';
import 'package:sweepfood/shared/domain/storage_tier.dart';

import '../../helpers/mocks.dart';
import '../../helpers/test_providers.dart';

class _EmptySuggestionListController extends SuggestionListController {
  @override
  Future<List<DishSuggestion>> build() async => const [];
}

class _ActivePantryListController extends PantryListController {
  @override
  Future<List<PantryItem>> build() async => [
    PantryItem(
      id: 'p-1',
      name: 'Thịt bò',
      category: 'Thịt',
      quantity: 300,
      unit: MeasurementUnit.gram,
      storageTier: StorageTier.fridge,
      addedAt: DateTime(2026, 11, 20),
      source: PantrySource.manual,
      status: PantryItemStatus.active,
    ),
  ];
}

class _RetryPantry extends _ActivePantryListController {
  _RetryPantry(this.isOffline);
  final bool Function() isOffline;

  @override
  Future<List<PantryItem>> build() async {
    if (isOffline()) throw const NetworkFailure();
    return super.build();
  }
}

Future<void> _waitForRankedCards(WidgetTester tester) async {
  final firstDish = find.text('Salad bơ ức gà');
  for (var i = 0; i < 40 && firstDish.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(firstDish, findsOneWidget);
}

void main() {
  testWidgets('a failed pantry load offers retry instead of an empty pantry', (tester) async {
    var offline = true;
    final repo = MockSuggestionRepository();
    registerFallbackValue(const SuggestionRequest());
    when(() => repo.fetch(any())).thenAnswer((call) async {
      final request = call.positionalArguments.single as SuggestionRequest;
      expect(request.pantryItems.single.name, 'Thịt bò');
      return Right([DishSuggestion(
        dish: getLocalDish('d1').copyWith(name: 'Bò xào'),
        breakdown: const ScoreBreakdown(),
      )]);
    });
    await tester.pumpWidget(ProviderScope(
      retry: (_, _) => null,
      overrides: [
        ...confirmedSafetyOverrides(),
        suggestionRepositoryProvider.overrideWithValue(repo),
        aiServiceHealthProvider.overrideWith(
          (_) async => AiServiceHealthDto.fromJson({'status': 'ready'}),
        ),
        suggestionStockProvider.overrideWith((_, _) => null),
        pantryListControllerProvider.overrideWith(() => _RetryPantry(() => offline)),
      ],
      child: MaterialApp(
        locale: const Locale('vi'),
        supportedLocales: AppL10n.supportedLocales,
        localizationsDelegates: AppL10n.localizationsDelegates,
        theme: AppTheme.light,
        home: const SuggestionListScreen(),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Chưa đủ nguyên liệu để gợi ý'), findsNothing);
    expect(find.text('Thử lại'), findsOneWidget);
    verifyNever(() => repo.fetch(any()));
    offline = false;
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(find.text('Bò xào'), findsOneWidget);
  });

  testWidgets('header counts the visible dishes and resets with the filter', (tester) async {
    final repo = MockSuggestionRepository();
    registerFallbackValue(const SuggestionRequest());
    when(() => repo.fetch(any())).thenAnswer((_) async => Right([
      for (var i = 0; i < 7; i++) DishSuggestion(
        dish: getLocalDish('d1').copyWith(id: 'dish-$i', name: 'Món $i'),
        breakdown: const ScoreBreakdown(),
        toBuyCount: 1,
      ),
    ]));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        ...confirmedSafetyOverrides(),
        suggestionRepositoryProvider.overrideWithValue(repo),
        pantryListControllerProvider.overrideWith(_ActivePantryListController.new),
        aiServiceHealthProvider.overrideWith(
          (_) async => AiServiceHealthDto.fromJson({'status': 'ready'}),
        ),
        suggestionStockProvider.overrideWith((_, portion) =>
            SuggestionStock(readyPercent: 40, rescueNames: portion.$1 == 'dish-0' ? ['Cà chua'] : <String>[])),
      ],
      child: MaterialApp(
        locale: const Locale('vi'),
        supportedLocales: AppL10n.supportedLocales,
        localizationsDelegates: AppL10n.localizationsDelegates,
        theme: AppTheme.light,
        home: const SuggestionListScreen(),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('7 món hợp nhất'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Đủ nấu ngay'));
    await tester.pumpAndSettle();
    expect(find.text('0/7 món đủ nấu ngay'), findsOneWidget);
    expect(find.text('Không có kết quả'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Cứu đồ cận hạn'));
    await tester.pumpAndSettle();
    expect(find.text('1/7 món dùng đồ cận hạn'), findsOneWidget);
    expect(find.text('Món 0'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Tất cả'));
    await tester.pumpAndSettle();
    expect(find.textContaining('7 món hợp nhất'), findsOneWidget);
  });

  testWidgets(
    'renders ranked cards with fit_reasons, disclaimer, and opens score-breakdown sheet',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(430, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...confirmedSafetyOverrides(),
            suggestionStockProvider.overrideWith((ref, portion) =>
                portion.$1 == 'd1' ? const SuggestionStock(readyPercent: 40, rescueNames: ['Rau ngổ']) : null),
          ],
          child: MaterialApp(
            locale: const Locale('vi'),
            supportedLocales: AppL10n.supportedLocales,
            localizationsDelegates: AppL10n.localizationsDelegates,
            theme: AppTheme.light,
            home: const SuggestionListScreen(),
          ),
        ),
      );
      await _waitForRankedCards(tester);
      expect(find.text('Canh chua cá lóc'), findsOneWidget);
      expect(find.textContaining('món hợp nhất'), findsOneWidget);
      expect(find.text('Ước tính thiếu 2'), findsOneWidget);
      expect(
        find.text('Gợi ý tham khảo, không thay lời khuyên của bác sĩ'),
        findsOneWidget,
      );
      expect(find.text('Ít muối, hợp người cao huyết áp'), findsOneWidget);
      expect(find.textContaining('Kiểm tra kỹ nhãn'), findsNothing);

      await tester.tap(find.text('Vì sao điểm này?').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Vì sao hợp với hồ sơ của bạn'), findsOneWidget);
      expect(find.text('Giải cứu: Rau ngổ'), findsOneWidget);
      expect(find.text('Đủ 40% nguyên liệu chính'), findsWidgets);
      expect(find.text('Ước tính thiếu 2'), findsWidgets);
    },
  );

  testWidgets(
    'shows filtered empty state without suggesting weaker safety settings',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...confirmedSafetyOverrides(),
            aiServiceHealthProvider.overrideWith(
              (_) async => AiServiceHealthDto.fromJson({'status': 'ready'}),
            ),
            suggestionListControllerProvider.overrideWith(
              _EmptySuggestionListController.new,
            ),
            pantryListControllerProvider.overrideWith(
              _ActivePantryListController.new,
            ),
          ],
          child: MaterialApp(
            locale: const Locale('vi'),
            supportedLocales: AppL10n.supportedLocales,
            localizationsDelegates: AppL10n.localizationsDelegates,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: ThemeMode.dark,
            home: const SuggestionListScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Chưa có món hợp với hồ sơ hiện tại'), findsOneWidget);
      expect(find.text('Xem hồ sơ ăn uống'), findsNothing);
      expect(find.textContaining('giữ thông tin dị ứng chính xác'), findsOneWidget);
      expect(
        find.text('Gợi ý tham khảo, không thay lời khuyên của bác sĩ'),
        findsOneWidget,
      );
    },
  );

  testWidgets('shows the actual blocked restriction and ingredient from the response', (tester) async {
    final api = MockApiClient();
    when(() => api.post(ApiPaths.recommendations, body: any(named: 'body')))
        .thenAnswer((invocation) async => {
          'items': <Object>[],
          'warnings': [
            if ((invocation.namedArguments[#body] as Map).containsKey('alternative_to_recipe_id'))
              'ALLERGEN_CHECK_REQUIRED',
          ],
          'safety_diagnostic': {
            'recipe_id': 'r1',
            'decisions': [
              {
                'restriction_type': 'allergy',
                'restriction': 'peanut',
                'status': 'CONFLICT',
                'reason': 'conflict',
                'ingredient_text': 'Đậu phộng rang',
              },
            ],
          },
        });
    await tester.pumpWidget(ProviderScope(
      overrides: [
        ...confirmedSafetyOverrides(),
        apiClientProvider.overrideWithValue(api),
        aiServiceHealthProvider.overrideWith((_) async => AiServiceHealthDto.fromJson({'status': 'ready'})),
        pantryListControllerProvider.overrideWith(_ActivePantryListController.new),
      ],
      child: MaterialApp(
        locale: const Locale('vi'),
        supportedLocales: AppL10n.supportedLocales,
        localizationsDelegates: AppL10n.localizationsDelegates,
        theme: AppTheme.light,
        home: const SuggestionListScreen(),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Dị ứng Đậu phộng'), findsOneWidget);
    expect(find.text('Đậu phộng rang'), findsOneWidget);
    expect(find.text('1 hạn chế'), findsOneWidget);
    expect(find.textContaining('Kiểm tra kỹ nhãn'), findsNothing);
    final firstRequest = verify(() => api.post(ApiPaths.recommendations, body: captureAny(named: 'body'))).captured.last as Map;
    final action = find.text('Tìm món khác từ cùng tủ');
    await tester.ensureVisible(action);
    await tester.tap(action);
    await tester.pumpAndSettle();
    final nextRequest = verify(() => api.post(ApiPaths.recommendations, body: captureAny(named: 'body'))).captured.single as Map;
    expect(nextRequest['items'], firstRequest['items']);
    expect(nextRequest['alternative_to_recipe_id'], 'r1');
    expect(find.text('Chưa tìm thấy món khác đủ điều kiện'), findsOneWidget);
    expect(find.text('Cần kiểm tra dị ứng'), findsOneWidget);
    await tester.tap(find.text('Cần kiểm tra dị ứng'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Kiểm tra kỹ nhãn'), findsOneWidget);
    await tester.tap(find.text('Đóng'));
    await tester.pumpAndSettle();
    expect(action, findsNothing);
  });
}
