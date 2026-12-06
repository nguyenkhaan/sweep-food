import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/features/pantry/data/models/freshness_dto.dart';
import 'package:sweepfood/features/pantry/domain/entities/freshness_answer_set.dart';

/// Radio value of the free-text option; never collides with a backend option.
const _otherValue = '__other__';

/// Longest "Khác" description the backend accepts.
const freshnessOtherMaxLength = 500;

/// Displays the sensory questions one at a time while preserving their answers.
/// [axisErrors] are shown on the question they belong to.
class FreshnessQuestionsForm extends StatefulWidget {
  const FreshnessQuestionsForm({
    required this.questions,
    required this.answers,
    required this.onChanged,
    this.axisErrors = const {},
    this.enabled = true,
    super.key,
  });

  final List<FreshnessQuestionDto> questions;
  final FreshnessAnswerSet answers;
  final ValueChanged<FreshnessAnswerSet> onChanged;

  /// axis -> message shown under that axis' "Khác" box.
  final Map<String, String> axisErrors;
  final bool enabled;

  @override
  State<FreshnessQuestionsForm> createState() => _FreshnessQuestionsFormState();
}

class _FreshnessQuestionsFormState extends State<FreshnessQuestionsForm> {
  final Map<String, TextEditingController> _texts = {};
  int _currentQuestion = 0;

