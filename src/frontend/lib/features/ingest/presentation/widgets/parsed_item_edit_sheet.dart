import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/utils/formatters/quantity_format.dart';
import 'package:sweepfood/core/widgets/app_bottom_sheet.dart';
import 'package:sweepfood/core/widgets/option_picker_field.dart';
import 'package:sweepfood/features/catalog/domain/entities/ingredient.dart';
import 'package:sweepfood/features/catalog/presentation/controllers/ingredient_search_controller.dart';
import 'package:sweepfood/features/ingest/domain/entities/parsed_item_draft.dart';
import 'package:sweepfood/features/pantry/presentation/widgets/storage_tier_grid.dart';
import 'package:sweepfood/shared/domain/kitchen_unit_preview.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';
import 'package:sweepfood/shared/domain/storage_tier.dart';

typedef ParsedItemEditResult = ({
  String name,
  double quantity,
  MeasurementUnit unit,
  StorageTier storageTier,
  Ingredient? selectedIngredient,
  bool nameChanged,
});

/// Unified bottom sheet for editing a scanned/parsed ingredient draft across
/// Fridge, Receipt, and Voice review screens.
class ParsedItemEditSheet {
  const ParsedItemEditSheet._();

  static Future<void> show(
    BuildContext context, {
    required ParsedItemDraft item,
    required ValueChanged<ParsedItemEditResult> onSave,
    VoidCallback? onDelete,
    bool showIdentityHint = false,
  }) async {
    final l10n = context.l10n;
    final nameController = TextEditingController(text: item.name);
    final qtyController = TextEditingController(
      text: formatQuantityInput(item.quantity),
    );
    var selectedUnit = item.unit;
    var selectedTier = item.storageTier;
    Ingredient? selectedIngredient;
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
                            query = value;
                            selectedIngredient = null;
                          }),
                          decoration: InputDecoration(
                            labelText: l10n.pantryFieldName,
                          ),
                        ),
                        if (showIdentityHint) ...[
                          const SizedBox(height: Gap.xs),
                          Text(
                            l10n.fridgeReviewIdentityHint,
                            style: context.text.bodySmall,
                          ),
                        ],
                        const SizedBox(height: Gap.xs),
                        Consumer(
                          builder: (context, ref, _) {
                            final results = ref.watch(
                              ingredientSearchProvider(query),
                            );
                            return results.maybeWhen(
                              data: (items) {
                                if (items.isEmpty) {
                                  return const SizedBox.shrink();
                                }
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
                        Text(
                          l10n.reviewStorageTier,
                          style: context.text.labelMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: context.sweep.textSecondary,
                          ),
                        ),
                        const SizedBox(height: Gap.xs),
                        StorageTierGrid(
                          selected: selectedTier,
                          onSelected: (tier) =>
                              setState(() => selectedTier = tier),
                        ),
                      ],
                    ),
                  ),
                  Gap.gapMd,
                  Row(
                    children: [
                      if (onDelete != null) ...[
                        Expanded(
                          flex: 5,
                          child: OutlinedButton.icon(
                            onPressed: () {
                              onDelete();
                              ctx.pop();
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: context.colors.error,
                              side: BorderSide(
                                color: context.colors.error.withValues(
                                  alpha: 0.35,
                                ),
                              ),
                              minimumSize: const Size(0, 48),
                              padding: const EdgeInsets.symmetric(
                                horizontal: Gap.sm,
                              ),
                              shape: const RoundedRectangleBorder(
                                borderRadius: Radii.brMd,
                              ),
                            ),
                            icon: const Icon(AppIcons.trash, size: 17),
                            label: Text(
                              Localizations.localeOf(ctx).languageCode == 'vi'
                                  ? 'Xóa mục này'
                                  : l10n.commonDelete,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        const SizedBox(width: Gap.sm),
                      ],
                      Expanded(
                        flex: 6,
                        child: SheetWarmButton(
                          label: l10n.commonSave,
                          onPressed: () {
                            final name = nameController.text.trim();
                            final qty = double.tryParse(
                              qtyController.text.trim().replaceAll(',', '.'),
                            );
                            final resolvedName =
                                name.isEmpty ? item.name : name;
                            final resolvedQty =
                                (qty != null && qty > 0) ? qty : item.quantity;
                            onSave((
                              name: resolvedName,
                              quantity: resolvedQty,
                              unit: selectedUnit,
                              storageTier: selectedTier,
                              selectedIngredient: selectedIngredient,
                              nameChanged: resolvedName != item.name,
                            ));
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
  }
}
