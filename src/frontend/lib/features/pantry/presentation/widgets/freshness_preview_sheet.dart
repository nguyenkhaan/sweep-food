import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/utils/extensions/date_time_x.dart';
import 'package:sweepfood/core/widgets/app_bottom_sheet.dart';
import 'package:sweepfood/core/widgets/primary_button.dart';
import 'package:sweepfood/features/pantry/data/datasources/freshness_remote_data_source.dart';
import 'package:sweepfood/features/pantry/data/models/freshness_dto.dart';
import 'package:sweepfood/features/pantry/domain/entities/freshness_answer_set.dart';
import 'package:sweepfood/features/pantry/domain/entities/freshness_estimate.dart';
import 'package:sweepfood/features/pantry/presentation/controllers/freshness_controller.dart';
import 'package:sweepfood/features/pantry/presentation/widgets/freshcheck_deadline.dart';
import 'package:sweepfood/features/pantry/presentation/widgets/freshness_questions_form.dart';
import 'package:sweepfood/features/pantry/presentation/widgets/storage_reference.dart';
import 'package:sweepfood/shared/domain/storage_tier.dart';

enum _PreviewAction { discard }

/// FreshCheck before an item is saved: the user answers the sensory questions,
/// sees the estimated expiry, and accepts it. Nothing is written to the
/// backend here — the accepted [FreshnessEstimate] travels with the draft and
/// is recorded through the batch assessment once the item is saved.
class FreshnessPreviewSheet extends ConsumerStatefulWidget {
  const FreshnessPreviewSheet({
    required this.masterIngredientId,
    required this.itemName,
    required this.storageTier,
    this.initialAnswers,
    this.initialOtherAnswers,
    this.allowDiscard = false,
    this.onStorageTierChanged,
    super.key,
  });

  final String masterIngredientId;
  final String itemName;
  final StorageTier storageTier;
  final Map<String, String>? initialAnswers;
  final Map<String, String>? initialOtherAnswers;
  final bool allowDiscard;
  final ValueChanged<StorageTier>? onStorageTierChanged;

  /// Resolves to the accepted estimate, or `null` when dismissed.
  static Future<FreshnessEstimate?> show(
    BuildContext context, {
    required String masterIngredientId,
    required String itemName,
    required StorageTier storageTier,
    Map<String, String>? initialAnswers,
    Map<String, String>? initialOtherAnswers,
    VoidCallback? onDiscard,
    ValueChanged<StorageTier>? onStorageTierChanged,
  }) async {
    final result = await showAppBottomSheet<Object>(
      context,
      builder: (_) => FreshnessPreviewSheet(
        masterIngredientId: masterIngredientId,
        itemName: itemName,
        storageTier: storageTier,
        initialAnswers: initialAnswers,
        initialOtherAnswers: initialOtherAnswers,
        allowDiscard: onDiscard != null,
        onStorageTierChanged: onStorageTierChanged,
      ),
    );
    if (result == _PreviewAction.discard && context.mounted) onDiscard?.call();
    return result is FreshnessEstimate ? result : null;
  }

  @override
  ConsumerState<FreshnessPreviewSheet> createState() =>
      _FreshnessPreviewSheetState();
}

class _FreshnessPreviewSheetState extends ConsumerState<FreshnessPreviewSheet> {
  late StorageTier _storageTier;
  FreshnessAnswerSet _answers = const FreshnessAnswerSet();
  Map<String, String> _axisErrors = const {};
  String? _questionIdentity;
  bool _allowInitialAnswers = true;
  int _requestGeneration = 0;
  bool _loading = false;
  String? _error;
  FreshnessPreviewDto? _result;

  @override
  void initState() {
    super.initState();
    _storageTier = widget.storageTier;
  }

