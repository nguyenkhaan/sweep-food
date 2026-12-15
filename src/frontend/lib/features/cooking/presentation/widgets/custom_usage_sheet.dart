import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/app/theme/app_typography.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/utils/extensions/date_time_x.dart';
import 'package:sweepfood/core/utils/formatters/quantity_format.dart';
import 'package:sweepfood/core/widgets/app_bottom_sheet.dart';
import 'package:sweepfood/features/cooking/domain/entities/cook_confirmation.dart';
import 'package:sweepfood/features/cooking/domain/entities/cook_result.dart';
import 'package:sweepfood/features/cooking/domain/entities/cooking_preview.dart';
import 'package:sweepfood/features/cooking/presentation/controllers/cooking_controller.dart';
import 'package:sweepfood/features/cooking/presentation/controllers/custom_usage_controller.dart';
import 'package:sweepfood/features/pantry/presentation/controllers/pantry_list_controller.dart';

/// D-04 — "Điều chỉnh lượng đã dùng" (Concept B · Format 1 Crisp Sheet).
class CustomUsageSheet extends ConsumerStatefulWidget {
  const CustomUsageSheet({
    required this.preview,
    required this.dishName,
    super.key,
  });

  final CookingPreview preview;
  final String dishName;

  static Future<void> show(
    BuildContext context, {
    required CookingPreview preview,
    required String dishName,
  }) async {
    final result = await showAppBottomSheet<CookResult>(
      context,
      builder: (_) => CustomUsageSheet(preview: preview, dishName: dishName),
    );
    if (result != null && context.mounted) {
      context.push(Routes.cookResult, extra: result);
    }
  }

  @override
  ConsumerState<CustomUsageSheet> createState() => _State();
}

class _State extends ConsumerState<CustomUsageSheet> {
  bool _busy = false;
  bool _failed = false;

  String _quantityLabel(ProposedDeduction d, double value) {
    final quarters = value * 4;
    if (d.quarterSteps == null || quarters != quarters.roundToDouble()) {
      return formatQuantity(value, d.unit, decimals: 3);
    }
    final whole = quarters ~/ 4;
    final fraction = const ['', '¼', '½', '¾'][quarters.toInt() % 4];
    final number = whole == 0 && fraction.isNotEmpty
        ? fraction
        : '$whole$fraction';
    return '$number ${d.unit.label}';
  }

