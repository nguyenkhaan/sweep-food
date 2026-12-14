import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/utils/extensions/date_time_x.dart';
import 'package:sweepfood/core/widgets/app_bottom_sheet.dart';
import 'package:sweepfood/core/widgets/app_snackbar.dart';
import 'package:sweepfood/core/widgets/primary_button.dart';
import 'package:sweepfood/features/pantry/domain/entities/freshness_answer_set.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item.dart';
import 'package:sweepfood/features/pantry/presentation/controllers/freshness_controller.dart';
import 'package:sweepfood/features/pantry/presentation/widgets/freshcheck_deadline.dart';
import 'package:sweepfood/features/pantry/presentation/widgets/freshness_questions_form.dart';
import 'package:sweepfood/features/pantry/presentation/widgets/storage_reference.dart';

/// Modal bottom sheet cho tính năng FreshCheck (Đánh giá cảm quan thực phẩm).
class FreshCheckSheet extends ConsumerStatefulWidget {
  const FreshCheckSheet({required this.item, super.key});

  final PantryItem item;

  static Future<bool?> show(BuildContext context, PantryItem item) {
    return showAppBottomSheet<bool>(
      context,
      builder: (_) => FreshCheckSheet(item: item),
    );
  }

  @override
  ConsumerState<FreshCheckSheet> createState() => _FreshCheckSheetState();
}

class _FreshCheckSheetState extends ConsumerState<FreshCheckSheet> {
  FreshnessAnswerSet _answers = const FreshnessAnswerSet();
  Map<String, String> _axisErrors = const {};
  String? _questionIdentity;
  String? _assessmentIdentity;

