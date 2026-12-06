import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/features/pantry/data/models/freshness_dto.dart';
import 'package:sweepfood/features/pantry/domain/entities/freshness_answer_set.dart';
import 'package:sweepfood/features/pantry/presentation/widgets/freshness_questions_form.dart';

const _longLabel =
    'Thịt có màu hồng nhạt, hơi xỉn ở rìa miếng và có vài chỗ sẫm màu '
    'hơn bình thường khi để lâu trong ngăn mát';

const _questions = [
  FreshnessQuestionDto(
    axis: 'color',
    questionVi: 'Màu sắc phần nạc và mỡ?',
    defaultValue: 'red',
    options: [
      FreshnessQuestionOptionDto(
        value: 'red',
        labelVi: 'Đỏ tươi',
        guidanceVi: 'Màu sắc không chứng minh an toàn.',
      ),
      FreshnessQuestionOptionDto(value: 'pale', labelVi: _longLabel),
    ],
  ),
  FreshnessQuestionDto(
    axis: 'smell',
    questionVi: 'Ngửi gần miếng thịt?',
    defaultValue: 'fresh',
    options: [FreshnessQuestionOptionDto(value: 'fresh', labelVi: 'Thơm tươi')],
  ),
];

/// Hosts the form with its answers held in state, like the real sheets do.
Future<ValueNotifier<FreshnessAnswerSet>> _pump(
  WidgetTester tester, {
  Map<String, String> axisErrors = const {},
  double width = 320,
  List<FreshnessQuestionDto> questions = _questions,
}) async {
  final answers = ValueNotifier(const FreshnessAnswerSet());
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: width,
            child: ValueListenableBuilder<FreshnessAnswerSet>(
              valueListenable: answers,
              builder: (_, value, _) => SingleChildScrollView(
                child: FreshnessQuestionsForm(
                  questions: questions,
                  answers: value,
                  axisErrors: axisErrors,
                  onChanged: (next) => answers.value = next,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  return answers;
}

void main() {
  testWidgets('hides observation hint when all options have guidance', (tester) async {
    await _pump(tester, questions: const [
      FreshnessQuestionDto(
        axis: 'smell',
        questionVi: 'Mùi?',
        defaultValue: 'fresh',
        options: [
          FreshnessQuestionOptionDto(value: 'fresh', labelVi: 'Tươi', guidanceVi: 'Mùi nhẹ'),
          FreshnessQuestionOptionDto(value: 'bad', labelVi: 'Hỏng', guidanceVi: 'Mùi lạ'),
        ],
      ),
    ]);

    expect(find.text('Mùi nhẹ'), findsOneWidget);
    expect(find.text('Mùi lạ'), findsOneWidget);
    expect(find.textContaining('Chỉ ghi nhận mùi tình cờ'), findsNothing);
  });

  for (final missing in <String?>[null, '', '  \t ']) {
    testWidgets('keeps observation hint for missing guidance: $missing', (tester) async {
      await _pump(tester, questions: [
        FreshnessQuestionDto(
          axis: 'smell',
          questionVi: 'Mùi?',
          defaultValue: 'fresh',
          options: [
            const FreshnessQuestionOptionDto(
              value: 'fresh',
              labelVi: 'Tươi',
              guidanceVi: 'Mùi nhẹ',
            ),
            FreshnessQuestionOptionDto(
              value: 'bad',
              labelVi: 'Hỏng',
              guidanceVi: missing,
            ),
          ],
        ),
      ]);

      expect(find.textContaining('Chỉ ghi nhận mùi tình cờ'), findsOneWidget);
      expect(find.text('Mùi nhẹ'), findsOneWidget);
      final tile = tester.widget<RadioListTile<String>>(
        find.ancestor(of: find.text('Hỏng'), matching: find.byType(RadioListTile<String>)),
      );
      expect(tile.subtitle, isNull);
    });
  }

  testWidgets('questions navigate one at a time and preserve answers', (
    tester,
  ) async {
    final answers = await _pump(tester);
    expect(find.text('Màu sắc phần nạc và mỡ?'), findsOneWidget);
    expect(find.text('Ngửi gần miếng thịt?'), findsNothing);
    expect(find.text('Màu sắc không chứng minh an toàn.'), findsOneWidget);
    expect(find.text('Câu 1/2'), findsOneWidget);
    await tester.tap(find.text('Đỏ tươi'));
    await tester.pump();
    await tester.ensureVisible(find.text('Tiếp'));
    await tester.tap(find.text('Tiếp'));
    await tester.pump();
    expect(find.text('Ngửi gần miếng thịt?'), findsOneWidget);
    expect(
      find.textContaining('không đưa thực phẩm sát mũi'),
      findsOneWidget,
    );
    expect(find.text('Câu 2/2'), findsOneWidget);
    await tester.ensureVisible(find.text('Trước'));
    await tester.tap(find.text('Trước'));
    await tester.pump();
    expect(answers.value.selected['color'], 'red');
    expect(tester.widget<RadioGroup<String>>(find.byType(RadioGroup<String>)).groupValue, 'red');
  });

  testWidgets('a long option wraps onto several lines instead of overflowing', (
    tester,
  ) async {
    await _pump(tester, width: 260);

    expect(tester.takeException(), isNull);
    final label = tester.getSize(find.text(_longLabel));
    final single = tester.getSize(find.text('Đỏ tươi'));
    expect(label.height, greaterThan(single.height * 2));
    expect(label.width, lessThanOrEqualTo(260));
  });

  testWidgets('choosing an option updates the answer and keeps "Khác" closed', (
    tester,
  ) async {
    final answers = await _pump(tester);

    await tester.tap(find.text(_longLabel));
    await tester.pump();

    expect(answers.value.selected['color'], 'pale');
    expect(answers.value.usesOther('color'), isFalse);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('"Khác" opens a text box whose text is the axis answer', (
    tester,
  ) async {
    final answers = await _pump(tester);

    await tester.tap(find.text('Khác').first);
    await tester.pump();

    expect(find.byType(TextField), findsOneWidget);
    expect(answers.value.usesOther('color'), isTrue);
    expect(answers.value.selected.containsKey('color'), isFalse);
    expect(answers.value.selected['smell'], isNull); // other axis untouched

    await tester.enterText(find.byType(TextField), '  Màu hồng, hơi nhạt  ');
    await tester.pump();

    expect(answers.value.other['color'], '  Màu hồng, hơi nhạt  ');
    expect(answers.value.otherToSend, {'color': 'Màu hồng, hơi nhạt'});
  });

  testWidgets('what was typed survives switching to an option and back', (
    tester,
  ) async {
    final answers = await _pump(tester);
    await tester.tap(find.text('Khác').first);
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'hồng nhạt');
    await tester.pump();

    await tester.tap(find.text('Đỏ tươi'));
    await tester.pump();
    expect(answers.value.usesOther('color'), isFalse);

    await tester.tap(find.text('Khác').first);
    await tester.pump();
    expect(answers.value.other['color'], 'hồng nhạt');
    expect(find.text('hồng nhạt'), findsOneWidget);
  });

  testWidgets('an axis error is shown directly under that axis\' box', (
    tester,
  ) async {
    await _pump(
      tester,
      axisErrors: const {'color': 'vui lòng trả lời liên quan tới câu hỏi'},
    );
    await tester.tap(find.text('Khác').first);
    await tester.pump();

    final error = find.text('vui lòng trả lời liên quan tới câu hỏi');
    expect(error, findsOneWidget);
    expect(
      tester.getTopLeft(error).dy,
      greaterThan(tester.getBottomLeft(find.byType(EditableText)).dy),
    );
  });
}
