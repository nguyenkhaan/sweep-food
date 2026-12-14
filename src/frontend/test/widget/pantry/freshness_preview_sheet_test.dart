import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/core/network/api_client.dart';
import 'package:sweepfood/core/network/api_paths.dart';
import 'package:sweepfood/core/network/network_providers.dart';
import 'package:sweepfood/features/pantry/domain/entities/freshness_estimate.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item.dart';
import 'package:sweepfood/features/pantry/presentation/controllers/freshness_controller.dart';
import 'package:sweepfood/features/pantry/presentation/widgets/fresh_check_sheet.dart';
import 'package:sweepfood/features/pantry/presentation/widgets/freshness_preview_sheet.dart';
import 'package:sweepfood/l10n/app_localizations.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';
import 'package:sweepfood/shared/domain/storage_tier.dart';

class _MockApiClient extends Mock implements ApiClient {}

Map<String, dynamic> _questions() => {
  'kb_version': '0.3.0',
  'freshcheck_ingredient_id': 'rau_muong',
  'archetype_id': 'leafy',
  'questions': [
    {
      'axis': 'appearance',
      'question_vi': 'Lá có còn tươi không?',
      'options': [
        {'value': 'fresh', 'label_vi': 'Tươi'},
        {'value': 'wilted', 'label_vi': 'Héo'},
        {
          'value': 'not_observed',
          'label_vi': 'Chưa quan sát / không quan sát được',
        },
      ],
      'default': 'fresh',
    },
  ],
};

Map<String, dynamic> _twoQuestions({String version = '0.3.0'}) => {
  ..._questions(),
  'kb_version': version,
  'questions': [
    {
      'axis': 'appearance',
      'question_vi': 'Bề mặt có dấu hiệu gì?',
      'options': [
        {'value': 'mold', 'label_vi': 'Có mốc'},
        {'value': 'fresh', 'label_vi': 'Bình thường'},
      ],
    },
    {
      'axis': 'smell',
      'question_vi': 'Mùi có gì khác thường?',
      'options': [
        {'value': 'normal', 'label_vi': 'Không thấy khác thường'},
      ],
    },
  ],
};

PantryItem _printedBatch() => PantryItem(
  id: 'batch-1',
  name: 'Thịt',
  category: 'Thịt',
  quantity: 1,
  unit: MeasurementUnit.gram,
  storageTier: StorageTier.fridge,
  addedAt: DateTime(2026, 9, 1),
  expiryDate: DateTime(2030, 1, 1),
  source: PantrySource.labelScan,
  status: PantryItemStatus.active,
  ingredientId: 'ing-1',
);

