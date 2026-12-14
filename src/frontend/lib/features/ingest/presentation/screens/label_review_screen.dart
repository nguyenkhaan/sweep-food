// lib/features/ingest/presentation/screens/label_review_screen.dart
// I-03 Kiểm tra thông tin tem nhãn
// Design: LabelReview.dc.html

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
import 'package:sweepfood/core/widgets/confidence_field.dart';
import 'package:sweepfood/core/widgets/emerald_split_header.dart';
import 'package:sweepfood/core/widgets/option_picker_field.dart';
import 'package:sweepfood/features/catalog/domain/entities/ingredient.dart';
import 'package:sweepfood/features/catalog/presentation/controllers/ingredient_search_controller.dart';
import 'package:sweepfood/features/ingest/domain/entities/parsed_item_draft.dart';
import 'package:sweepfood/features/ingest/domain/entities/scan_job.dart';
import 'package:sweepfood/features/ingest/presentation/controllers/label_review_controller.dart';
import 'package:sweepfood/features/ingest/presentation/widgets/scan_source_photo_card.dart';
import 'package:sweepfood/features/pantry/presentation/widgets/expiry_freshness_row.dart';
import 'package:sweepfood/features/pantry/presentation/widgets/storage_tier_grid.dart';
import 'package:sweepfood/shared/domain/kitchen_unit_preview.dart';

/// I-03 — Kiểm tra & chỉnh sửa thông tin bóc tách từ tem nhãn OCR.
class LabelReviewScreen extends ConsumerWidget {
  const LabelReviewScreen({required this.job, super.key});

  final ScanJob job;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final draft = ref.watch(labelReviewControllerProvider(job));
    final controller = ref.read(labelReviewControllerProvider(job).notifier);
    final sweep = context.sweep;
    final fieldCount = job.fieldCount ?? 0;

