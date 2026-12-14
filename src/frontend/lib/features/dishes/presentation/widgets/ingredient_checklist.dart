import 'package:sweepfood/core/utils/formatters/ingredient_name.dart';
import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_typography.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/formatters/quantity_format.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/features/dishes/domain/entities/dish_ingredient.dart';
import 'package:sweepfood/features/dishes/domain/entities/recipe_availability.dart';
import 'package:sweepfood/features/suggestions/domain/entities/dish_suggestion.dart';
import 'package:sweepfood/l10n/app_localizations.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';
import 'package:sweepfood/shared/presentation/allergy_warning_banner.dart';

class IngredientChecklist extends StatefulWidget {
  const IngredientChecklist({
    required this.ingredients,
    this.seasonings = const [],
    this.availability,
    this.vegetarianConflict = false,
    this.adaptations = const [],
    super.key,
  });

  final List<DishIngredient> ingredients;
  final List<DishIngredient> seasonings;
  final RecipeAvailability? availability;
  final bool vegetarianConflict;
  final List<CulinaryAdaptation> adaptations;

  @override
  State<IngredientChecklist> createState() => _IngredientChecklistState();
}

class _IngredientChecklistState extends State<IngredientChecklist> {
  final Set<String> _prepped = {};

  void _togglePrep(String key) {
    AppHaptics.selection();
    setState(() {
      if (!_prepped.remove(key)) {
        _prepped.add(key);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final ingredients = widget.ingredients;
    final seasonings = widget.seasonings;
    final availability = widget.availability;
    final vegetarianConflict = widget.vegetarianConflict;
    final adaptations = widget.adaptations;
    final items = availability?.items;
    final groups = [for (final _ in _Stock.values) <RecipeAvailabilityItem>[]];
    final herbs = <(String, String?, String?, _Stock?)>[];
    final spices = <(String, String?, String?, _Stock?)>[];
    final mainRows = <Widget>[];
    final l10n = context.l10n;
    var total = 0;
    if (items != null) {
      final counts = {
        for (final row in ingredients.followedBy(seasonings))
          if (row.recipeIngredientId != null && row.displayUnit == 'quả' &&
              row.displayQuantity != null && row.displayQuantity! > 0 &&
              row.displayQuantity!.isFinite)
            row.recipeIngredientId!: row.quantityLabel,
      };
      String? cookingAmount(RecipeAvailabilityItem item) =>
          counts[item.id] ?? _amount(item.requiredQuantity, item.unit);
      for (final item in items) {
        if (!item.isChecklistMain) {
          final stock = item.isOptional ? null : _stock(item);
          (item.isOptional ? spices : herbs).add((
            item.name,
            cookingAmount(item),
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
          final prepKey = item.id.isNotEmpty ? item.id : item.name;
          mainRows.add(
            _IngredientRow(
              name: item.name,
              amount: cookingAmount(item),
              stock: stock,
              detail: _stockDetail(context, item, stock),
              adaptationBadge: _adaptationBadgeFor(item.name, adaptations, l10n),
              prepped: _prepped.contains(prepKey),
              onTogglePrep: () => _togglePrep(prepKey),
            ),
          );
        }
      }
    } else {
      for (final item in ingredients) {
        final amount = item.quantityKnown ? item.quantityLabel : null;
        if (isAromaticHerb(item.name)) {
          herbs.add((item.name, amount, null, _Stock.unloaded));
        } else {
          final prepKey = item.recipeIngredientId ?? item.name;
          mainRows.add(
            _IngredientRow(
              name: item.name,
              amount: amount,
              stock: _Stock.unloaded,
              adaptationBadge: _adaptationBadgeFor(item.name, adaptations, l10n),
              prepped: _prepped.contains(prepKey),
              onTogglePrep: () => _togglePrep(prepKey),
            ),
          );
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
        if (vegetarianConflict) ...[
          Text(l10n.dishVegetarianConflict, style: context.text.titleSmall),
          Gap.gapSm,
        ],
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
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _IngredientName(name, secondary: true),
                            if (_adaptationBadgeFor(name, adaptations, l10n)
                                case final badge?) ...[
                              const SizedBox(height: 3),
                              _AdaptationMicroBadge(label: badge),
                            ],
                          ],
                        ),
                      ),
                      Gap.gapXs,
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            if (amount != null || (detail == null && !vegetarianConflict))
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

enum _Stock { ready, partial, absent, unknown, unloaded }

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
    _Stock.unloaded => '',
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
    final label = short == name
        ? text
        : Tooltip(
            message: name,
            triggerMode: TooltipTriggerMode.tap,
            child: text,
          );
    return Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[label,IngredientCues.forName(context,name)]);
  }
}

class _IngredientRow extends StatelessWidget {
  const _IngredientRow({
    required this.name,
    this.amount,
    this.detail,
    this.stock = _Stock.unknown,
    this.adaptationBadge,
    this.prepped = false,
    this.onTogglePrep,
  });

  final String name;
  final String? amount;
  final String? detail;
  final _Stock stock;
  final String? adaptationBadge;
  final bool prepped;
  final VoidCallback? onTogglePrep;

  @override
  Widget build(BuildContext context) {
    final sweep = context.sweep;
    final (icon, color) = switch (stock) {
      _Stock.ready => (AppIcons.checkCircle, sweep.successFg),
      _Stock.partial => (AppIcons.warning, sweep.soon.fg),
      _Stock.absent => (AppIcons.circle, context.colors.error),
      _Stock.unknown => (AppIcons.info, sweep.textSecondary),
      _Stock.unloaded => (AppIcons.circle, sweep.textTertiary),
    };
    return InkWell(
      borderRadius: Radii.brSm,
      onTap: onTogglePrep,
      child: AnimatedOpacity(
        duration: AppMotion.resolve(context, context.motion.fast),
        opacity: prepped ? 0.52 : 1.0,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Gap.xs),
          child: Row(
            children: [
              Icon(
                prepped ? AppIcons.checkCircle : icon,
                size: Gap.lg,
                color: prepped ? context.colors.primary : color,
              ),
              Gap.gapSm,
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _IngredientName(name, secondary: prepped),
                    if (adaptationBadge != null) ...[
                      const SizedBox(height: 3),
                      _AdaptationMicroBadge(label: adaptationBadge!),
                    ],
                  ],
                ),
              ),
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
                            decoration:
                                prepped ? TextDecoration.lineThrough : null,
                          ),
                        ),
                      ),
                    if (detail != null)
                      Text(
                        detail!,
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
        ),
      ),
    );
  }
}