  Future<void> _edit(ProposedDeduction deduction, double current) async {
    final l10n = context.l10n;
    final form = GlobalKey<FormState>();
    String display(double value) {
      if (value == 0) return '0';
      // Keep very small non-zero portions distinguishable from zero.
      final number = value < 0.001
          ? value.toStringAsPrecision(3)
          : formatQuantityInput(value);
      return number.replaceAll('.', ',');
    }

    final initial = display(current);
    final maximum = display(deduction.quantity);
    var amount = current;
    final value = await showDialog<double>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(l10n.usageEdit),
        content: Form(
          key: form,
          child: TextFormField(
            autofocus: true,
            initialValue: initial,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              suffixText:
                  '/ ${formatQuantity(deduction.quantity, deduction.unit, decimals: 3)}',
              errorMaxLines: 2,
            ),
            validator: (raw) {
              final input = (raw ?? '').trim().replaceAll('.', ',');
              // A rounded proposal can be slightly higher than the exact stock.
              if (input == initial) {
                amount = current;
                return null;
              }
              final v = double.tryParse(input.replaceAll(',', '.'));
              if (v == null || !v.isFinite || v < 0) return l10n.usageRange;
              amount = input == maximum ? deduction.quantity : v;
              if (amount > deduction.quantity) return l10n.usageRange;
              return null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(dialog, amount);
            },
            child: Text(l10n.commonSave),
          ),
        ],
      ),
    );
    if (mounted && value != null) {
      ref
          .read(customUsageControllerProvider(widget.preview).notifier)
          .setUsage(deduction, value);
    }
  }

  Future<void> _confirm() async {
    if (_busy || _failed) return;
    setState(() => _busy = true);
    try {
      final usage = ref.read(customUsageControllerProvider(widget.preview));
      final lines = [
        for (final d in widget.preview.proposedDeductions)
          if ((usage['${d.recipeIngredientId}|${d.batchId}'] ?? d.quantity) > 0)
            ConsumptionLine(
              recipeIngredientId: d.recipeIngredientId,
              batchId: d.batchId,
              quantity:
                  usage['${d.recipeIngredientId}|${d.batchId}'] ?? d.quantity,
            ),
      ];
      final byBatch = <String, ConsumptionLine>{};
      for (final line in lines) {
        final previous = byBatch[line.batchId];
        byBatch[line.batchId] = ConsumptionLine(
          recipeIngredientId:
              previous?.recipeIngredientId ?? line.recipeIngredientId,
          batchId: line.batchId,
          quantity: (previous?.quantity ?? 0) + (line.quantity ?? 0),
        );
      }
      final consumptions = byBatch.values.toList();
      final result = await ref
          .read(cookingControllerProvider.notifier)
          .confirm(
            preview: widget.preview,
            mode: CookMode.custom,
            dishName: widget.dishName,
            consumptions: consumptions,
          );
      if (mounted) Navigator.of(context).pop(result);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final preview = widget.preview;
    final usage = ref.watch(customUsageControllerProvider(preview));
    final notifier = ref.read(customUsageControllerProvider(preview).notifier);
    final pantryItems =
        ref.watch(pantryListControllerProvider).asData?.value ?? const [];
    final byId = {for (final i in pantryItems) i.id: i};
    final sweep = context.sweep;
    final cs = context.colors;

    return SheetBody(
      icon: AppIcons.filter,
      title: context.l10n.customUsageTitle,
      subtitle: widget.dishName,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (preview.hasMissingIngredients) ...[
            Text(context.l10n.cookPartialStockNotice),
            Gap.gapSm,
          ],
          if (preview.proposedDeductions.isEmpty) ...[
            Text(context.l10n.cookNoTrackedStock),
            Gap.gapSm,
          ],
          Flexible(
            child: SingleChildScrollView(
              child: SheetGroupCard(
                child: Column(
                  children: [
                    for (
                      var idx = 0;
                      idx < preview.proposedDeductions.length;
                      idx++
                    ) ...[
                      if (idx > 0) Divider(height: 1, color: sweep.hairline),
                      Builder(
                        builder: (context) {
                          final d = preview.proposedDeductions[idx];
                          final steps = d.quarterSteps;
                          final item = byId[d.batchId];
                          final name = item?.name ?? context.l10n.catOther;
                          final key = '${d.recipeIngredientId}|${d.batchId}';
                          final value = (usage[key] ?? d.quantity).clamp(
                            0.0,
                            d.quantity == 0 ? 1.0 : d.quantity,
                          );
                          return Padding(
                            padding: const EdgeInsets.fromLTRB(
                              Gap.md,
                              Gap.sm + 4,
                              Gap.md,
                              Gap.xs,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        name,
                                        style: context.text.titleSmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                    ),
                                    Text(
                                      '${_quantityLabel(d, value)}'
                                      ' / ${_quantityLabel(d, d.quantity)}',
                                      style: AppTypography.tabular(
                                        context.text.labelMedium?.copyWith(
                                          color: cs.primary,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (item != null)
                                  Text(
                                    [
                                      item.storageTier.label(context.l10n),
                                      if (item.expiryDate != null)
                                        item.expiryDate!.ddMMyyyy,
                                    ].join(' · '),
                                    style: context.text.bodySmall,
                                  ),
                                Row(
                                  children: [
                                    IconButton(
                                      tooltip: context.l10n.usageEdit,
                                      onPressed: _busy || _failed
                                          ? null
                                          : () => _edit(d, value),
                                      icon: const Icon(Icons.edit_outlined),
                                    ),
                                    Expanded(
                                      child: SliderTheme(
                                        data: SliderTheme.of(context).copyWith(
                                          activeTrackColor: cs.primary,
                                          inactiveTrackColor: sweep.subtleFill,
                                          thumbColor: cs.primary,
                                          trackHeight: 5,
                                          activeTickMarkColor: cs.onPrimary,
                                          inactiveTickMarkColor: cs.primary,
                                        ),
                                        child: Slider(
                                          value:
                                              steps != null &&
                                                  value == d.quantity
                                              ? steps / 4
                                              : value,
                                          max: steps != null
                                              ? steps / 4
                                              : d.quantity == 0
                                              ? 1
                                              : d.quantity,
                                          divisions: steps ?? 10,
                                          label: steps != null
                                              ? _quantityLabel(d, value)
                                              : d.quantity > 0
                                              ? '${(100 * value / d.quantity).round()}%'
                                              : '0%',
                                          semanticFormatterCallback:
                                              steps == null
                                              ? null
                                              : (v) => _quantityLabel(
                                                  d,
                                                  v.clamp(0.0, d.quantity),
                                                ),
                                          onChanged:
                                              _busy ||
                                                  _failed ||
                                                  d.quantity <= 0
                                              ? null
                                              : (v) => notifier.slide(d, v),
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: context.l10n.usageFull,
                                      onPressed: _busy || _failed
                                          ? null
                                          : () => notifier.setUsage(
                                              d,
                                              d.quantity,
                                            ),
                                      icon: const Icon(AppIcons.check),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          Gap.gapMd,
          if (_failed) ...[Text(context.l10n.cookReviewAgain), Gap.gapMd],
          Row(
            children: [
              Expanded(
                flex: 4,
                child: SheetCancelButton(
                  label: context.l10n.commonCancel,
                  onPressed: _busy ? null : () => Navigator.of(context).pop(),
                ),
              ),
              const SizedBox(width: Gap.sm),
              Expanded(
                flex: 6,
                child: SheetWarmButton(
                  label: context.l10n.commonConfirm,
                  icon: AppIcons.check,
                  loading: _busy,
                  onPressed: _busy || _failed ? null : _confirm,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