    return EmeraldSystemOverlay(
      child: Scaffold(
        backgroundColor: context.colors.surface,
        body: Column(
          children: [
            EmeraldSplitHeader(
              title: l10n.reviewLabelTitle,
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
                  ScanSourcePhotoCard(
                    sourcePath: job.sourcePath,
                    title: l10n.reviewLabelPhoto,
                    retakeLabel: l10n.reviewRetake,
                    fallbackIcon: AppIcons.receipt,
                    onRetake: () => context.pop(),
                  ),
                  Gap.gapMd,
                  if (fieldCount > 0) ...[
                    _Banner(text: l10n.reviewFieldsRead(fieldCount)),
                    Gap.gapMd,
                  ],
                  ConfidenceField(
                    label: l10n.pantryFieldName,
                    value: draft.name.isEmpty ? '—' : draft.name,
                    errorText: draft.isSupported
                        ? null
                        : l10n.ingredientUnsupportedRetry,
                    onTap: () => _editName(context, draft.name, controller),
                  ),
                  Gap.gapSm,
                  ConfidenceField(
                    label: l10n.reviewNetWeight,
                    value: '${draft.quantity.round()} ${draft.unit.label}',
                    onTap: () => _editQuantity(context, draft, controller),
                  ),
                  Gap.gapSm,
                  ConfidenceField(
                    label: l10n.reviewPackedDate,
                    value: draft.packedDate.ddMMyyyyOrDash,
                    onTap: () async {
                      final date = await showDatePicker(
                        context: context,
                        initialDate: draft.packedDate ?? DateTime.now(),
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2030),
                      );
                      if (date != null) controller.setPackedDate(date);
                    },
                  ),
                  Gap.gapMd,
                  ExpiryFreshnessRow(
                    itemName: draft.name,
                    storageTier: draft.storageTier,
                    expiryDate: draft.expiryDate,
                    freshness: draft.freshness,
                    masterIngredientId: draft.ingredientId,
                    needsReview: draft.isExpiryWarn,
                    onDiscard: () => context.go(Routes.pantry),
                    onChanged: controller.setExpiry,
                    onStorageTierChanged: controller.setStorageTier,
                  ),
                  Gap.gapMd,
                  Text(
                    l10n.reviewStorageTier,
                    style: context.text.labelMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: sweep.textSecondary,
                    ),
                  ),
                  Gap.gapXs,
                  StorageTierGrid(
                    selected: draft.storageTier,
                    onSelected: controller.setStorageTier,
                  ),
                  Gap.gapMd,
                  ConfidenceField(
                    label: l10n.reviewCategory,
                    value: draft.category.isEmpty
                        ? l10n.pantryFieldCategoryAuto
                        : draft.category,
                    trailingIcon: AppIcons.lock,
                  ),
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
            child: FilledButton(
              onPressed: !draft.isValid || !draft.isSupported
                  ? null
                  : () async {
                      try {
                        await controller.saveToPantry();
                        if (!context.mounted) return;
                        AppSnack.show(
                          context,
                          context.l10n.scanAddedToPantry(draft.name),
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
                shape: const RoundedRectangleBorder(borderRadius: Radii.brMd),
              ),
              child: Text(
                l10n.pantryAddToPantry,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _editName(
    BuildContext context,
    String initial,
    LabelReviewController controller,
  ) async {
    final l10n = context.l10n;
    final nameController = TextEditingController(text: initial);
    var query = initial;
    Ingredient? selectedIngredient;

    await showAppBottomSheet<void>(
      context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => SheetBody(
          icon: AppIcons.edit,
          title: l10n.pantryFieldName,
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
                        autofocus: true,
                        onChanged: (value) => setState(() {
                          query = value;
                          selectedIngredient = null;
                        }),
                        decoration: InputDecoration(
                          labelText: l10n.pantryFieldName,
                          hintText: l10n.reviewNameHint,
                        ),
                      ),
                      const SizedBox(height: Gap.xs),
                      Consumer(
                        builder: (context, ref, _) {
                          final results = ref.watch(
                            ingredientSearchProvider(query),
                          );
                          return results.maybeWhen(
                            data: (items) {
                              if (items.isEmpty) return const SizedBox.shrink();
                              return LayoutBuilder(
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
                                            nameController.text =
                                                ingredient.name;
                                            query = ingredient.name;
                                          }),
                                        ),
                                    ],
                                  );
                                },
                              );
                            },
                            orElse: () => const SizedBox.shrink(),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                Gap.gapMd,
                SheetWarmButton(
                  label: l10n.commonSave,
                  onPressed: () async {
                    final text = nameController.text.trim();
                    if (selectedIngredient != null) {
                      controller.selectCatalogIngredient(
                        name: selectedIngredient!.name,
                        ingredientId: selectedIngredient!.id,
                        category: selectedIngredient!.category,
                      );
                      ctx.pop();
                      return;
                    }
                    if (text.isNotEmpty) {
                      controller.setName(text);
                      ctx.pop();
                      await controller.rematchName();
                      return;
                    }
                    ctx.pop();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _editQuantity(
    BuildContext context,
    ParsedItemDraft draft,
    LabelReviewController controller,
  ) async {
    final qtyController = TextEditingController(
      text: formatQuantityInput(draft.quantity),
    );
    var selectedUnit = draft.unit;
    final l10n = context.l10n;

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
            ingredientName: draft.name,
          );
          return SheetBody(
            icon: AppIcons.scale,
            title: l10n.reviewNetWeight,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SheetGroupCard(
                  padding: const EdgeInsets.all(Gap.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: qtyController,
                              autofocus: true,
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
                    ],
                  ),
                ),
                Gap.gapMd,
                SheetWarmButton(
                  label: l10n.commonSave,
                  onPressed: () {
                    final qty = double.tryParse(
                      qtyController.text.trim().replaceAll(',', '.'),
                    );
                    if (qty != null && qty > 0) {
                      controller.setQuantity(qty);
                      controller.setUnit(selectedUnit);
                    }
                    ctx.pop();
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: Gap.sm),
      decoration: BoxDecoration(
        color: context.colors.primaryContainer,
        borderRadius: Radii.brMd,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            AppIcons.checkCircle,
            size: 16,
            color: context.colors.onPrimaryContainer,
          ),
          const SizedBox(width: Gap.xs),
          Expanded(
            child: Text(
              text,
              style: context.text.bodySmall?.copyWith(
                color: context.colors.onPrimaryContainer,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