  @override
  void didUpdateWidget(covariant FreshnessPreviewSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.storageTier != widget.storageTier) {
      _storageTier = widget.storageTier;
    }
    if (oldWidget.masterIngredientId != widget.masterIngredientId) {
      _answers = const FreshnessAnswerSet();
      _axisErrors = const {};
      _questionIdentity = null;
      _allowInitialAnswers = false;
      _loading = false;
      _error = null;
      _result = null;
      _requestGeneration++;
    }
  }

  void _onStorageTierSelected(StorageTier nextTier, Iterable<String> axes) {
    if (nextTier == _storageTier) return;
    final hadResult = _result != null;
    setState(() {
      _storageTier = nextTier;
      _error = null;
    });
    widget.onStorageTierChanged?.call(nextTier);
    if (hadResult) {
      _preview(axes);
    }
  }

  void _onAnswersChanged(FreshnessAnswerSet next) {
    final stale = next.changedAxesFrom(_answers);
    setState(() {
      _axisErrors = {
        for (final e in _axisErrors.entries)
          if (!stale.contains(e.key)) e.key: e.value,
      };
      _answers = next;
      _result = null;
    });
  }

  Future<void> _preview(Iterable<String> axes) async {
    final empty = _answers.emptyOtherAxes;
    final missing = _answers.missingAxes(axes);
    if (empty.isNotEmpty ||
        (_answers.selected.isEmpty && _answers.other.isEmpty)) {
      setState(() {
        _axisErrors = {
          for (final a in missing) a: 'Vui lòng chọn một quan sát.',
          for (final a in empty) a: 'Vui lòng nhập mô tả cho mục Khác.',
        };
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _axisErrors = const {};
    });
    final generation = ++_requestGeneration;
    try {
      final result = await ref
          .read(freshnessRemoteDataSourceProvider)
          .preview(
            masterIngredientId: widget.masterIngredientId,
            storageMode: _storageTier.backendWire,
            answers: _answers.selected,
            otherAnswers: _answers.otherToSend,
          );
      if (!mounted || generation != _requestGeneration) return;
      setState(() {
        _result = result;
        _loading = false;
      });
    } on FreshnessClarificationException catch (e) {
      if (!mounted || generation != _requestGeneration) return;
      setState(() {
        _axisErrors = e.axisErrors;
        _loading = false;
      });
    } on Object {
      if (!mounted || generation != _requestGeneration) return;
      setState(() {
        _error = 'Không thể ước tính hạn lúc này. Vui lòng thử lại.';
        _loading = false;
      });
    }
  }

  void _accept(FreshnessPreviewDto result) {
    Navigator.pop(
      context,
      FreshnessEstimate(
        answers: Map<String, String>.of(_answers.selected),
        otherAnswers: _answers.otherToSend,
        expiresAt: result.expiresAt!,
        remainingDaysMin: result.remainingDaysMin,
        remainingDaysMax: result.remainingDaysMax,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final questionsAsync = ref.watch(
      freshnessQuestionsProvider(widget.masterIngredientId),
    );

    return FractionallySizedBox(
      heightFactor: 0.88,
      child: SheetBody(
        title: 'FreshCheck · ${widget.itemName}',
        showCloseButton: false,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_result == null && questionsAsync.asData?.value.storageGuide.isNotEmpty == true)
              IconButton(
                tooltip: 'Tham khảo bảo quản & nguồn dữ liệu',
                icon: const Icon(AppIcons.info),
                onPressed: () => showAppBottomSheet<void>(
                  context,
                  builder: (_) => SheetBody(
                    title: 'Tham khảo bảo quản & nguồn dữ liệu',
                    child: SingleChildScrollView(
                      child: StorageReference(
                        guide: questionsAsync.asData!.value.storageGuide,
                        tier: _storageTier,
                      ),
                    ),
                  ),
                ),
              ),
            IconButton(
              tooltip: 'Đóng',
              icon: const Icon(AppIcons.close),
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
        expandChild: true,
        child: questionsAsync.when(
          loading: () => const SizedBox(
            height: 200,
            child: Center(child: CircularProgressIndicator.adaptive()),
          ),
          error: (_, _) => const _Message(
            icon: AppIcons.info,
            text:
                'Nguyên liệu này chưa có bộ câu hỏi cảm quan FreshCheck. '
                'Bạn có thể nhập hạn sử dụng thủ công.',
          ),
          data: (kb) {
            if (_questionIdentity != kb.identity) {
              final firstQuestionnaire =
                  _questionIdentity == null && _allowInitialAnswers;
              final other = <String, String>{
                if (firstQuestionnaire)
                  for (final q in kb.questions)
                    if (widget.initialOtherAnswers?.containsKey(q.axis) ??
                        false)
                      q.axis: widget.initialOtherAnswers![q.axis]!,
              };
              _answers = FreshnessAnswerSet(
                other: other,
                selected: {
                  if (firstQuestionnaire)
                    for (final q in kb.questions)
                      if (!other.containsKey(q.axis) &&
                          q.options.any(
                            (o) => o.value == widget.initialAnswers?[q.axis],
                          ))
                        q.axis: widget.initialAnswers![q.axis]!,
                },
              );
              _axisErrors = const {};
              _result = null;
              _error = null;
              _loading = false;
              _requestGeneration++;
              _questionIdentity = kb.identity;
              _allowInitialAnswers = false;
            }
            if (kb.questions.isEmpty) {
              return const _Message(
                icon: AppIcons.info,
                text: 'Không có câu hỏi cảm quan cho nguyên liệu này.',
              );
            }
            final axes = kb.questions.map((q) => q.axis);
            final tierBar = widget.onStorageTierChanged == null
                ? null
                : _StorageTierSwitchBar(
                    selected: _storageTier,
                    enabled: !_loading,
                    onSelected: (tier) => _onStorageTierSelected(tier, axes),
                  );
            final result = _result;
            if (result == null) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (tierBar != null) ...[tierBar, Gap.gapSm],
                  Expanded(
                    child: FreshnessQuestionsForm(
                      key: ValueKey(
                        '${widget.masterIngredientId}:${kb.identity}',
                      ),
                      questions: kb.questions,
                      answers: _answers,
                      axisErrors: _axisErrors,
                      enabled: !_loading,
                      errorMessage: _error,
                      onChanged: _onAnswersChanged,
                      onSubmit: () => _preview(axes),
                    ),
                  ),
                ],
              );
            }
            return SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (tierBar != null) ...[tierBar, Gap.gapSm],
                  if (_loading) ...[
                    const LinearProgressIndicator(),
                    Gap.gapSm,
                  ],
                  _ResultCard(result: result),
                  if (!result.blocked && (kb.storageGuide.isNotEmpty || result.score != null)) ...[
                    Gap.gapMd,
                    FreshCheckEvidence(
                      score: result.score,
                      hasExpiry: result.expiresAt != null,
                      guide: kb.storageGuide,
                      tier: _storageTier,
                    ),
                  ],
                  Gap.gapMd,
                  if (result.expiresAt != null && !result.blocked)
                    PrimaryButton(
                      label: context.l10n.freshUseDate(result.expiresAt!.ddMM),
                      onPressed: _loading ? null : () => _accept(result),
                    ),
                  if (widget.allowDiscard && result.blocked && result.tier == 'tier_4_spoiled')
                    PrimaryButton(
                      label: 'Bỏ món này, không nhập kho',
                      onPressed: () => Navigator.pop(context, _PreviewAction.discard),
                    ),
                  TextButton(
                    onPressed: _loading ? null : () => setState(() => _result = null),
                    child: const Text('Sửa câu trả lời'),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.result});

  final FreshnessPreviewDto result;

  @override
  Widget build(BuildContext context) {
    final blocked = result.blocked;
    final spoiled = blocked && result.tier == 'tier_4_spoiled';
    final noEstimate = !blocked && result.expiresAt == null;
    final color = spoiled
        ? context.sweep.expired.fg
        : (blocked || noEstimate || result.tier == 'tier_3_warning')
        ? context.sweep.soon.fg
        : context.sweep.successFg;

    final headline = spoiled
        ? 'Không nên sử dụng: có dấu hiệu hư hỏng'
        : blocked
        ? 'Chưa thể đánh giá đầy đủ'
        : noEstimate
        ? 'Đã có đánh giá cảm quan, nhưng chưa đủ cơ sở để ước tính hạn sử dụng'
        : freshCheckDeadline(context.l10n, result.expiresAt!);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(Gap.md),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: Radii.brMd,
        border: Border.all(color: color),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            headline,
            style: context.text.titleSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (!blocked && !noEstimate && result.tier == 'tier_2_acceptable' &&
              result.expiresAt!.isAfter(DateTime.now())) ...[
            Gap.gapXs,
            Text(context.l10n.freshUseSooner, style: context.text.bodyMedium),
          ],
          for (final reason in result.reasonsVi) ...[
            Gap.gapXs,
            Text('• $reason', style: context.text.bodySmall),
          ],
          for (final tip in result.storageTipsVi) ...[
            Gap.gapXs,
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(
                    AppIcons.lightbulb,
                    size: 15,
                    color: context.sweep.culinaryAccent,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(child: Text(tip, style: context.text.bodySmall)),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _StorageTierSwitchBar extends StatelessWidget {
  const _StorageTierSwitchBar({
    required this.selected,
    required this.enabled,
    required this.onSelected,
  });

  final StorageTier selected;
  final bool enabled;
  final ValueChanged<StorageTier> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cs = context.colors;
    final sweep = context.sweep;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.reviewStorageTier,
          style: context.text.labelSmall?.copyWith(
            color: sweep.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: Gap.xxs),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final tier in StorageTier.values) ...[
                if (tier != StorageTier.values.first)
                  const SizedBox(width: Gap.xs),
                ChoiceChip(
                  avatar: Icon(
                    AppIcons.forTier(tier),
                    size: 15,
                    color: tier == selected
                        ? cs.onPrimaryContainer
                        : sweep.textSecondary,
                  ),
                  label: Text(tier.shortLabel(l10n)),
                  selected: tier == selected,
                  showCheckmark: false,
                  selectedColor: cs.primaryContainer,
                  backgroundColor: cs.surfaceContainerLowest,
                  side: BorderSide(
                    color: tier == selected ? cs.primary : sweep.hairline,
                  ),
                  labelStyle: context.text.labelSmall?.copyWith(
                    letterSpacing: 0,
                    color: tier == selected
                        ? cs.onPrimaryContainer
                        : sweep.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                  shape: const StadiumBorder(),
                  onSelected: enabled ? (_) => onSelected(tier) : null,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Gap.md),
      child: Column(
        children: [
          Icon(icon, size: 40, color: context.sweep.textTertiary),
          Gap.gapSm,
          Text(
            text,
            textAlign: TextAlign.center,
            style: context.text.bodyMedium,
          ),
          Gap.gapMd,
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
  }
}
