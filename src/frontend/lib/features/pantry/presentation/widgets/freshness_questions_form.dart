import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/features/pantry/data/models/freshness_dto.dart';
import 'package:sweepfood/features/pantry/domain/entities/freshness_answer_set.dart';
import 'package:sweepfood/features/pantry/presentation/widgets/freshness_image_viewer.dart';

const _otherValue = '__other__';
const _optionImageSize = Gap.xxl * 3;

/// Longest free-text answer accepted by the backend.
const freshnessOtherMaxLength = 500;

/// A single-question-at-a-time view. Answers remain owned by the caller.
class FreshnessQuestionsForm extends StatefulWidget {
  const FreshnessQuestionsForm({
    required this.questions,
    required this.answers,
    required this.onChanged,
    this.axisErrors = const {},
    this.enabled = true,
    this.onSubmit,
    this.errorMessage,
    super.key,
  });

  final List<FreshnessQuestionDto> questions;
  final FreshnessAnswerSet answers;
  final ValueChanged<FreshnessAnswerSet> onChanged;
  final Map<String, String> axisErrors;
  final bool enabled;
  final VoidCallback? onSubmit;
  final String? errorMessage;

  @override
  State<FreshnessQuestionsForm> createState() => _FreshnessQuestionsFormState();
}

class _FreshnessQuestionsFormState extends State<FreshnessQuestionsForm>
    with SingleTickerProviderStateMixin {
  final Map<String, TextEditingController> _texts = {};
  final ScrollController _scroll = ScrollController();
  late final AnimationController _transition = AnimationController(
    vsync: this,
    value: 1,
    duration: AppMotion.freshCheckEnter,
    reverseDuration: AppMotion.freshCheckExit,
  );
  int _currentQuestion = 0;
  int _direction = 1;
  bool _imagesCached = false;
  bool _moving = false;
  bool _exiting = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_imagesCached) return;
    _imagesCached = true;
    final width = (_optionImageSize * MediaQuery.devicePixelRatioOf(context))
        .round();
    for (final question in widget.questions) {
      for (final option in question.options) {
        final url = option.imageUrl;
        if (url != null && url.isNotEmpty) {
          precacheImage(
            ResizeImage(
              NetworkImage(url),
              width: width,
              height: width,
              policy: ResizeImagePolicy.fit,
            ),
            context,
            onError: (_, _) {},
          );
        }
      }
    }
  }

  @override
  void didUpdateWidget(covariant FreshnessQuestionsForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_currentQuestion >= widget.questions.length) _currentQuestion = 0;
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
    for (final controller in _texts.values) {
      controller.dispose();
    }
    _scroll.dispose();
    _transition.dispose();
    super.dispose();
  }

  void _choose(String axis, String value) {
    AppHaptics.selection();
    final answers = widget.answers;
    widget.onChanged(
      value == _otherValue
          ? answers.chooseOther(axis).describe(axis, _textFor(axis).text)
          : answers.choose(axis, value),
    );
  }

  Future<void> _move(int direction) async {
    if (_moving) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final reduced = MediaQuery.disableAnimationsOf(context);
    setState(() {
      _moving = true;
      _direction = direction;
      _exiting = true;
    });
    try {
      if (!reduced) await _transition.reverse().orCancel;
      if (!mounted) return;
      setState(() {
        _currentQuestion += direction;
        _exiting = false;
      });
      if (_scroll.hasClients) _scroll.jumpTo(0);
      if (!reduced) await _transition.forward().orCancel;
      if (mounted) setState(() => _moving = false);
    } on TickerCanceled {
      // Disposing the sheet cancels an in-flight transition.
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.questions.isEmpty) return const SizedBox.shrink();
    final question = widget.questions[_currentQuestion];
    final selected = widget.answers.usesOther(question.axis)
        ? _otherValue
        : widget.answers.selected[question.axis];
    final currentValid =
        selected != null &&
        (selected != _otherValue ||
            (widget.answers.other[question.axis]?.trim().isNotEmpty ?? false));
    final canSubmit =
        widget.enabled &&
        widget.answers.emptyOtherAxes.isEmpty &&
        (widget.answers.selected.isNotEmpty || widget.answers.other.isNotEmpty);
    final last = _currentQuestion == widget.questions.length - 1;
    final canAdvance =
        widget.enabled &&
        currentValid &&
        (!last || (canSubmit && widget.onSubmit != null));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.questions.any(
          (question) => question.options.any(
            (option) => option.imageUrl?.trim().isNotEmpty ?? false,
          ),
        )) ...[
          Semantics(
            liveRegion: true,
            child: Text(
              context.l10n.freshcheckImagesUnavailable,
              style: context.text.bodySmall,
            ),
          ),
          Gap.gapSm,
        ],
        Text(
          'Bước ${_currentQuestion + 1}/${widget.questions.length}',
          style: context.text.labelMedium?.copyWith(
            color: context.sweep.textSecondary,
          ),
        ),
        Gap.gapXs,
        Row(
          children: [
            for (var index = 0; index < widget.questions.length; index++) ...[
              if (index > 0) const SizedBox(width: Gap.xs),
              Expanded(
                child: AnimatedContainer(
                  duration: AppMotion.resolve(
                    context,
                    AppMotion.freshCheckProgress,
                  ),
                  curve: context.motion.enterCurve,
                  height: Gap.xxs,
                  decoration: BoxDecoration(
                    color: index <= _currentQuestion
                        ? context.colors.primary
                        : context.sweep.hairline,
                    borderRadius: Radii.brSm,
                  ),
                ),
              ),
            ],
          ],
        ),
        Gap.gapMd,
        Expanded(
          child: SingleChildScrollView(
            controller: _scroll,
            child: AnimatedBuilder(
              animation: _transition,
              builder: (context, child) {
                final value = context.motion.enterCurve.transform(
                  _transition.value,
                );
                return Opacity(
                  opacity: value,
                  child: Transform.translate(
                    offset: Offset(
                      (1 - value) * (_exiting ? -10 : 12) * _direction,
                      0,
                    ),
                    child: child,
                  ),
                );
              },
              child: _QuestionContent(
                question: question,
                groupValue: selected,
                controller: _textFor(question.axis),
                errorText: widget.axisErrors[question.axis],
                enabled: widget.enabled,
                onChoose: (value) => _choose(question.axis, value),
                onText: (text) => widget.onChanged(
                  widget.answers.describe(question.axis, text),
                ),
              ),
            ),
          ),
        ),
        if (widget.errorMessage != null)
          Text(
            widget.errorMessage!,
            style: context.text.bodySmall?.copyWith(
              color: context.colors.error,
            ),
          ),
        const Divider(),
        if (!last && widget.onSubmit != null)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              onPressed: canSubmit ? widget.onSubmit : null,
              child: const Text('Xem kết quả sớm'),
            ),
          ),
        Row(
          children: [
            if (_currentQuestion > 0) ...[
              OutlinedButton.icon(
                onPressed: widget.enabled ? () => _move(-1) : null,
                icon: const Icon(Icons.arrow_back),
                label: const Text('Quay lại'),
              ),
              Gap.gapXs,
            ],
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(
                  foregroundColor: context.colors.onPrimary,
                ),
                onPressed: !widget.enabled
                    ? null
                    : last
                    ? (canSubmit && currentValid ? widget.onSubmit : null)
                    : (currentValid ? () => _move(1) : null),
                child: Text(
                  last ? 'Xem kết quả' : 'Tiếp theo',
                  style: context.text.labelLarge?.copyWith(
                    color: canAdvance
                        ? context.colors.onPrimary
                        : context.colors.onSurface.withValues(alpha: 0.38),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _QuestionContent extends StatelessWidget {
  const _QuestionContent({
    required this.question,
    required this.groupValue,
    required this.controller,
    required this.errorText,
    required this.enabled,
    required this.onChoose,
    required this.onText,
  });

  final FreshnessQuestionDto question;
  final String? groupValue;
  final TextEditingController controller;
  final String? errorText;
  final bool enabled;
  final ValueChanged<String> onChoose;
  final ValueChanged<String> onText;

  @override
  Widget build(BuildContext context) {
    final photos = question.options
        .where(
          (o) =>
              o.value != 'not_observed' &&
              (o.imageUrl?.trim().isNotEmpty ?? false),
        )
        .toList();
    Future<void> open(int index, {bool compare = false}) async {
      final result = await Navigator.of(context, rootNavigator: true)
          .push<String>(
            MaterialPageRoute(
              fullscreenDialog: true,
              builder: (_) => FreshnessImageViewer(
                photos: photos,
                index: index,
                compare: compare,
              ),
            ),
          );
      if (context.mounted && enabled && result != null) onChoose(result);
    }

    final unknown = question.options.where((o) => o.value == 'not_observed');
    final observationHint = switch (question.axis) {
      'smell' =>
        'Chỉ ghi nhận mùi tình cờ nhận thấy khi xử lý; không đưa thực phẩm sát mũi hoặc mở bao bì chỉ để ngửi.',
      'surface' =>
        'Quan sát bề mặt dưới ánh sáng đủ rõ; không cần chạm tay trực tiếp vào thực phẩm.',
      'eyes' =>
        'Nhìn phần mắt có thể quan sát được. Nếu không thấy rõ, chọn chưa quan sát.',
      'gills' =>
        'Chỉ quan sát mang nếu đã nhìn thấy trong quá trình xử lý thông thường; không cần mở hoặc chạm trực tiếp để kiểm tra.',
      'body' =>
        'Quan sát phần thân nhìn thấy dưới ánh sáng đủ rõ; không cần chạm trực tiếp.',
      'shell_closure' || 'shell_integrity' || 'shell' =>
        'Quan sát vỏ và tình trạng đóng mở nhìn thấy được; không cố mở vỏ để kiểm tra.',
      'movement' =>
        'Chỉ ghi nhận chuyển động nhìn thấy được; nếu không quan sát được, chọn chưa quan sát.',
      'edges' || 'cut_face' =>
        'Quan sát vùng được hỏi nếu đã lộ ra trong quá trình xử lý thông thường; không cần cắt thêm để kiểm tra.',
      _ => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          question.questionVi,
          style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
        Gap.gapXs,
        Text(
          'Chọn tình trạng giống thực tế nhất',
          style: context.text.bodySmall,
        ),
        if (observationHint != null &&
            !question.options.every(
              (option) => option.guidanceVi?.trim().isNotEmpty ?? false,
            )) ...[
          Gap.gapXs,
          Text(observationHint, style: context.text.bodySmall),
        ],
        if (photos.isNotEmpty) ...[
          Gap.gapXs,
          Row(
            children: [
              Expanded(
                child: Text(
                  context.l10n.freshHint,
                  style: context.text.bodySmall,
                ),
              ),
              if (photos.length > 1)
                TextButton(
                  onPressed: enabled ? () => open(0, compare: true) : null,
                  child: Text(context.l10n.freshComparePhotos),
                ),
            ],
          ),
        ],
        Gap.gapSm,
        for (final option in question.options.where(
          (o) => o.value != 'not_observed',
        )) ...[
          _OptionCard(
            option: option,
            preview: photos.contains(option)
                ? () => open(photos.indexOf(option))
                : null,
            selected: groupValue == option.value,
            enabled: enabled,
            onTap: () => onChoose(option.value),
          ),
          Gap.gapXs,
        ],
        Wrap(
          spacing: Gap.xs,
          runSpacing: Gap.xs,
          children: [
            if (unknown.isNotEmpty)
              ChoiceChip(
                label: const Text('Không quan sát được'),
                selected: groupValue == unknown.first.value,
                onSelected: enabled
                    ? (_) => onChoose(unknown.first.value)
                    : null,
              ),
            ChoiceChip(
              label: const Text('Khác...'),
              selected: groupValue == _otherValue,
              onSelected: enabled ? (_) => onChoose(_otherValue) : null,
            ),
          ],
        ),
        if (groupValue == _otherValue) ...[
          Gap.gapSm,
          TextField(
            controller: controller,
            enabled: enabled,
            minLines: 1,
            maxLines: 4,
            maxLength: freshnessOtherMaxLength,
            textCapitalization: TextCapitalization.sentences,
            keyboardType: TextInputType.multiline,
            onChanged: onText,
            decoration: InputDecoration(
              labelText: 'Mô tả tình trạng thực tế',
              hintText: 'Mô tả ngắn tình trạng thực tế...',
              errorText: errorText,
            ),
          ),
        ] else if (errorText != null) ...[
          Gap.gapXs,
          Text(
            errorText!,
            style: context.text.bodySmall?.copyWith(
              color: context.colors.error,
            ),
          ),
        ],
        Gap.gapXs,
        Text(
          'Quan sát cảm quan chỉ mang tính tham khảo, không đảm bảo thực phẩm an toàn.',
          style: context.text.bodySmall?.copyWith(
            color: context.sweep.textSecondary,
          ),
        ),
        Gap.gapXs,
      ],
    );
  }
}

class _OptionCard extends StatelessWidget {
  const _OptionCard({
    required this.option,
    required this.preview,

    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final FreshnessQuestionOptionDto option;
  final VoidCallback? preview;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = switch (option.value) {
      'bat_thuong_nghiem_trong' || 'spoilage' => context.sweep.expired.fg,
      'thay_doi' || 'changed' => context.sweep.soon.fg,
      'binh_thuong' || 'normal' => context.colors.primary,
      _ => context.sweep.textSecondary,
    };
    final description = option.guidanceVi?.trim();
    final label = option.labelVi.trim();
    final duplicate =
        description != null &&
        description.toLowerCase().startsWith(label.toLowerCase()) &&
        (description.length == label.length ||
            RegExp(
              r'^[\s,;:.–-]',
            ).hasMatch(description.substring(label.length)));
    final remainder = duplicate
        ? description
              .substring(label.length)
              .replaceFirst(RegExp(r'^[\s,;:.–-]+'), '')
              .trim()
        : description;
    final width = (_optionImageSize * MediaQuery.devicePixelRatioOf(context))
        .round();
    return Material(
      color: selected ? accent.withValues(alpha: .08) : context.colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: Radii.brMd,
        side: BorderSide(
          color: selected ? accent : context.colors.outlineVariant,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          if (preview != null)
            Padding(
              padding: const EdgeInsets.all(Gap.xs),
              child: Semantics(
                button: true,
                label: '${context.l10n.freshView} · $label',
                child: InkWell(
                  onTap: enabled ? preview : null,
                  child: SizedBox.square(
                    dimension: _optionImageSize,
                    child: ClipRRect(
                      borderRadius: Radii.brMd,
                      child: Image(
                        image: ResizeImage(
                          NetworkImage(option.imageUrl!),
                          width: width,
                          height: width,
                          policy: ResizeImagePolicy.fit,
                        ),
                        fit: BoxFit.contain,
                        excludeFromSemantics: true,
                        errorBuilder: (_, _, _) =>
                            const Icon(Icons.image_not_supported_outlined),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          Expanded(
            child: Semantics(
              selected: selected,
              button: true,
              child: InkWell(
                onTap: enabled ? onTap : null,
                child: Container(
                  constraints: BoxConstraints(
                    minHeight: preview == null
                        ? 56
                        : _optionImageSize + 2 * Gap.xs,
                  ),
                  padding: const EdgeInsets.all(Gap.sm),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              label,
                              style: context.text.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (remainder != null && remainder.isNotEmpty) ...[
                              Gap.gapXs,
                              Text(remainder, style: context.text.bodySmall),
                            ],
                          ],
                        ),
                      ),
                      Gap.gapXs,
                      Icon(
                        selected ? Icons.check_circle : Icons.circle_outlined,
                        color: selected ? accent : context.sweep.textTertiary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
