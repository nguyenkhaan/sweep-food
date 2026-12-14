// lib/features/ingest/presentation/screens/receipt_review_screen.dart
// I-05 Kiểm tra danh sách từ hóa đơn
// Design: ReceiptReview.dc.html

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/utils/extensions/date_time_x.dart';
import 'package:sweepfood/core/utils/formatters/quantity_format.dart';
import 'package:sweepfood/core/widgets/app_bottom_sheet.dart';
import 'package:sweepfood/core/widgets/app_snackbar.dart';
import 'package:sweepfood/core/widgets/emerald_split_header.dart';
import 'package:sweepfood/core/widgets/option_picker_field.dart';
import 'package:sweepfood/features/catalog/domain/entities/ingredient.dart';
import 'package:sweepfood/features/catalog/presentation/controllers/ingredient_search_controller.dart';
import 'package:sweepfood/features/ingest/domain/entities/parsed_item_draft.dart';
import 'package:sweepfood/features/ingest/domain/entities/scan_job.dart';
import 'package:sweepfood/features/ingest/domain/entities/scan_type.dart';
import 'package:sweepfood/features/ingest/presentation/controllers/receipt_review_controller.dart';
import 'package:sweepfood/features/ingest/presentation/widgets/parsed_item_row.dart';
import 'package:sweepfood/features/ingest/presentation/widgets/scan_source_photo_card.dart';
import 'package:sweepfood/features/pantry/presentation/widgets/expiry_freshness_row.dart';
import 'package:sweepfood/shared/domain/kitchen_unit_preview.dart';
import 'package:sweepfood/shared/domain/storage_tier.dart';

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
                  if (!isFridge)
                    ScanSourcePhotoCard(
                      sourcePath: job.sourcePath,
                      title: state.purchaseDate != null
                          ? '${state.storeName} · ${state.purchaseDate!.ddMM}'
                          : state.storeName,
                      retakeLabel: l10n.reviewRetake,
                      fallbackIcon: AppIcons.receipt,
                      onRetake: () => context.pop(),
                    ),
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
    final l10n = context.l10n;
    final nameController = TextEditingController(text: item.name);
    final qtyController = TextEditingController(
      text: formatQuantityInput(item.quantity),
    );
    var selectedUnit = item.unit;
    var selectedTier = item.storageTier;
    final isFridge = job.type == ScanType.fridge;
    Ingredient? selectedIngredient;
    var useManualName = false;
    var query = item.name;

    await showAppBottomSheet<void>(
      context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final parsedQty =
              double.tryParse(qtyController.text.trim().replaceAll(',', '.')) ??
              0;
          final conversionPreview = kitchenUnitPreview(
            quantity: parsedQty,
            unit: selectedUnit,
            ingredientName: nameController.text,
          );
          return SheetBody(
            icon: AppIcons.edit,
            title: l10n.reviewEditItem,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SheetGroupCard(
                    padding: const EdgeInsets.all(Gap.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: nameController,
                          onChanged: (value) => setState(() {
                            if (isFridge) {
                              query = value;
                              selectedIngredient = null;
                              useManualName = true;
                            }
                          }),
                          decoration: InputDecoration(
                            labelText: l10n.pantryFieldName,
                          ),
                        ),
                        if (isFridge) ...[
                          const SizedBox(height: Gap.xs),
                          Text(
                            l10n.fridgeReviewIdentityHint,
                            style: context.text.bodySmall,
                          ),
                          const SizedBox(height: Gap.xs),
                          Consumer(
                            builder: (context, ref, _) {
                              final results = ref.watch(
                                ingredientSearchProvider(query),
                              );
                              return results.maybeWhen(
                                data: (items) => LayoutBuilder(
                                  builder: (context, constraints) {
                                    final maxLabelWidth =
                                        (constraints.maxWidth - 40).clamp(
                                          80.0,
                                          double.infinity,
                                        );
                                    return Wrap(
                                      spacing: Gap.xs,
                                      runSpacing: Gap.xxs,
                                      children: [
                                        for (final ingredient in items.take(8))
                                          ActionChip(
                                            label: ConstrainedBox(
                                              constraints: BoxConstraints(
                                                maxWidth: maxLabelWidth,
                                              ),
                                              child: Text(
                                                ingredient.name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            onPressed: () => setState(() {
                                              selectedIngredient = ingredient;
                                              useManualName = false;
                                              nameController.text =
                                                  ingredient.name;
                                              query = ingredient.name;
                                            }),
                                          ),
                                      ],
                                    );
                                  },
                                ),
                                orElse: () => const SizedBox.shrink(),
                              );
                            },
                          ),
                        ],
                        Gap.gapSm,
                        Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: TextField(
                                controller: qtyController,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(
                                    RegExp(r'[0-9.,]'),
                                  ),
                                ],
                                onChanged: (_) => setState(() {}),
                                decoration: InputDecoration(
                                  labelText: l10n.pantryStatQuantity,
                                ),
                              ),
                            ),
                            const SizedBox(width: Gap.sm),
                            Expanded(
                              flex: 3,
                              child: AppPickerField(
                                labelText: l10n.reviewUnit,
                                valueText: selectedUnit.label,
                                onTap: () async {
                                  FocusManager.instance.primaryFocus?.unfocus();
                                  final picked = await showUnitPickerSheet(
                                    ctx,
                                    current: selectedUnit,
                                    title: l10n.reviewUnit,
                                  );
                                  if (picked != null) {
                                    setState(() => selectedUnit = picked);
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                        if (conversionPreview != null) ...[
                          const SizedBox(height: Gap.xs),
                          UnitConversionHint(text: conversionPreview),
                        ],
                        Gap.gapSm,
                        AppPickerField(
                          labelText: l10n.reviewStorageTier,
                          valueText: selectedTier.label(l10n),
                          onTap: () async {
                            FocusManager.instance.primaryFocus?.unfocus();
                            final picked = await showOptionPickerSheet<StorageTier>(
                              ctx,
                              title: l10n.reviewStorageTier,
                              icon: AppIcons.pantry,
                              current: selectedTier,
                              options: [
                                for (final t in StorageTier.values)
                                  (
                                    value: t,
                                    label: t.label(l10n),
                                    icon: AppIcons.forTier(t),
                                  ),
                              ],
                            );
                            if (picked != null) {
                              setState(() => selectedTier = picked);
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                  Gap.gapMd,
                  Row(
                    children: [
                      Expanded(
                        flex: 5,
                        child: OutlinedButton.icon(
                          onPressed: () {
                            controller.removeItem(index);
                            ctx.pop();
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: context.colors.error,
                            side: BorderSide(
                              color: context.colors.error.withValues(alpha: 0.35),
                            ),
                            minimumSize: const Size(0, 48),
                            padding: const EdgeInsets.symmetric(
                              horizontal: Gap.sm,
                            ),
                            shape: const RoundedRectangleBorder(
                              borderRadius: Radii.brMd,
                            ),
                          ),
                          icon: const Icon(AppIcons.trash, size: 16),
                          label: Text(
                            l10n.reviewRemoveItem,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const SizedBox(width: Gap.sm),
                      Expanded(
                        flex: 5,
                        child: SheetWarmButton(
                          icon: AppIcons.check,
                          label: l10n.commonSave,
                          onPressed: () {
                            final qty =
                                double.tryParse(
                                  qtyController.text.trim().replaceAll(',', '.'),
                                ) ??
                                (isFridge ? 0 : item.quantity);
                            final newName = nameController.text.trim();
                            final renamed = newName != item.name;
                            controller.updateItem(
                              index,
                              item.copyWith(
                                name: newName,
                                quantity: qty,
                                unit: selectedUnit,
                                // The food group follows the smart-parser match.
                                category:
                                    selectedIngredient?.category ??
                                    (useManualName || renamed
                                        ? ''
                                        : item.category),
                                storageTier: selectedTier,
                                isExpiryWarn: false,
                                photoConfidence: null,
                                ingredientId:
                                    selectedIngredient?.id ??
                                    (useManualName || renamed
                                        ? null
                                        : item.ingredientId),
                                freshness:
                                    renamed ||
                                        useManualName ||
                                        selectedIngredient != null ||
                                        selectedTier != item.storageTier
                                    ? null
                                    : item.freshness,
                              ),
                            );
                            // Renamed: let the smart parser look at the new name.
                            if (renamed && !isFridge) {
                              controller.rematchItem(index);
                            }
                            ctx.pop();
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    nameController.dispose();
    qtyController.dispose();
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