Future<void> _openBatch(
  WidgetTester tester,
  ProviderContainer container,
  PantryItem item,
) async {
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: const Locale('vi'),
        supportedLocales: AppL10n.supportedLocales,
        localizationsDelegates: AppL10n.localizationsDelegates,
        theme: AppTheme.light,
        home: Scaffold(body: FreshCheckSheet(item: item)),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Map<String, dynamic> _preview({required bool blocked}) => {
  'blocked': blocked,
  'tier': blocked ? 'tier_4_spoiled' : 'tier_1_fresh',
  'remaining_days_min': blocked ? null : 3,
  'remaining_days_max': blocked ? null : 3,
  'reasons_vi': blocked ? ['Có dấu hiệu hỏng'] : <String>[],
  'storage_tips_vi': <String>[],
  'expires_at': blocked ? '2026-09-01T00:00:00Z' : '2026-09-04T00:00:00Z',
};

/// Opens the sheet; the returned notifier receives the accepted estimate.
Future<ValueNotifier<FreshnessEstimate?>> _open(
  WidgetTester tester,
  _MockApiClient api, {
  VoidCallback? onDiscard,
}) async {
  final accepted = ValueNotifier<FreshnessEstimate?>(null);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [apiClientProvider.overrideWithValue(api)],
      child: MaterialApp(
        locale: const Locale('vi'),
        supportedLocales: AppL10n.supportedLocales,
        localizationsDelegates: AppL10n.localizationsDelegates,
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                accepted.value = await FreshnessPreviewSheet.show(
                  context,
                  masterIngredientId: 'ing-1',
                  itemName: 'Rau muống',
                  storageTier: StorageTier.fridge,
                  onDiscard: onDiscard,
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return accepted;
}

void main() {
  late _MockApiClient api;

  setUp(() {
    api = _MockApiClient();
    when(
      () => api.get(ApiPaths.freshnessQuestions, query: any(named: 'query')),
    ).thenAnswer((_) async => _questions());
  });

  testWidgets('previews the expiry and returns the accepted answers', (
    tester,
  ) async {
    when(() => api.get(ApiPaths.freshnessQuestions, query: any(named: 'query')))
        .thenAnswer((_) async => {
          ..._questions(),
          'storage_guide': {'REFRIGERATED': '3–5 ngày', 'source': 'Nguồn hướng dẫn'},
        });
    when(
      () => api.post(ApiPaths.freshnessPreview, body: any(named: 'body')),
    ).thenAnswer((_) async => {
      ..._preview(blocked: false), 'tier': 'tier_2_acceptable', 'score': 7.5,
    });

    final accepted = await _open(tester, api);
    await tester.tap(find.text('Héo'));
    await tester.pump();
    await tester.tap(find.text('Xem kết quả'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Hạn ước tính của lô: 04/09/2026'), findsOneWidget);
    expect(find.textContaining('3–5 ngày'), findsNothing);
    expect(find.textContaining('7.5/10'), findsNothing);
    expect(find.textContaining('tier_2_acceptable'), findsNothing);
    await tester.ensureVisible(find.text('Vì sao có hạn này?'));
    await tester.tap(find.text('Vì sao có hạn này?'));
    await tester.pumpAndSettle();
    expect(find.textContaining('3–5 ngày'), findsOneWidget);
    expect(find.text('Nguồn hướng dẫn'), findsOneWidget);
    expect(find.textContaining('7.5/10'), findsOneWidget);
    final sent =
        verify(
              () => api.post(
                ApiPaths.freshnessPreview,
                body: captureAny(named: 'body'),
              ),
            ).captured.single
            as Map<String, dynamic>;
    expect(sent['master_ingredient_id'], 'ing-1');
    expect(sent['storage_mode'], 'REFRIGERATED');
    expect(sent['answers'], {'appearance': 'wilted'});

    await tester.ensureVisible(find.text('Dùng hạn 04/09'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dùng hạn 04/09'));
    await tester.pumpAndSettle();

    expect(find.byType(FreshnessPreviewSheet), findsNothing);
    expect(accepted.value?.answers, {'appearance': 'wilted'});
    expect(accepted.value?.expiresAt.toUtc(), DateTime.utc(2026, 9, 4));
  });

  testWidgets('a hard-stop result cannot be accepted as an expiry', (
    tester,
  ) async {
    when(
      () => api.post(ApiPaths.freshnessPreview, body: any(named: 'body')),
    ).thenAnswer((_) async => _preview(blocked: true));

    var discarded = false;
    final accepted = await _open(tester, api, onDiscard: () => discarded = true);
    await tester.tap(find.text('Tươi'));
    await tester.pump();
    await tester.tap(find.text('Xem kết quả'));
    await tester.pumpAndSettle();

    expect(find.text('Không nên sử dụng: có dấu hiệu hư hỏng'), findsOneWidget);
    expect(find.textContaining('Dùng hạn '), findsNothing);
    expect(find.text('Sửa câu trả lời'), findsOneWidget);
    await tester.ensureVisible(find.text('Bỏ món này, không nhập kho'));
    await tester.tap(find.text('Bỏ món này, không nhập kho'));
    await tester.pumpAndSettle();
    expect(discarded, isTrue);
    expect(find.byType(FreshnessPreviewSheet), findsNothing);
    expect(accepted.value, isNull);
  });

  testWidgets(
    'a single spoilage observation reaches preview without defaults',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      when(
        () => api.get(ApiPaths.freshnessQuestions, query: any(named: 'query')),
      ).thenAnswer((_) async => _twoQuestions());
      when(
        () => api.post(ApiPaths.freshnessPreview, body: any(named: 'body')),
      ).thenAnswer((_) async => _preview(blocked: true));
      await _open(tester, api);
      await tester.tap(find.text('Có mốc'));
      await tester.pump();
      await tester.tap(find.text('Xem kết quả sớm'));
      await tester.pumpAndSettle();
      final sent =
          verify(
                () => api.post(
                  ApiPaths.freshnessPreview,
                  body: captureAny(named: 'body'),
                ),
              ).captured.single
              as Map<String, dynamic>;
      expect(sent['answers'], {'appearance': 'mold'});
      expect(
        find.text('Không nên sử dụng: có dấu hiệu hư hỏng'),
        findsOneWidget,
      );
    },
  );

  testWidgets('printed expiry does not hide a partial spoilage assessment', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    when(
      () => api.get(ApiPaths.freshnessQuestions, query: any(named: 'query')),
    ).thenAnswer((_) async => _twoQuestions());
    when(
      () => api.post(
        ApiPaths.freshnessAssessment('batch-1'),
        body: any(named: 'body'),
        headers: any(named: 'headers'),
      ),
    ).thenAnswer(
      (_) async => {
        ..._preview(blocked: true),
        'assessment_id': 'assessment-1',
        'batch_id': 'batch-1',
      },
    );
    final container = ProviderContainer(
      overrides: [apiClientProvider.overrideWithValue(api)],
    );
    addTearDown(container.dispose);
    final item = _printedBatch();
    await _openBatch(tester, container, item);
    await tester.tap(find.text('Có mốc'));
    await tester.pump();
    await tester.tap(find.text('Xem kết quả sớm'));
    await tester.pumpAndSettle();
    final sent =
        verify(
              () => api.post(
                ApiPaths.freshnessAssessment('batch-1'),
                body: captureAny(named: 'body'),
                headers: any(named: 'headers'),
              ),
            ).captured.single
            as Map<String, dynamic>;
    expect(sent['answers'], {'appearance': 'mold'});
    expect(find.text('KHÔNG NÊN SỬ DỤNG'), findsOneWidget);
    expect(item.expiryDate, DateTime(2030, 1, 1));
  });

  testWidgets('a refreshed questionnaire discards a pending old assessment', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var version = 'old';
    when(
      () => api.get(ApiPaths.freshnessQuestions, query: any(named: 'query')),
    ).thenAnswer((_) async => _twoQuestions(version: version));
    final pending = Completer<dynamic>();
    when(
      () => api.post(
        ApiPaths.freshnessAssessment('batch-1'),
        body: any(named: 'body'),
        headers: any(named: 'headers'),
      ),
    ).thenAnswer((_) => pending.future);
    final container = ProviderContainer(
      overrides: [apiClientProvider.overrideWithValue(api)],
    );
    addTearDown(container.dispose);
    await _openBatch(tester, container, _printedBatch());
    await tester.tap(find.text('Có mốc'));
    await tester.pump();
    await tester.tap(find.text('Xem kết quả sớm'));
    await tester.pump();
    version = 'new';
    container.invalidate(freshnessQuestionsProvider('ing-1'));
    await tester.pump();
    await tester.pump();
    pending.complete({
      ..._preview(blocked: true),
      'assessment_id': 'old-result',
      'batch_id': 'batch-1',
    });
    await tester.pumpAndSettle();
    expect(find.text('KHÔNG NÊN SỬ DỤNG'), findsNothing);
    expect(find.text('Tiếp theo'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
  });

  testWidgets('changing ingredient clears answers even when axes are shared', (
    tester,
  ) async {
    final ingredient = ValueNotifier('ing-1');
    addTearDown(ingredient.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(api)],
        child: MaterialApp(
          locale: const Locale('vi'),
          supportedLocales: AppL10n.supportedLocales,
          localizationsDelegates: AppL10n.localizationsDelegates,
          theme: AppTheme.light,
          home: Scaffold(
            body: ValueListenableBuilder<String>(
              valueListenable: ingredient,
              builder: (_, id, _) => FreshnessPreviewSheet(
                masterIngredientId: id,
                itemName: id,
                storageTier: StorageTier.fridge,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tươi'));
    await tester.pump();
    ingredient.value = 'ing-2';
    await tester.pumpAndSettle();
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    verifyNever(
      () => api.post(ApiPaths.freshnessPreview, body: any(named: 'body')),
    );
  });

  testWidgets('requires an explicit observation before requesting a preview', (
    tester,
  ) async {
    await _open(tester, api);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    verifyNever(
      () => api.post(ApiPaths.freshnessPreview, body: any(named: 'body')),
    );
  });

  testWidgets(
    'unknown is sent explicitly and blocked data is not called unsafe',
    (tester) async {
      when(
        () => api.post(ApiPaths.freshnessPreview, body: any(named: 'body')),
      ).thenAnswer(
        (_) async => {
          'blocked': true,
          'reasons_vi': ['Chưa đủ quan sát'],
          'storage_tips_vi': <String>[],
        },
      );
      await _open(tester, api);
      await tester.tap(find.text('Không quan sát được'));
      await tester.pump();
      await tester.tap(find.text('Xem kết quả'));
      await tester.pumpAndSettle();
      final sent =
          verify(
                () => api.post(
                  ApiPaths.freshnessPreview,
                  body: captureAny(named: 'body'),
                ),
              ).captured.single
              as Map<String, dynamic>;
      expect(sent['answers'], {'appearance': 'not_observed'});
      expect(find.text('Chưa thể đánh giá đầy đủ'), findsOneWidget);
      expect(find.text('Không nên sử dụng'), findsNothing);
      expect(find.textContaining('Dùng hạn '), findsNothing);
    },
  );

  testWidgets(
    'quality-only result offers assessment details but no date',
    (tester) async {
      when(
        () => api.post(ApiPaths.freshnessPreview, body: any(named: 'body')),
      ).thenAnswer(
        (_) async => {
          'blocked': false,
          'tier': 'tier_2',
          'score': 7.0,
          'reasons_vi': <String>[],
          'storage_tips_vi': <String>[],
          'expires_at': null,
        },
      );
      await _open(tester, api);
      await tester.tap(find.text('Tươi'));
      await tester.pump();
      await tester.tap(find.text('Xem kết quả'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('chưa đủ cơ sở để ước tính hạn sử dụng'),
        findsOneWidget,
      );
      await tester.tap(find.text('Chi tiết đánh giá'));
      await tester.pumpAndSettle();
      expect(find.textContaining('7.0/10'), findsOneWidget);
      expect(find.textContaining('Dùng hạn '), findsNothing);
    },
  );

  group('"Khác" free-text answer', () {
    setUp(() {});

    testWidgets(
      'is sent as other_answers and carried into the accepted estimate',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 1400));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        when(
          () => api.post(ApiPaths.freshnessPreview, body: any(named: 'body')),
        ).thenAnswer((_) async => _preview(blocked: false));

        final accepted = await _open(tester, api);
        await tester.tap(find.text('Khác...'));
        await tester.pump();
        await tester.enterText(find.byType(TextField), 'Lá hơi vàng ở mép');
        await tester.pump();
        await tester.tap(find.text('Xem kết quả'));
        await tester.pumpAndSettle();

        final sent =
            verify(
                  () => api.post(
                    ApiPaths.freshnessPreview,
                    body: captureAny(named: 'body'),
                  ),
                ).captured.single
                as Map<String, dynamic>;
        expect(sent['answers'], isEmpty);
        expect(sent['other_answers'], {'appearance': 'Lá hơi vàng ở mép'});

        await tester.tap(find.text('Dùng hạn 04/09'));
        await tester.pumpAndSettle();
        expect(accepted.value?.answers, isEmpty);
        expect(accepted.value?.otherAnswers, {
          'appearance': 'Lá hơi vàng ở mép',
        });
      },
    );

    testWidgets('an off-topic answer shows the backend message under the box', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(800, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final request = RequestOptions(path: ApiPaths.freshnessPreview);
      when(
        () => api.post(ApiPaths.freshnessPreview, body: any(named: 'body')),
      ).thenThrow(
        DioException(
          requestOptions: request,
          response: Response<dynamic>(
            requestOptions: request,
            statusCode: 422,
            data: {
              'status_code': 422,
              'detail': 'vui lòng trả lời liên quan tới câu hỏi',
              'path': '/api/freshness/previews',
              'code': 'FRESHCHECK_OTHER_ANSWER_NEEDS_CLARIFICATION',
              'axes': [
                {
                  'axis': 'appearance',
                  'reason': 'irrelevant',
                  'question_vi': 'Lá có còn tươi không?',
                  'message_vi': 'vui lòng trả lời liên quan tới câu hỏi',
                },
              ],
            },
          ),
        ),
      );

      await _open(tester, api);
      await tester.tap(find.text('Khác...'));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'Hôm nay trời đẹp');
      await tester.pump();
      await tester.tap(find.text('Xem kết quả'));
      await tester.pumpAndSettle();

      const message = 'vui lòng trả lời liên quan tới câu hỏi';
      expect(find.text(message), findsOneWidget);
      expect(find.textContaining('Hạn ước tính của lô:'), findsNothing);
      expect(find.text('Xem kết quả'), findsOneWidget); // can retry
      expect(
        tester.getTopLeft(find.text(message)).dy,
        greaterThan(tester.getBottomLeft(find.byType(EditableText)).dy),
      );

      // Editing the answer clears the stale message.
      await tester.enterText(find.byType(TextField), 'Lá còn xanh');
      await tester.pump();
      expect(find.text(message), findsNothing);
    });

    testWidgets('an empty description is stopped before any request', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(800, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await _open(tester, api);
      await tester.tap(find.text('Khác...'));
      await tester.pump();
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      verifyNever(
        () => api.post(ApiPaths.freshnessPreview, body: any(named: 'body')),
      );
    });
  });

  testWidgets(
    'switching storage tier inside FreshnessPreviewSheet updates storage_mode and notifies parent',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      when(
        () => api.post(ApiPaths.freshnessPreview, body: any(named: 'body')),
      ).thenAnswer((_) async => _preview(blocked: false));

      StorageTier? notifiedTier;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [apiClientProvider.overrideWithValue(api)],
          child: MaterialApp(
            locale: const Locale('vi'),
            supportedLocales: AppL10n.supportedLocales,
            localizationsDelegates: AppL10n.localizationsDelegates,
            theme: AppTheme.light,
            home: Scaffold(
              body: FreshnessPreviewSheet(
                masterIngredientId: 'ing-1',
                itemName: 'Cà chua',
                storageTier: StorageTier.fridge,
                onStorageTierChanged: (tier) => notifiedTier = tier,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ngăn đông'));
      await tester.pumpAndSettle();
      expect(notifiedTier, StorageTier.freezer);

      await tester.tap(find.text('Tươi'));
      await tester.pump();
      await tester.tap(find.text('Xem kết quả'));
      await tester.pumpAndSettle();

      final sent =
          verify(
                () => api.post(
                  ApiPaths.freshnessPreview,
                  body: captureAny(named: 'body'),
                ),
              ).captured.single
              as Map<String, dynamic>;
      expect(sent['storage_mode'], 'FROZEN');
    },
  );
}
