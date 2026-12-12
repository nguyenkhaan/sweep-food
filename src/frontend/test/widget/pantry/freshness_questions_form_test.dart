import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/features/pantry/data/models/freshness_dto.dart';
import 'package:sweepfood/features/pantry/domain/entities/freshness_answer_set.dart';
import 'package:sweepfood/features/pantry/presentation/widgets/freshness_questions_form.dart';
import 'package:sweepfood/l10n/app_localizations.dart';

const _questions = [
  FreshnessQuestionDto(
    axis: 'surface',
    questionVi: 'Bề mặt thế nào?',
    defaultValue: 'normal',
    options: [
      FreshnessQuestionOptionDto(
        value: 'normal',
        labelVi: 'Vỏ nguyên',
        guidanceVi: 'Vỏ nguyên, không thấy mốc.',
      ),
      FreshnessQuestionOptionDto(
        value: 'spoilage',
        labelVi: 'Có mốc',
        guidanceVi: 'Có mốc; không sử dụng.',
      ),
      FreshnessQuestionOptionDto(
        value: 'not_observed',
        labelVi: 'Chưa quan sát',
      ),
    ],
  ),
  FreshnessQuestionDto(
    axis: 'smell',
    questionVi: 'Mùi thế nào?',
    defaultValue: 'normal',
    options: [
      FreshnessQuestionOptionDto(value: 'normal', labelVi: 'Không có mùi lạ'),
    ],
  ),
];

Future<ValueNotifier<FreshnessAnswerSet>> _pump(
  WidgetTester tester, {
  List<FreshnessQuestionDto> questions = _questions,
  Map<String, String> axisErrors = const {},
  VoidCallback? onSubmit,
}) async {
  final answers = ValueNotifier(const FreshnessAnswerSet());
  addTearDown(answers.dispose);
  await tester.binding.setSurfaceSize(const Size(360, 760));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('vi'),
      supportedLocales: AppL10n.supportedLocales,
      localizationsDelegates: AppL10n.localizationsDelegates,
      theme: AppTheme.light,
      home: Scaffold(
        body: SafeArea(
          child: ValueListenableBuilder<FreshnessAnswerSet>(
            valueListenable: answers,
            builder: (_, value, _) => FreshnessQuestionsForm(
              questions: questions,
              answers: value,
              axisErrors: axisErrors,
              onChanged: (next) => answers.value = next,
              onSubmit: onSubmit,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return answers;
}

void main() {
  testWidgets('preview and compare keep the answer until explicit selection', (
    tester,
  ) async {
    final answers = await _pump(
      tester,
      questions: const [
        FreshnessQuestionDto(
          axis: 'surface',
          questionVi: 'Vỏ?',
          defaultValue: 'normal',
          options: [
            FreshnessQuestionOptionDto(
              value: 'normal',
              labelVi: 'Nguyên',
              imageUrl: 'https://example.invalid/1.webp',
            ),
            FreshnessQuestionOptionDto(
              value: 'changed',
              labelVi: 'Nhăn',
              imageUrl: 'https://example.invalid/2.webp',
            ),
          ],
        ),
      ],
    );
    await tester.tap(find.byType(Image).first);
    await tester.pumpAndSettle();
    expect(answers.value.selected, isEmpty);
    expect(find.text('Vừa khung'), findsOneWidget);
    await tester.tap(find.text('So sánh'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Phóng to').last);
    await tester.pumpAndSettle();
    expect(find.text('1.5×'), findsOneWidget);
    expect(find.text('1.0×'), findsOneWidget);
    await tester.tap(find.text('Đặt lại'));
    await tester.pumpAndSettle();
    expect(find.text('1.0×'), findsNWidgets(2));
    await tester.tap(find.text('Chọn B'));
    await tester.pumpAndSettle();
    expect(answers.value.selected['surface'], 'changed');
  });
  testWidgets(
    'missing illustration URLs are explained without blocking answers',
    (tester) async {
      final answers = await _pump(tester);
      expect(
        find.text(
          'Bộ câu hỏi này chưa có ảnh minh họa. Bạn vẫn có thể trả lời theo mô tả.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Vỏ nguyên'));
      await tester.pump();
      expect(answers.value.selected['surface'], 'normal');
    },
  );

  testWidgets(
    'navigation preserves answers and requires a current observation',
    (tester) async {
      final answers = await _pump(tester);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      await tester.tap(find.text('Vỏ nguyên'));
      await tester.pump();
      expect(
        tester.widget<Text>(find.text('Tiếp theo')).style?.color,
        AppTheme.light.colorScheme.onPrimary,
      );
      await tester.tap(find.text('Tiếp theo'));
      await tester.pumpAndSettle();
      expect(find.text('Bước 2/2'), findsOneWidget);
      expect(find.text('Mùi thế nào?'), findsOneWidget);
      await tester.tap(find.text('Quay lại'));
      await tester.pumpAndSettle();
      expect(answers.value.selected['surface'], 'normal');
      expect(find.text('Bước 1/2'), findsOneWidget);
    },
  );

  testWidgets('partial observations can be submitted without defaults', (
    tester,
  ) async {
    var submitted = false;
    final answers = await _pump(tester, onSubmit: () => submitted = true);
    await tester.tap(find.text('Có mốc'));
    await tester.pump();
    await tester.tap(find.text('Xem kết quả sớm'));
    expect(submitted, isTrue);
    expect(answers.value.selected, {'surface': 'spoilage'});
  });

  testWidgets('unknown is explicit rather than an unanswered question', (
    tester,
  ) async {
    final answers = await _pump(tester);
    await tester.ensureVisible(find.text('Không quan sát được'));
    await tester.tap(find.text('Không quan sát được'));
    await tester.pump();
    expect(answers.value.selected['surface'], 'not_observed');
  });

  testWidgets('other text survives switching options', (tester) async {
    final answers = await _pump(tester);
    await tester.ensureVisible(find.text('Khác...'));
    await tester.tap(find.text('Khác...'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Vỏ hơi nhăn');
    await tester.pump();
    await tester.ensureVisible(find.text('Vỏ nguyên'));
    await tester.tap(find.text('Vỏ nguyên'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Khác...'));
    await tester.tap(find.text('Khác...'));
    await tester.pumpAndSettle();
    expect(answers.value.other['surface'], 'Vỏ hơi nhăn');
  });

  testWidgets(
    'duplicate prefix is removed without losing the safety guidance',
    (tester) async {
      await _pump(tester);
      expect(find.text('không thấy mốc.'), findsOneWidget);
      expect(find.text('không sử dụng.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('backend clarification appears beside the other answer', (
    tester,
  ) async {
    await _pump(tester, axisErrors: const {'surface': 'Cần mô tả rõ hơn'});
    await tester.ensureVisible(find.text('Khác...'));
    await tester.tap(find.text('Khác...'));
    await tester.pumpAndSettle();
    expect(find.text('Cần mô tả rõ hơn'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('missing guidance retains the safe observation hint', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.textContaining('không cần chạm tay'), findsOneWidget);
  });
}