String? _adaptationBadgeFor(
  String ingredientName,
  List<CulinaryAdaptation> adaptations,
  AppL10n l10n,
) {
  if (adaptations.isEmpty) return null;
  final normRow = ingredientName.trim().toLowerCase();
  if (normRow.isEmpty) return null;
  for (final item in adaptations) {
    final normTarget = item.ingredientName.trim().toLowerCase();
    if (normTarget.isEmpty) continue;
    if (normRow == normTarget ||
        normRow.contains(normTarget) ||
        normTarget.contains(normRow)) {
      final action = item.action.trim().toLowerCase();
      if (action == 'omit') return l10n.adaptationBadgeOmit;
      if (action == 'substitute') return l10n.adaptationBadgeSubstitute;
      if (action == 'reduce') {
        final guidance = item.guidanceVi.toLowerCase();
        if (guidance.contains('50–70%') || guidance.contains('50-70%')) {
          return l10n.adaptationBadgeReduceStrong;
        }
        return l10n.adaptationBadgeReduceLight;
      }
      return l10n.adaptationBadgeReduceLight;
    }
  }
  return null;
}

class _AdaptationMicroBadge extends StatelessWidget {
  const _AdaptationMicroBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: cs.primaryContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(Radii.pill),
      ),
      child: Text(
        label,
        style: context.text.labelSmall?.copyWith(
          fontSize: 10.5,
          color: cs.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