  void _clearAssessment(FreshnessController controller) {
    _assessmentIdentity = null;
    controller.invalidatePending();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _assessmentIdentity == null) controller.reset();
    });
  }

  @override
  void didUpdateWidget(covariant FreshCheckSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.id != widget.item.id ||
        oldWidget.item.ingredientId != widget.item.ingredientId) {
      _answers = const FreshnessAnswerSet();
      _axisErrors = const {};
      _questionIdentity = null;
      _clearAssessment(ref.read(freshnessControllerProvider));
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final controller = ref.watch(freshnessControllerProvider);
    final questionsAsync = item.ingredientId == null
        ? null
        : ref.watch(freshnessQuestionsProvider(item.ingredientId!));
    final questionnaire = questionsAsync?.asData?.value;
    if (questionnaire != null && _questionIdentity != questionnaire.identity) {
      if (_questionIdentity != null) _clearAssessment(controller);
      _answers = const FreshnessAnswerSet();
      _axisErrors = const {};
      _questionIdentity = questionnaire.identity;
    }

    return ValueListenableBuilder<FreshnessAssessmentState>(
      valueListenable: controller,
      builder: (context, controllerState, _) {
        final assessmentState =
            _assessmentIdentity != null &&
                _assessmentIdentity == questionnaire?.identity
            ? controllerState
            : const FreshnessAssessmentState();
        if (item.ingredientId == null) {
          return SheetBody(
            icon: AppIcons.shield,
            title: 'Đánh giá độ tươi (FreshCheck)',
            subtitle: item.name,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SheetGroupCard(
                  padding: const EdgeInsets.all(Gap.md),
                  child: Column(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: context.sweep.subtleFill,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          AppIcons.info,
                          size: 24,
                          color: context.sweep.textSecondary,
                        ),
                      ),
                      Gap.gapSm,
                      Text(
                        'Nguyên liệu này được tạo với tên tùy chỉnh, chưa liên kết với danh mục chuẩn nên chưa có bộ câu hỏi cảm quan FreshCheck.',
                        textAlign: TextAlign.center,
                        style: context.text.bodyMedium?.copyWith(
                          color: context.sweep.textSecondary,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
                Gap.gapMd,
                SheetWarmButton(
                  label: 'Đã hiểu',
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          );
        }

        // If assessment result is already available, show the summary result
        if (assessmentState.result != null) {
          final res = assessmentState.result!;
          final spoiled = res.blocked && res.tier == 'tier_4_spoiled';
          final attention =
              res.blocked ||
              res.expiresAt == null ||
              res.tier == 'tier_3_warning';
          final tierColor = spoiled
              ? context.sweep.expired.fg
              : attention
              ? context.sweep.soon.fg
              : context.sweep.successFg;

          return SheetBody(
            icon: AppIcons.shield,
            title: 'Kết quả FreshCheck',
            subtitle: item.name,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(Gap.md),
                    decoration: BoxDecoration(
                      color: tierColor.withValues(alpha: 0.1),
                      borderRadius: Radii.brMd,
                      border: Border.all(color: tierColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              attention
                                  ? AppIcons.warning
                                  : AppIcons.checkCircle,
                              color: tierColor,
                            ),
                            Gap.gapSm,
                            Expanded(
                              child: Text(
                                spoiled
                                    ? 'KHÔNG NÊN SỬ DỤNG'
                                    : res.blocked
                                    ? 'CHƯA THỂ ĐÁNH GIÁ ĐẦY ĐỦ'
                                    : switch (res.tier) {
                                        'tier_1_fresh' => 'MỨC CẢM QUAN: TƯƠI',
                                        'tier_2_acceptable' =>
                                          'MỨC CẢM QUAN: CẦN THEO DÕI',
                                        'tier_3_warning' =>
                                          'MỨC CẢM QUAN: CẦN CHÚ Ý',
                                        _ => 'ĐÁNH GIÁ CẢM QUAN',
                                      },
                                style: context.text.titleMedium?.copyWith(
                                  color: tierColor,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (!res.blocked && res.expiresAt != null)
                          Text(res.score == null
                              ? 'Hạn sử dụng: ${res.expiresAt!.ddMMyyyy}'
                              : freshCheckDeadline(context.l10n, res.expiresAt!)),
                        if (!res.blocked && res.tier == 'tier_2_acceptable' &&
                            res.expiresAt?.isAfter(DateTime.now()) == true)
                          Text(context.l10n.freshUseSooner),
                        if (!res.blocked && res.expiresAt == null) ...[
                          Gap.gapXs,
                          const Text(
                            'Đã có đánh giá cảm quan, nhưng chưa đủ cơ sở để ước tính hạn sử dụng.',
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (!res.blocked && (res.score != null || questionnaire?.storageGuide.isNotEmpty == true))
                    FreshCheckEvidence(
                      guide: questionnaire?.storageGuide ?? const {},
                      score: res.score,
                      hasExpiry: res.expiresAt != null,
                      tier: item.storageTier,
                    ),
                  if (res.reasonsVi.isNotEmpty) ...[
                    Gap.gapMd,
                    Text(
                      'Đánh giá cảm quan:',
                      style: context.text.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Gap.gapXs,
                    for (final r in res.reasonsVi)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('• '),
                            Expanded(
                              child: Text(r, style: context.text.bodySmall),
                            ),
                          ],
                        ),
                      ),
                  ],
                  if (!spoiled && res.storageTipsVi.isNotEmpty) ...[
                    Gap.gapMd,
                    Text(
                      'Khuyến nghị bảo quản:',
                      style: context.text.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Gap.gapXs,
                    for (final tip in res.storageTipsVi)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: Row(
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
                            Expanded(
                              child: Text(tip, style: context.text.bodySmall),
                            ),
                          ],
                        ),
                      ),
                  ],
                  Gap.gapLg,
                  if (spoiled) ...[
                    Text(context.l10n.spoiledBatchReason),
                    Gap.gapMd,
                    PrimaryButton(
                      label: context.l10n.discardBatch,
                      onPressed: () => Navigator.pop(context, true),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: Text(context.l10n.keepBatchForLater),
                    ),
                  ] else
                    PrimaryButton(
                      label: 'Hoàn tất',
                      onPressed: () => Navigator.pop(context),
                    ),
                ],
              ),
            ),
          );
        }

        return FractionallySizedBox(
          heightFactor: 0.88,
          child: SheetBody(
            title: 'FreshCheck · ${item.name}',
            expandChild: true,
            showCloseButton: false,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (questionnaire != null &&
                    questionnaire.storageGuide.isNotEmpty)
                  IconButton(
                    tooltip: 'Tham khảo bảo quản & nguồn dữ liệu',
                    icon: const Icon(AppIcons.info),
                    onPressed: () => showAppBottomSheet<void>(
                      context,
                      builder: (_) => SheetBody(
                        title: 'Tham khảo bảo quản & nguồn dữ liệu',
                        child: SingleChildScrollView(
                          child: StorageReference(
                            guide: questionnaire.storageGuide,
                            tier: item.storageTier,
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
            child: questionsAsync!.when(
              loading: () =>
                  const Center(child: CircularProgressIndicator.adaptive()),
              error: (err, _) => Padding(
                padding: const EdgeInsets.symmetric(vertical: Gap.md),
                child: Column(
                  children: [
                    Icon(
                      AppIcons.warning,
                      size: 40,
                      color: context.colors.error,
                    ),
                    Gap.gapSm,
                    Text(
                      'Chưa có dữ liệu cảm quan cho nguyên liệu này.',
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
              ),
              data: (kb) {
                if (_questionIdentity != kb.identity) {
                  if (_questionIdentity != null) _clearAssessment(controller);
                  _answers = const FreshnessAnswerSet();
                  _axisErrors = const {};
                  _questionIdentity = kb.identity;
                }
                if (kb.questions.isEmpty) {
                  return const Text(
                    'Không có câu hỏi cảm quan cho nguyên liệu này.',
                  );
                }
                return FreshnessQuestionsForm(
                  key: ValueKey('${item.ingredientId}:${kb.identity}'),
                  questions: kb.questions,
                  answers: _answers,
                  axisErrors: _axisErrors,
                  enabled: !assessmentState.isLoading,
                  errorMessage: assessmentState.errorMessage,
                  onChanged: (next) {
                    final stale = next.changedAxesFrom(_answers);
                    setState(() {
                      _axisErrors = {
                        for (final e in _axisErrors.entries)
                          if (!stale.contains(e.key)) e.key: e.value,
                      };
                      _answers = next;
                    });
                  },
                  onSubmit: () async {
                    final empty = _answers.emptyOtherAxes;
                    if (empty.isNotEmpty ||
                        (_answers.selected.isEmpty && _answers.other.isEmpty)) {
                      setState(() {
                        _axisErrors = {
                          for (final a in empty)
                            a: 'Vui lòng nhập mô tả cho mục Khác.',
                        };
                      });
                      return;
                    }
                    _assessmentIdentity = kb.identity;
                    final res = await controller.submit(
                      batchId: item.id,
                      answers: _answers.selected,
                      otherAnswers: _answers.otherToSend,
                      storageMode: item.storageTier.backendWire,
                    );
                    if (!context.mounted || _assessmentIdentity != kb.identity)
                      return;
                    if (res == null) {
                      setState(
                        () => _axisErrors = Map.of(controller.value.axisErrors),
                      );
                      return;
                    }
                    if (!res.blocked && res.expiresAt != null) {
                      AppSnack.show(
                        context,
                        'Đã cập nhật hạn dùng cho lô thực phẩm.',
                      );
                    }
                  },
                );
              },
            ),
          ),
        );
      },
    );
  }
}
