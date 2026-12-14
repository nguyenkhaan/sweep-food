import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/widgets/app_bottom_sheet.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';

const _unitGroups = <({String title, List<MeasurementUnit> units})>[
  (
    title: 'Khối lượng',
    units: [MeasurementUnit.gram, MeasurementUnit.kilogram],
  ),
  (
    title: 'Thể tích',
    units: [MeasurementUnit.milliliter, MeasurementUnit.liter],
  ),
  (
    title: 'Đếm & đóng gói',
    units: [
      MeasurementUnit.piece,
      MeasurementUnit.fruit,
      MeasurementUnit.root,
      MeasurementUnit.bunch,
      MeasurementUnit.box,
      MeasurementUnit.pack,
      MeasurementUnit.bottle,
      MeasurementUnit.can,
      MeasurementUnit.slice,
      MeasurementUnit.other,
    ],
  ),
  (
    title: 'Thìa / muỗng',
    units: [MeasurementUnit.tablespoon, MeasurementUnit.teaspoon],
  ),
];

/// Opens a compact Concept B bottom sheet to choose a [MeasurementUnit],
/// avoiding full-screen Material `DropdownButton` overlays.
Future<MeasurementUnit?> showUnitPickerSheet(
  BuildContext context, {
  required MeasurementUnit current,
  String? title,
}) {
  return showAppBottomSheet<MeasurementUnit>(
    context,
    builder: (sheetCtx) => ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.58,
      ),
      child: SheetBody(
        icon: AppIcons.ruler,
        title: title ?? 'Chọn đơn vị',
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < _unitGroups.length; i++) ...[
                if (i > 0) Gap.gapMd,
                Text(
                  _unitGroups[i].title.toUpperCase(),
                  style: sheetCtx.text.labelSmall?.copyWith(
                    letterSpacing: 0.7,
                    fontWeight: FontWeight.w800,
                    color: sheetCtx.sweep.textTertiary,
                  ),
                ),
                Gap.gapXs,
                Wrap(
                  spacing: Gap.xs,
                  runSpacing: Gap.xs,
                  children: [
                    for (final u in _unitGroups[i].units)
                      ChoiceChip(
                        label: Text(u.label),
                        selected: u == current,
                        onSelected: (_) {
                          AppHaptics.selection();
                          Navigator.of(sheetCtx).pop(u);
                        },
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

/// Opens a compact Concept B bottom sheet listing [options] (mirroring the
/// Settings `_OptionSheet` pattern) instead of a full-screen dropdown menu.
Future<T?> showOptionPickerSheet<T>(
  BuildContext context, {
  required String title,
  required List<({T value, String label, IconData? icon})> options,
  required T current,
  IconData? icon,
}) {
  return showAppBottomSheet<T>(
    context,
    builder: (sheetCtx) => ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.56,
      ),
      child: SheetBody(
        icon: icon,
        title: title,
        child: SingleChildScrollView(
          child: SheetGroupCard(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < options.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: sheetCtx.sweep.hairline),
                  ListTile(
                    leading: options[i].icon != null
                        ? Icon(
                            options[i].icon,
                            size: 18,
                            color: options[i].value == current
                                ? sheetCtx.colors.primary
                                : sheetCtx.sweep.textSecondary,
                          )
                        : null,
                    title: Text(options[i].label),
                    trailing: options[i].value == current
                        ? Icon(AppIcons.check, color: sheetCtx.colors.primary)
                        : null,
                    onTap: () {
                      AppHaptics.selection();
                      Navigator.of(sheetCtx).pop(options[i].value);
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Compact combobox trigger styled with `InputDecorator` so its width tracks its
/// layout constraints cleanly without stretching across neighboring fields.
class AppPickerField extends StatelessWidget {
  const AppPickerField({
    required this.valueText,
    this.labelText,
    this.onTap,
    this.compact = false,
    super.key,
  });

  final String valueText;
  final String? labelText;
  final VoidCallback? onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final sweep = context.sweep;

    return InkWell(
      onTap: onTap,
      borderRadius: Radii.brSm,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: labelText,
          enabled: enabled,
          isDense: compact,
          contentPadding: compact
              ? const EdgeInsets.symmetric(horizontal: Gap.sm, vertical: 12)
              : null,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                valueText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.text.bodyLarge?.copyWith(
                  color: enabled ? null : sweep.textSecondary,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              enabled ? AppIcons.chevronDown : AppIcons.lock,
              size: enabled ? 16 : 15,
              color: enabled ? sweep.textSecondary : sweep.textTertiary,
            ),
          ],
        ),
      ),
    );
  }
}

/// Subtle inline callout shown under quantity/unit inputs when a kitchen or
/// unmapped unit will be normalized by the backend on save.
class UnitConversionHint extends StatelessWidget {
  const UnitConversionHint({required this.text, super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: Gap.sm, vertical: Gap.xs),
      decoration: BoxDecoration(
        color: cs.primaryContainer.withValues(alpha: 0.35),
        borderRadius: Radii.brSm,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(AppIcons.info, size: 15, color: cs.primary),
          ),
          const SizedBox(width: Gap.xs),
          Expanded(
            child: Text(
              text,
              style: context.text.bodySmall?.copyWith(
                color: cs.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