  @override
  void didUpdateWidget(covariant FreshnessQuestionsForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_currentQuestion >= widget.questions.length) {
      _currentQuestion = 0;
    }
    if (widget.axisErrors != oldWidget.axisErrors &&
        widget.axisErrors.isNotEmpty) {
      final index = widget.questions.indexWhere(
        (question) => widget.axisErrors.containsKey(question.axis),
      );
      if (index >= 0) _currentQuestion = index;
    }
  }

  TextEditingController _textFor(String axis) => _texts.putIfAbsent(
    axis,
    () => TextEditingController(text: widget.answers.other[axis] ?? ''),
  );

  @override
  void dispose() {
    for (final c in _texts.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _onRadio(String axis, String? value) {
    if (value == null) return;
    final answers = widget.answers;
    widget.onChanged(
      value == _otherValue
          // Keep what was typed earlier if the user toggles back to "Khác".
          ? answers.chooseOther(axis).describe(axis, _textFor(axis).text)
          : answers.choose(axis, value),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.questions.isEmpty) return const SizedBox.shrink();
    final question = widget.questions[_currentQuestion];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Câu ${_currentQuestion + 1}/${widget.questions.length}'),
        Gap.gapXs,
        _QuestionCard(
          index: _currentQuestion + 1,
          question: question,
          groupValue: widget.answers.usesOther(question.axis)
              ? _otherValue
              : widget.answers.selected[question.axis],
          textController: _textFor(question.axis),
          errorText: widget.axisErrors[question.axis],
          enabled: widget.enabled,
          onRadio: (v) => _onRadio(question.axis, v),
          onText: (t) => widget.onChanged(
            widget.answers.describe(question.axis, t),
          ),
        ),
        Gap.gapXs,
        Text(
          'Quan sát cảm quan chỉ mang tính tham khảo, không đảm bảo thực phẩm an toàn.',
          style: context.text.bodySmall,
        ),
        if (widget.questions.length > 1) Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextButton.icon(
              onPressed: widget.enabled && _currentQuestion > 0
                  ? () => setState(() => _currentQuestion--)
                  : null,
              icon: const Icon(Icons.chevron_left),
              label: const Text('Trước'),
            ),
            TextButton.icon(
              onPressed: widget.enabled &&
                      _currentQuestion < widget.questions.length - 1
                  ? () => setState(() => _currentQuestion++)
                  : null,
              icon: const Icon(Icons.chevron_right),
              label: const Text('Tiếp'),
            ),
          ],
        ),
      ],
    );
  }
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({
    required this.index,
    required this.question,
    required this.groupValue,
    required this.textController,
    required this.errorText,
    required this.enabled,
    required this.onRadio,
    required this.onText,
  });

  final int index;
  final FreshnessQuestionDto question;
  final String? groupValue;
  final TextEditingController textController;
  final String? errorText;
  final bool enabled;
  final ValueChanged<String?> onRadio;
  final ValueChanged<String> onText;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final hasError = errorText != null;
    final observationHint = switch (question.axis) {
      'smell' =>
        'Chỉ ghi nhận mùi tình cờ nhận thấy khi xử lý; không đưa thực phẩm sát mũi hoặc mở bao bì chỉ để ngửi.',
      'surface' =>
        'Quan sát bề mặt dưới ánh sáng đủ rõ; không cần chạm tay trực tiếp vào thực phẩm.',
      'eyes' =>
        'Nhìn phần mắt có thể quan sát được và đối chiếu với các mô tả bên dưới. Nếu không thấy rõ, chọn chưa quan sát.',
      'gills' =>
        'Chỉ quan sát mang nếu đã nhìn thấy trong quá trình xử lý thông thường; không cần mở hoặc chạm trực tiếp để kiểm tra.',
      'body' =>
        'Quan sát phần thân nhìn thấy dưới ánh sáng đủ rõ; đối chiếu với mô tả bên dưới mà không cần chạm trực tiếp.',
      'shell_closure' || 'shell_integrity' || 'shell' =>
        'Quan sát vỏ và tình trạng đóng mở nhìn thấy được; không cố mở vỏ để kiểm tra.',
      'movement' =>
        'Chỉ ghi nhận chuyển động nhìn thấy được; nếu không quan sát được, chọn chưa quan sát.',
      'edges' || 'cut_face' =>
        'Quan sát vùng được hỏi nếu đã lộ ra trong quá trình xử lý thông thường; không cần cắt thêm để kiểm tra.',
      _ => null,
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(Gap.md, Gap.md, Gap.md, Gap.xs),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: Radii.brMd,
        border: Border.all(
          color: hasError ? scheme.error : context.sweep.hairline,
          width: hasError ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '$index',
                  style: context.text.labelLarge?.copyWith(
                    color: scheme.onPrimaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: Gap.sm),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                    question.questionVi,
                    style: context.text.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      height: 1.3,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (observationHint != null &&
              !question.options.every(
                (option) => option.guidanceVi?.trim().isNotEmpty ?? false,
              )) ...[
            Gap.gapXs,
            Text(observationHint, style: context.text.bodySmall),
          ],
          Gap.gapXs,
          // ListTile paints its ink on the nearest Material; the card's coloured
          // DecoratedBox would hide it, so give the tiles their own.
          Material(
            type: MaterialType.transparency,
            child: RadioGroup<String>(
              groupValue: groupValue,
              onChanged: onRadio,
              child: Column(
                children: [
                  for (final option in question.options)
                    RadioListTile<String>(
                      value: option.value,
                      enabled: enabled,
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      visualDensity: VisualDensity.compact,
                      title: Text(
                        option.labelVi,
                        style: context.text.bodyMedium,
                      ),
                      subtitle: option.guidanceVi?.trim().isNotEmpty ?? false
                          ? Text(option.guidanceVi!)
                          : null,
                    ),
                  RadioListTile<String>(
                    value: _otherValue,
                    enabled: enabled,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    visualDensity: VisualDensity.compact,
                    title: Text('Khác', style: context.text.bodyMedium),
                  ),
                ],
              ),
            ),
          ),
          if (hasError && groupValue != _otherValue)
            Padding(
              padding: const EdgeInsets.only(bottom: Gap.sm),
              child: Text(errorText!, style: context.text.bodySmall?.copyWith(color: scheme.error)),
            ),
          if (groupValue == _otherValue)
            Padding(
              padding: const EdgeInsets.only(bottom: Gap.sm),
              child: TextField(
                controller: textController,
                enabled: enabled,
                minLines: 2,
                maxLines: 4,
                maxLength: freshnessOtherMaxLength,
                textCapitalization: TextCapitalization.sentences,
                keyboardType: TextInputType.multiline,
                onChanged: onText,
                decoration: InputDecoration(
                  hintText: 'Mô tả những gì bạn quan sát được…',
                  errorText: errorText,
                  errorMaxLines: 3,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
