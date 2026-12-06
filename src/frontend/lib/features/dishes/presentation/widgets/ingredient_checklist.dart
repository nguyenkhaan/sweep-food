import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/formatters/quantity_format.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/features/dishes/domain/entities/dish_ingredient.dart';
import 'package:sweepfood/features/dishes/domain/entities/recipe_availability.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';

class IngredientChecklist extends StatelessWidget {
  const IngredientChecklist({required this.ingredients, this.availability, super.key});

  final List<DishIngredient> ingredients;
  final RecipeAvailability? availability;

  @override
  Widget build(BuildContext context) {
    final items = availability?.items;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (items == null)
          for (final ingredient in ingredients)
            _IngredientRow(
              name: ingredient.name,
              requiredValue: ingredient.quantityKnown ? ingredient.quantityLabel : null,
            )
        else
          for (final item in items)
            _IngredientRow(
              name: item.name,
              requiredValue: _formatAmount(item.requiredQuantity, item.unit),
              availableValue: _formatAmount(item.availableQuantity, item.unit),
              missingValue: _formatAmount(item.missingQuantity, item.unit),
              state: item.state,
            ),
      ],
    );
  }
}

String? _formatAmount(double? value, String unit) {
  if (value == null || !value.isFinite) return null;
  const backendUnits = {'GRAM', 'KG', 'ML', 'LITER', 'PIECE', 'PACK'};
  if (backendUnits.contains(unit) || MeasurementUnit.values.any((u) => u.wire == unit)) {
    return formatQuantity(value, MeasurementUnit.fromWire(unit));
  }
  return '${value.toStringAsFixed(1).replaceAll('.', ',')} $unit';
}

class _IngredientRow extends StatelessWidget {
  const _IngredientRow({
    required this.name,
    this.requiredValue,
    this.availableValue,
    this.missingValue,
    this.state = AvailabilityState.unknown,
  });

  final String name;
  final String? requiredValue;
  final String? availableValue;
  final String? missingValue;
  final AvailabilityState state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final status = switch (state) {
      AvailabilityState.sufficient => l10n.availabilitySufficient,
      AvailabilityState.shortage => l10n.availabilityShortage,
      AvailabilityState.unknown => l10n.availabilityUnknown,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$name — $status', style: context.text.bodyMedium),
          Text(
            '${l10n.availabilityRequired}: ${requiredValue ?? l10n.availabilityUnknown} · '
            '${l10n.availabilityPantry}: ${availableValue ?? l10n.availabilityUnknown} · '
            '${l10n.availabilityMissing}: ${missingValue ?? l10n.availabilityUnknown}',
            style: context.text.bodySmall,
          ),
        ],
      ),
    );
  }
}
