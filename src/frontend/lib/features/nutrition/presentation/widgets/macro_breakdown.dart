import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/widgets/macro_chips.dart';
import 'package:sweepfood/core/widgets/macro_ring.dart';
import 'package:sweepfood/shared/domain/nutrition_info.dart';

/// Reusable nutrition card: [MacroRing] + [MacroChips] + an estimate note.
/// Used by dish detail (D-01) and later nutrition-goal screens.
class MacroBreakdown extends StatelessWidget {
  const MacroBreakdown({required this.nutrition, this.note, super.key});

  final NutritionInfo nutrition;

  /// Footer note; defaults to the localized "estimated per serving" line.
  final String? note;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (!nutrition.isAvailable) {
      return Text(
        nutrition.hasEnergy ? l10n.macroMissingBreakdown : l10n.macroUnavailable,
        style: context.text.bodySmall?.copyWith(color: context.sweep.textSecondary),
      );
    }
    final note = (this.note ?? (nutrition.isCatalogEstimate
        ? l10n.macroCatalogEstimateNote : l10n.macroEstimateNote)).replaceAll('Quốc gia', 'Quốc\u00A0gia');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(Gap.md),
          decoration: BoxDecoration(
            color: context.colors.surfaceContainerLowest,
            borderRadius: Radii.brLg,
            border: Border.all(color: context.sweep.hairline),
          ),
          child: Row(
            children: [
              MacroRing(nutrition: nutrition, size: 64),
              const SizedBox(width: Gap.md),
              Expanded(child: MacroChips(nutrition: nutrition)),
            ],
          ),
        ),
        const SizedBox(height: Gap.xs),
        Text(
          note,
          style: context.text.labelSmall?.copyWith(
            letterSpacing: 0,
            color: context.sweep.textTertiary,
          ),
        ),
      ],
    );
  }
}
