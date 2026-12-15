// lib/features/ingest/presentation/screens/receipt_review_screen.dart
// I-05 Kiểm tra danh sách từ hóa đơn
// Design: ReceiptReview.dc.html

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/utils/extensions/date_time_x.dart';
import 'package:sweepfood/core/widgets/app_snackbar.dart';
import 'package:sweepfood/core/widgets/emerald_split_header.dart';
import 'package:sweepfood/features/ingest/domain/entities/parsed_item_draft.dart';
import 'package:sweepfood/features/ingest/domain/entities/scan_job.dart';
import 'package:sweepfood/features/ingest/domain/entities/scan_type.dart';
import 'package:sweepfood/features/ingest/presentation/controllers/receipt_review_controller.dart';
import 'package:sweepfood/features/ingest/presentation/widgets/ingredient_crop_screen.dart';
import 'package:sweepfood/features/ingest/presentation/widgets/parsed_item_edit_sheet.dart';
import 'package:sweepfood/features/ingest/presentation/widgets/parsed_item_row.dart';
import 'package:sweepfood/features/ingest/presentation/widgets/scan_source_photo_card.dart';
import 'package:sweepfood/features/pantry/presentation/widgets/expiry_freshness_row.dart';

/// I-05 — Kiểm tra & chọn lưu danh sách nguyên liệu từ hóa đơn.
class ReceiptReviewScreen extends ConsumerWidget {
  const ReceiptReviewScreen({required this.job, super.key});

  final ScanJob job;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final state = ref.watch(receiptReviewControllerProvider(job));
    final controller = ref.read(receiptReviewControllerProvider(job).notifier);
    final sweep = context.sweep;
    final isEmpty = state.items.isEmpty;
    final isFridge = job.type == ScanType.fridge;
    final canCrop = isFridge && job.sourcePath?.trim().isNotEmpty == true;
    final hasOpaqueContainers = job.warnings.contains('ITEMS_IN_OPAQUE_CONTAINERS');
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    // "All ticked" means every supported food; unsupported ones stay unticked.
    final supportedIdx = [
      for (var i = 0; i < state.items.length; i++)
        if (isFridge || state.items[i].isSupported) i,
    ];
    final allSelected =
        supportedIdx.isNotEmpty && supportedIdx.every(state.isSelected);

