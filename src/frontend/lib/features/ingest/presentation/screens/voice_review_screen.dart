// lib/features/ingest/presentation/screens/voice_review_screen.dart
// I-07 Kiểm tra kết quả từ giọng nói
// Unified with Fridge & Receipt review UI (ParsedItemRow + ParsedItemEditSheet).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/widgets/app_snackbar.dart';
import 'package:sweepfood/core/widgets/emerald_split_header.dart';
import 'package:sweepfood/features/ingest/domain/entities/parsed_item_draft.dart';
import 'package:sweepfood/features/ingest/domain/entities/scan_job.dart';
import 'package:sweepfood/features/ingest/presentation/controllers/voice_capture_controller.dart';
import 'package:sweepfood/features/ingest/presentation/widgets/parsed_item_edit_sheet.dart';
import 'package:sweepfood/features/ingest/presentation/widgets/parsed_item_row.dart';
import 'package:sweepfood/features/pantry/presentation/widgets/expiry_freshness_row.dart';

/// I-07 — Kiểm tra & chỉnh sửa danh sách bóc tách từ giọng nói.
class VoiceReviewScreen extends ConsumerWidget {
  const VoiceReviewScreen({required this.job, super.key});

  final ScanJob job;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final state = ref.watch(voiceCaptureControllerProvider(job));
    final controller = ref.read(voiceCaptureControllerProvider(job).notifier);
    final sweep = context.sweep;
    final isVi = Localizations.localeOf(context).languageCode == 'vi';

