import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/utils/idempotency.dart';
import 'package:sweepfood/core/widgets/app_bottom_sheet.dart';
import 'package:sweepfood/core/widgets/option_picker_field.dart';
import 'package:sweepfood/features/settings/presentation/controllers/preferences_controller.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_list_item.dart';
import 'package:sweepfood/features/shopping_list/presentation/controllers/shopping_list_controller.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';

/// B-02 Thêm món thủ công (Concept B · Format 1 Crisp Sheet).
class AddShoppingItemSheet extends ConsumerStatefulWidget {
  const AddShoppingItemSheet({super.key});

  static Future<void> show(BuildContext context) =>
      showAppBottomSheet(context, builder: (_) => const AddShoppingItemSheet());

  @override
  ConsumerState<AddShoppingItemSheet> createState() => _State();
}

class _State extends ConsumerState<AddShoppingItemSheet> {
  final _name = TextEditingController();
  final _qty = TextEditingController(text: '1');
  late MeasurementUnit _unit = ref
      .read(preferencesControllerProvider)
      .defaultUnit;
  bool _busy = false;
  bool _failed = false;
  final _attempts = <(String, double, MeasurementUnit), String>{};
  double get _amount => double.tryParse(_qty.text.replaceAll(',', '.')) ?? 0;
  bool get _validAmount => _amount.isFinite && _amount > 0;
  bool get _valid => _name.text.trim().isNotEmpty && _validAmount;

  @override
  void dispose() {
    _name.dispose();
    _qty.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _name.text.trim();
    final qty = _amount;
    if (_busy || !_valid) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await ref
          .read(shoppingListControllerProvider.notifier)
          .addManualItem(
            ShoppingListItemDraft(name: name, quantity: qty, unit: _unit),
            idempotencyKey: _attempts.putIfAbsent((
              name,
              qty,
              _unit,
            ), Idempotency.newKey),
          );
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SheetBody(
      icon: AppIcons.shopping,
      title: l10n.shoppingAddItem,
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
                    controller: _name,
                    enabled: !_busy,
                    onChanged: (_) => setState(() {}),
                    autofocus: true,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText: l10n.shoppingItemName,
                      helperText: _name.text.trim().isEmpty
                          ? l10n.itemNameMissing
                          : null,
                    ),
                  ),
                  Gap.gapSm,
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _qty,
                          enabled: !_busy,
                          onChanged: (_) => setState(() {}),
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'[0-9.,]'),
                            ),
                          ],
                          decoration: InputDecoration(
                            labelText: l10n.pantryStatQuantity,
                            errorMaxLines: 2,
                            errorText: _validAmount
                                ? null
                                : l10n.itemAmountMissing,
                          ),
                        ),
                      ),
                      const SizedBox(width: Gap.sm),
                      Expanded(
                        child: AppPickerField(
                          labelText: l10n.reviewUnit,
                          valueText: _unit.label,
                          onTap: _busy
                              ? null
                              : () async {
                                  FocusManager.instance.primaryFocus?.unfocus();
                                  final picked = await showUnitPickerSheet(
                                    context,
                                    current: _unit,
                                    title: l10n.reviewUnit,
                                  );
                                  if (picked != null) {
                                    setState(() => _unit = picked);
                                  }
                                },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Gap.gapMd,
            if (_failed)
              Text(
                l10n.itemSaveFailed,
                style: TextStyle(color: context.colors.error),
              ),
            SheetWarmButton(
              label: l10n.shoppingAddToList,
              icon: AppIcons.add,
              loading: _busy,
              onPressed: _busy || !_valid ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }
}