    return EmeraldSystemOverlay(
      child: PopScope(
        canPop: !state.saving,
        child: AbsorbPointer(
          absorbing: state.saving,
          child: Scaffold(
        backgroundColor: context.colors.surface,
        body: Column(
          children: [
            EmeraldSplitHeader(
              title: isFridge ? l10n.fridgeReviewTitle : l10n.reviewReceiptTitle(state.items.length),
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
                  if (isFridge) ...[
                    if (job.sourcePath != null && job.sourcePath!.trim().isNotEmpty) ...[
                      ScanSourcePhotoCard(
                        sourcePath: job.sourcePath,
                        title: l10n.fridgeCaptureTitle,
                        retakeLabel: l10n.reviewRetake,
                        fallbackIcon: AppIcons.camera,
                        onRetake: () => context.pop(),
                      ),
                      Gap.gapSm,
                    ],
                    Text(l10n.fridgeReviewIntro, style: context.text.bodyMedium),
                    if (canCrop && !isEmpty)
                      Text(l10n.fridgeCropHint, style: context.text.bodySmall),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        hasOpaqueContainers ? AppIcons.info : AppIcons.add,
                      ),
                      title: Text(
                        hasOpaqueContainers
                            ? l10n.fridgeOpaque
                            : (isVi
                                  ? 'Thiếu nguyên liệu trong ảnh? Chạm để thêm tay.'
                                  : 'Missing an item from the photo? Tap to add manually.'),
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
                  ],
                  if (!isFridge) ...[
                    ScanSourcePhotoCard(
                      sourcePath: job.sourcePath,
                      title: state.purchaseDate != null
                          ? '${state.storeName} · ${state.purchaseDate!.ddMM}'
                          : state.storeName,
                      retakeLabel: l10n.reviewRetake,
                      fallbackIcon: AppIcons.receipt,
                      onRetake: () => context.pop(),
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(AppIcons.add),
                      title: Text(
                        isVi
                            ? 'Thiếu nguyên liệu trong hóa đơn? Chạm để thêm tay.'
                            : 'Missing an item from the receipt? Tap to add manually.',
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
                  ],
                  Gap.gapMd,
                  if (isEmpty)
                    _EmptyReceiptResult(job: job)
                  else ...[
                    Row(
                      children: [
                        Expanded(
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: '${state.selectedCount}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                TextSpan(
                                  text: l10n.reviewSelectedOf(state.items.length),
                                  style: TextStyle(color: sweep.textTertiary),
                                ),
                              ],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.bodySmall,
                          ),
                        ),
                        const SizedBox(width: Gap.xs),
                        GestureDetector(
                          onTap: allSelected
                              ? controller.deselectAll
                              : controller.selectAll,
                          child: Text(
                            allSelected
                                ? l10n.reviewDeselectAll
                                : l10n.reviewSelectAll,
                            style: context.text.bodySmall?.copyWith(
                              color: context.colors.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Gap.gapSm,
                    for (var i = 0; i < state.items.length; i++) ...[
                      ParsedItemRow(
                        item: state.items[i],
                        selected: state.isSelected(i),
                        unsupported: !isFridge && !state.items[i].isSupported,
                        showMissingQuantity: isFridge,
                        onCrop: !canCrop ? null : () async {
                          final updated = await Navigator.of(context).push<ParsedItemDraft>(
                            MaterialPageRoute(builder: (_) => IngredientCropScreen(
                              path: job.sourcePath!,
                              item: state.items[i],
                            )),
                          );
                          if (updated != null && context.mounted) {
                            controller.updateItem(i, updated);
                          }
                        },
                        onToggle: () => controller.toggleItem(i),
                        onEdit: () =>
                            _editItem(context, i, state.items[i], controller),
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
                          onStorageTierChanged: (tier) =>
                              controller.setItemStorageTier(i, tier),
                        ),
                      ),
                      const SizedBox(height: Gap.sm),
                    ],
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
            child: isEmpty
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FilledButton.icon(
                        onPressed: () => context.push(
                          '${Routes.pantry}/${Routes.addIngredient}',
                        ),
                        icon: const Icon(AppIcons.add, size: 18),
                        label: Text(l10n.chooserManual),
                        style: FilledButton.styleFrom(
                          backgroundColor: sweep.ctaWarm,
                          foregroundColor: sweep.onCtaWarm,
                          minimumSize: const Size.fromHeight(50),
                          shape: const RoundedRectangleBorder(
                            borderRadius: Radii.brMd,
                          ),
                        ),
                      ),
                      const SizedBox(height: Gap.xs),
                      TextButton.icon(
                        onPressed: () => context.pop(),
                        icon: const Icon(AppIcons.refresh, size: 17),
                        label: Text(l10n.reviewRetake),
                      ),
                    ],
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!isFridge && state.hasSelectedUnsupported) ...[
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
                        onPressed:
                            state.saving || state.selectedCount == 0 ||
                                (!isFridge && state.hasSelectedUnsupported)
                            ? null
                            : () async {
                                try {
                                  final count = state.selectedCount;
                                  await controller.saveSelectedToPantry();
                                  if (!context.mounted) return;
                                  AppSnack.show(
                                    context,
                                    context.l10n.scanAddedCountToPantry(count),
                                  );
                                  context.go(Routes.pantry);
                                } on MissingFridgeDetailsException {
                                  if (!context.mounted) return;
                                  AppSnack.show(context, context.l10n.fridgeReviewMissingDetails);
                                } on Object catch (e) {
                                  if (!context.mounted) return;
                                  AppSnack.show(
                                    context,
                                    context.saveErrorMessage(e),
                                  );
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
                        child: state.saving ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)) : Text(
                          state.selectedCount > 0
                              ? l10n.reviewAddCount(state.selectedCount)
                              : l10n.reviewPickAtLeastOne,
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
        ),
      ),
    );
  }

  Future<void> _editItem(
    BuildContext context,
    int index,
    ParsedItemDraft item,
    ReceiptReviewController controller,
  ) async {
    final isFridge = job.type == ScanType.fridge;
    await ParsedItemEditSheet.show(
      context,
      item: item,
      showIdentityHint: isFridge,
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
            isExpiryWarn: false,
            photoConfidence: null,
            ingredientId: selectedIngredient?.id ??
                (renamed ? null : item.ingredientId),
            freshness: renamed ||
                    selectedIngredient != null ||
                    res.storageTier != item.storageTier
                ? null
                : item.freshness,
          ),
        );
        if (renamed && selectedIngredient == null && !isFridge) {
          controller.rematchItem(index);
        }
      },
    );
  }
}

class _EmptyReceiptResult extends StatelessWidget {
  const _EmptyReceiptResult({required this.job});

  final ScanJob job;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sweep = context.sweep;
    final rawText = job.rawText?.trim();

    return Container(
      padding: const EdgeInsets.all(Gap.lg),
      decoration: BoxDecoration(
        color: sweep.subtleFill,
        borderRadius: Radii.brLg,
        border: Border.all(color: sweep.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            AppIcons.search,
            color: context.colors.primary,
            size: 28,
          ),
          Gap.gapSm,
          Text(
            l10n.reviewReceiptPartialTitle,
            style: context.text.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: Gap.xs),
          Text(
            l10n.reviewReceiptPartialBody,
            style: context.text.bodyMedium?.copyWith(
              color: sweep.textSecondary,
            ),
          ),
          if (rawText != null && rawText.isNotEmpty) ...[
            Gap.gapMd,
            Text(
              l10n.reviewReceiptRawText,
              style: context.text.labelLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: Gap.xs),
            Text(
              rawText,
              maxLines: 8,
              overflow: TextOverflow.ellipsis,
              style: context.text.bodySmall?.copyWith(
                color: sweep.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
