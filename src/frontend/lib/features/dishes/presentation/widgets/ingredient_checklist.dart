import 'package:sweepfood/core/utils/formatters/ingredient_name.dart';
import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_typography.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/formatters/quantity_format.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/features/dishes/domain/entities/dish_ingredient.dart';
import 'package:sweepfood/features/dishes/domain/entities/recipe_availability.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';


class IngredientChecklist extends StatelessWidget {
  const IngredientChecklist({
    required this.ingredients,
    this.seasonings = const [],
    this.availability,
    super.key,
  });

  final List<DishIngredient> ingredients;
  final List<DishIngredient> seasonings;
  final RecipeAvailability? availability;

  @override
  Widget build(BuildContext context) {
    final items = availability?.items;
    final groups = [for (final _ in _Stock.values) <RecipeAvailabilityItem>[]];
    final herbs = <(String, String?, String?, _Stock?)>[];
    final spices = <(String, String?, String?, _Stock?)>[];
    final mainRows = <Widget>[];
    final l10n = context.l10n;
    var total = 0;
    if (items != null) {
      for (final item in items) {
        if (item.isOptional || _isAromaticHerb(item.name)) {
          final stock = item.isOptional ? null : _stock(item);
          (item.isOptional ? spices : herbs).add((
            item.name,
            _amount(item.requiredQuantity, item.unit),
            stock == null ? null : _stockDetail(context, item, stock),
            stock,
          ));
        } else {
          groups[_stock(item).index].add(item);
          total++;
        }
      }
      for (final stock in _Stock.values) {
        for (final item in groups[stock.index]) {
          mainRows.add(
            _IngredientRow(
              name: item.name,
              amount: _amount(item.requiredQuantity, item.unit),
              stock: stock,
              detail: _stockDetail(context, item, stock),
            ),
          );
        }
      }
    } else {
      for (final item in ingredients) {
        final amount = item.quantityKnown ? item.quantityLabel : null;
        if (_isAromaticHerb(item.name)) {
          herbs.add((item.name, amount, l10n.availabilityUnknown, _Stock.unknown));
        } else {
          mainRows.add(_IngredientRow(name: item.name, amount: amount));
        }
      }
      for (final item in seasonings) {
        spices.add((
          item.name,
          item.quantityKnown ? item.quantityLabel : null,
          null,
          null,
        ));
      }
    }
    final ready = groups[_Stock.ready.index].length;
    final secondaryStyle = context.text.labelLarge?.copyWith(
      color: context.sweep.textSecondary,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (total > 0) ...[
          Text(l10n.dishReadyCount(ready, total), style: secondaryStyle),
          Gap.gapXs,
          ExcludeSemantics(
            child: LinearProgressIndicator(
              value: ready / total,
              color: context.sweep.successFg,
              backgroundColor: context.sweep.subtleFill,
              borderRadius: Radii.brSm,
            ),
          ),
          Gap.gapMd,
        ],
        for (final (index, row) in mainRows.indexed) ...[
          if (index > 0)
            Divider(
              height: 1,
              thickness: 1,
              indent: Gap.lg + Gap.sm,
              color: context.sweep.hairline.withValues(alpha: 0.45),
            ),
          row,
        ],
        if (herbs.isNotEmpty || spices.isNotEmpty) ...[
          Gap.gapXs,
          ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(horizontal: Gap.md),
            childrenPadding: const EdgeInsets.fromLTRB(
              Gap.md,
              0,
              Gap.md,
              Gap.sm,
            ),
            backgroundColor: context.colors.surfaceContainerLow,
            collapsedBackgroundColor: context.colors.surfaceContainerLow,
            shape: const RoundedRectangleBorder(borderRadius: Radii.brMd),
            collapsedShape: const RoundedRectangleBorder(
              borderRadius: Radii.brMd,
            ),
            title: Text(
              l10n.dishSeasoningCount(herbs.length + spices.length),
              style: secondaryStyle,
            ),
            children: [
              for (final (name, amount, detail, stock) in herbs.followedBy(spices))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: Gap.xxs),
                  child: Row(
                    children: [
                      Expanded(child: _IngredientName(name, secondary: true)),
                      Gap.gapXs,
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            if (amount != null || detail == null)
                              Text(
                                amount ?? l10n.availabilityUnknown,
                                textAlign: TextAlign.end,
                                style: AppTypography.tabular(
                                  context.text.bodyMedium,
                                ),
                              ),
                            if (detail != null)
                              Text(
                                detail,
                                textAlign: TextAlign.end,
                                style: AppTypography.tabular(
                                  context.text.bodySmall?.copyWith(
                                    color: stock == _Stock.absent ? context.colors.error : null,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

enum _Stock { ready, partial, absent, unknown }


// Display group only: never changes pantry requirements or shopping quantities.
bool _isAromaticHerb(String name) => const {
  'rau ngổ',
  'ngò om',
  'rau mùi tàu',
  'mùi tàu',
  'ngò gai',
}.contains(formatIngredientName(name).toLowerCase());

String _stockDetail(
  BuildContext context,
  RecipeAvailabilityItem item,
  _Stock stock,
) {
  final l10n = context.l10n;
  return switch (stock) {
    _Stock.ready => l10n.dishStockOnHand(
      _amount(item.availableQuantity, item.unit)!,
    ),
    _Stock.partial =>
      '${l10n.availabilityMissing} ${_amount(item.missingQuantity, item.unit)!}',
    _Stock.absent => l10n.dishStockAbsent,
    _Stock.unknown => l10n.availabilityUnknown,
  };
}

_Stock _stock(RecipeAvailabilityItem item) {
  if (item.state == AvailabilityState.unknown ||
      item.requiredQuantity?.isFinite != true ||
      item.availableQuantity?.isFinite != true ||
      item.missingQuantity?.isFinite != true) {
    return _Stock.unknown;
  }
  if (item.state == AvailabilityState.sufficient) return _Stock.ready;
  return item.availableQuantity! > 0 ? _Stock.partial : _Stock.absent;
}

String? _amount(double? value, String unit) {
  if (value == null || !value.isFinite) return null;
  if (!const {'GRAM', 'KG', 'ML', 'LITER', 'PIECE', 'PACK'}.contains(unit) &&
      !MeasurementUnit.values.any((u) => u.wire == unit))
    return '$value $unit';
  return formatQuantity(value, MeasurementUnit.fromWire(unit));
}

class _IngredientName extends StatelessWidget {
  const _IngredientName(this.name, {this.secondary = false});
  final String name;
  final bool secondary;

  @override
  Widget build(BuildContext context) {
    final short = formatIngredientName(name);
    final text = Text(
      short,
      style: context.text.bodyMedium?.copyWith(
        color: secondary ? context.sweep.textSecondary : context.colors.onSurface,
        fontWeight: secondary ? FontWeight.w400 : FontWeight.w500,
      ),
    );
    return short == name
        ? text
        : Tooltip(
            message: name,
            triggerMode: TooltipTriggerMode.tap,
            child: text,
          );
  }
}

class _IngredientRow extends StatelessWidget {
  const _IngredientRow({
    required this.name,
    this.amount,
    this.detail,
    this.stock = _Stock.unknown,
  });

  final String name;
  final String? amount;
  final String? detail;
  final _Stock stock;

  @override
  Widget build(BuildContext context) {
    final sweep = context.sweep;
    final (icon, color) = switch (stock) {
      _Stock.ready => (AppIcons.checkCircle, sweep.successFg),
      _Stock.partial => (AppIcons.warning, sweep.soon.fg),
      _Stock.absent => (AppIcons.circle, context.colors.error),
      _Stock.unknown => (AppIcons.info, sweep.textSecondary),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Gap.xs),
      child: Row(
        children: [
          Icon(icon, size: Gap.lg, color: color),
          Gap.gapSm,
          Expanded(flex: 3, child: _IngredientName(name)),
          Gap.gapXs,
          Flexible(
            flex: 2,
            fit: FlexFit.tight,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (amount != null)
                  Text(
                    amount!,
                    textAlign: TextAlign.end,
                    style: AppTypography.tabular(
                      context.text.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                Text(
                  detail ?? context.l10n.availabilityUnknown,
                  textAlign: TextAlign.end,
                  style: AppTypography.tabular(
                    context.text.bodySmall?.copyWith(color: color),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