    return EmeraldSystemOverlay(
      child: Scaffold(
        backgroundColor: context.colors.surface,
        body: Column(
          children: [
            EmeraldSplitHeader(
              title: l10n.voiceReviewTitle,
              onBack: () => context.pop(),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  Gap.lg,
                  Gap.xs,
                  Gap.lg,
                  Gap.xxl * 2,
                ),
                children: [
                  if (state.transcript.isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.all(Gap.md),
                      decoration: BoxDecoration(
                        color: context.colors.surfaceContainerLowest,
                        borderRadius: Radii.brLg,
                        border: Border.all(color: sweep.hairline),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                AppIcons.mic,
                                size: 15,
                                color: context.colors.primary,
                              ),
                              const SizedBox(width: Gap.xs),
                              Expanded(
                                child: Text(
                                  isVi ? 'Nội dung đã nghe' : 'Transcript',
                                  style: context.text.labelMedium?.copyWith(
                                    color: sweep.textSecondary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              TextButton(
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: Gap.xs,
                                  ),
                                  minimumSize: const Size(0, 32),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                onPressed: () => context.pushReplacement(
                                  '${Routes.pantry}/${Routes.scanVoiceCapture}',
                                ),
                                child: Text(
                                  l10n.voiceRerecord,
                                  style: context.text.labelMedium?.copyWith(
                                    color: context.colors.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: Gap.xs),
                          Text(
                            '“${state.transcript}”',
                            style: context.text.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w500,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Gap.gapSm,
                  ],
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(AppIcons.add),
                    title: Text(l10n.scanAddRow),
                    subtitle: Text(
                      isVi
                          ? 'Thiếu nguyên liệu khi đọc? Chạm để thêm tay.'
                          : 'Missed an ingredient? Tap to add manually.',
                      style: context.text.bodySmall?.copyWith(
                        color: sweep.textSecondary,
                      ),
                    ),
                    trailing: const Icon(AppIcons.chevronRight),
                    onTap: () async {
                      final added = await context.push<ParsedItemDraft>(
                        '${Routes.pantry}/${Routes.addIngredient}?returnDraft=true',
                      );
                      if (added == null || !context.mounted) return;
                      controller.addItem(added);
                      AppSnack.show(
                        context,
                        isVi
                            ? 'Đã thêm “${added.name}” vào danh sách duyệt'
                            : 'Added “${added.name}” to the review list',
                      );
                    },
                  ),
                  Gap.gapXs,
                  Text(
                    l10n.voiceParsedCount(state.items.length),
                    style: context.text.labelMedium?.copyWith(
                      color: sweep.textSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (state.needsReview) ...[
                    Gap.gapSm,
                    Semantics(
                      liveRegion: true,
                      child: Container(
                        padding: const EdgeInsets.all(Gap.sm + 2),
                        decoration: BoxDecoration(
                          color: sweep.soon.bg,
                          borderRadius: Radii.brLg,
                          border: Border.all(
                            color: sweep.soon.fg.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              AppIcons.warning,
                              size: 18,
                              color: sweep.soon.fg,
                            ),
                            const SizedBox(width: Gap.xs + 2),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Cần kiểm tra lại kết quả',
                                    style: context.text.labelMedium?.copyWith(
                                      color: sweep.soon.fg,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  if (state.suspectedMissingCount > 0)
                                    Text(
                                      'Có thể thiếu ${state.suspectedMissingCount} nguyên liệu so với câu đã nghe. Hãy thêm dòng hoặc ghi lại.',
                                      style: context.text.bodySmall?.copyWith(
                                        color: sweep.textSecondary,
                                      ),
                                    ),
                                  if (state.hasSuspiciousQuantity)
                                    Text(
                                      'Có số lượng bất thường. Hãy chạm vào biểu tượng sửa để kiểm tra trước khi thêm.',
                                      style: context.text.bodySmall?.copyWith(
                                        color: sweep.textSecondary,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  Gap.gapSm,
                  for (var i = 0; i < state.items.length; i++) ...[
                    ParsedItemRow(
                      item: state.items[i],
                      selected: true,
                      unsupported: !state.items[i].isSupported,
                      onEdit: () =>
                          _editItem(context, i, state.items[i], controller),
                      onDelete: () => controller.removeItem(i),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        Gap.sm,
                        Gap.xs,
                        Gap.sm,
                        0,
                      ),
                      child: ExpiryFreshnessRow(
                        itemName: state.items[i].name,
                        storageTier: state.items[i].storageTier,
                        expiryDate: state.items[i].expiryDate,
                        freshness: state.items[i].freshness,
                        masterIngredientId: state.items[i].ingredientId,
                        onDiscard: () => controller.removeItem(i),
                        onChanged: (expiry, freshness) =>
                            controller.setItemExpiry(i, expiry, freshness),
                        onStorageTierChanged: (tier) => controller.updateItem(
                          i,
                          state.items[i].copyWith(
                            storageTier: tier,
                            freshness: tier == state.items[i].storageTier
                                ? state.items[i].freshness
                                : null,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: Gap.sm),
                  ],
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Container(
            padding: const EdgeInsets.all(Gap.md),
            decoration: BoxDecoration(
              color: context.colors.surfaceContainerLowest,
              border: Border(top: BorderSide(color: sweep.hairline)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (state.hasUnsupported) ...[
                  Text(
                    l10n.scanRemoveUnsupportedHint,
                    textAlign: TextAlign.center,
                    style: context.text.bodySmall?.copyWith(
                      color: context.colors.error,
                    ),
                  ),
                  const SizedBox(height: Gap.xs),
                ],
                FilledButton(
                  onPressed: state.items.isEmpty || state.hasUnsupported
                      ? null
                      : () async {
                          try {
                            final count = state.items.length;
                            await controller.saveAllToPantry();
                            if (!context.mounted) return;
                            AppSnack.show(
                              context,
                              context.l10n.scanAddedCountToPantry(count),
                            );
                            context.go(Routes.pantry);
                          } on Object catch (e) {
                            if (!context.mounted) return;
                            AppSnack.show(context, context.saveErrorMessage(e));
                          }
                        },
                  style: FilledButton.styleFrom(
                    backgroundColor: sweep.ctaWarm,
                    foregroundColor: sweep.onCtaWarm,
                    disabledBackgroundColor: sweep.subtleFill,
                    disabledForegroundColor: sweep.textTertiary,
                    minimumSize: const Size.fromHeight(50),
                    shape: const RoundedRectangleBorder(
                      borderRadius: Radii.brMd,
                    ),
                  ),
                  child: Text(
                    l10n.voiceAddCount(state.items.length),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _editItem(
    BuildContext context,
    int index,
    ParsedItemDraft item,
    VoiceCaptureController controller,
  ) async {
    await ParsedItemEditSheet.show(
      context,
      item: item,
      onDelete: () => controller.removeItem(index),
      onSave: (res) {
        final selectedIngredient = res.selectedIngredient;
        final renamed = res.nameChanged;
        controller.updateItem(
          index,
          item.copyWith(
            name: res.name,
            quantity: res.quantity,
            unit: res.unit,
            category: selectedIngredient?.category ??
                (renamed ? '' : item.category),
            storageTier: res.storageTier,
            ingredientId: selectedIngredient?.id ??
                (renamed ? null : item.ingredientId),
            freshness: renamed ||
                    selectedIngredient != null ||
                    res.storageTier != item.storageTier
                ? null
                : item.freshness,
          ),
        );
        if (renamed && selectedIngredient == null) {
          controller.rematchItem(index);
        }
      },
    );
  }
}
