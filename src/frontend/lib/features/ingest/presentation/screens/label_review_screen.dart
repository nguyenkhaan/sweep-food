// lib/features/ingest/presentation/screens/label_review_screen.dart
// I-03 Kiểm tra thông tin tem nhãn
// Design: LabelReview.dc.html

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/utils/extensions/date_time_x.dart';
import 'package:sweepfood/core/widgets/app_dialog.dart';
import 'package:sweepfood/core/widgets/app_snackbar.dart';
import 'package:sweepfood/core/widgets/confidence_field.dart';
import 'package:sweepfood/core/widgets/emerald_split_header.dart';
import 'package:sweepfood/core/widgets/option_picker_field.dart';
import 'package:sweepfood/features/ingest/domain/entities/parsed_item_draft.dart';
import 'package:sweepfood/features/ingest/domain/entities/scan_job.dart';
import 'package:sweepfood/features/ingest/presentation/controllers/label_review_controller.dart';
import 'package:sweepfood/features/pantry/presentation/widgets/expiry_freshness_row.dart';
import 'package:sweepfood/shared/domain/kitchen_unit_preview.dart';
import 'package:sweepfood/shared/domain/storage_tier.dart';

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
                  _Thumbnail(onRetake: () => context.pop()),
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
                  Wrap(
                    spacing: Gap.xs,
                    runSpacing: Gap.xs,
                    children: StorageTier.values.map((tier) {
                      final selected = draft.storageTier == tier;
                      return ChoiceChip(
                        label: Text(tier.label(l10n)),
                        selected: selected,
                        showCheckmark: false,
                        selectedColor: context.colors.primaryContainer,
                        backgroundColor: context.colors.surfaceContainerLowest,
                        side: BorderSide(
                          color: selected
                              ? context.colors.primary
                              : sweep.hairline,
                        ),
                        labelStyle: context.text.labelSmall?.copyWith(
                          letterSpacing: 0,
                          color: selected
                              ? context.colors.onPrimaryContainer
                              : sweep.textSecondary,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                        shape: const StadiumBorder(),
                        onSelected: (_) {
                          AppHaptics.selection();
                          controller.setStorageTier(tier);
                        },
                      );
                    }).toList(),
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
    final result = await _promptText(
      context,
      title: context.l10n.pantryFieldName,
      initial: initial,
      hint: context.l10n.reviewNameHint,
    );
    if (result != null && result.isNotEmpty) {
      controller.setName(result);
      // Give the smart parser another go at the new name.
      await controller.rematchName();
    }
  }

  Future<void> _editQuantity(
    BuildContext context,
    ParsedItemDraft draft,
    LabelReviewController controller,
  ) async {
    final qtyController = TextEditingController(
      text: draft.quantity == 0 ? '' : draft.quantity.toString(),
    );
    var selectedUnit = draft.unit;
    final l10n = context.l10n;

    await showDialog<void>(
      context: context,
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
          return AppDialog(
            title: l10n.reviewNetWeight,
            tone: AppDialogTone.primary,
            cancelLabel: l10n.commonCancel,
            confirmLabel: l10n.commonSave,
            onCancel: () => ctx.pop(),
            onConfirm: () {
              final qty = double.tryParse(
                qtyController.text.trim().replaceAll(',', '.'),
              );
              if (qty != null && qty > 0) {
                controller.setQuantity(qty);
                controller.setUnit(selectedUnit);
              }
              ctx.pop();
            },
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: qtyController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: l10n.pantryStatQuantity,
                  ),
                ),
                const SizedBox(height: Gap.sm),
                AppPickerField(
                  labelText: l10n.reviewUnit,
                  valueText: selectedUnit.label,
                  onTap: () async {
                    FocusManager.instance.primaryFocus?.unfocus();
                    final picked = await showUnitPickerSheet(
                      ctx,
                      current: selectedUnit,
                      title: l10n.reviewUnit,
                    );
                    if (picked != null) setState(() => selectedUnit = picked);
                  },
                ),
                if (conversionPreview != null) ...[
                  const SizedBox(height: Gap.xs),
                  UnitConversionHint(text: conversionPreview),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Future<String?> _promptText(
    BuildContext context, {
    required String title,
    required String initial,
    required String hint,
    bool number = false,
  }) {
    final textController = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AppDialog(
        title: title,
        tone: AppDialogTone.primary,
        cancelLabel: context.l10n.commonCancel,
        confirmLabel: context.l10n.commonSave,
        onCancel: () => ctx.pop(),
        onConfirm: () => ctx.pop(textController.text.trim()),
        content: TextField(
          controller: textController,
          autofocus: true,
          keyboardType: number ? TextInputType.number : null,
          decoration: InputDecoration(hintText: hint),
        ),
      ),
    );
  }
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail({required this.onRetake});

  final VoidCallback onRetake;

  @override
  Widget build(BuildContext context) {
    final sweep = context.sweep;

    return Row(
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: sweep.subtleFill,
            border: Border.all(color: sweep.hairline),
            borderRadius: Radii.brMd,
          ),
          child: Icon(
            AppIcons.receipt,
            size: 22,
            color: context.colors.primary,
          ),
        ),
        const SizedBox(width: Gap.md),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.l10n.reviewLabelPhoto,
              style: context.text.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            GestureDetector(
              onTap: onRetake,
              child: Text(
                context.l10n.reviewRetake,
                style: context.text.bodySmall?.copyWith(
                  color: context.colors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ],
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
