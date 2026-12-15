import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/app/theme/app_typography.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/utils/formatters/expiry_text.dart';
import 'package:sweepfood/core/widgets/freshness_bar.dart';
import 'package:sweepfood/core/widgets/ingredient_thumbnail.dart';
import 'package:sweepfood/core/widgets/kitchen_micro_interactions.dart';
import 'package:sweepfood/core/widgets/tactile_card.dart';
import 'package:sweepfood/shared/domain/expiry_status.dart';
import 'package:sweepfood/shared/domain/storage_tier.dart';

/// Unified flat Material 3 Pantry item card (used across Home & Pantry).
///
/// Flat 1px hairline surface (`Radii.brLg` 16dp) with zero side-stripe borders,
/// zero dashed ticket stubs, zero drop shadows, and zero `IntrinsicHeight`.
/// Only renders an expiry badge when an expiry date is present so shelf-stable
/// items stay calm and scannable.
class PantryItemCard extends StatelessWidget {
  const PantryItemCard({
    required this.name,
    required this.subtitle,
    required this.daysUntilExpiry,
    this.tier,
    this.category,
    this.referenceShelfLifeDays,
    this.mediaUrl,
    this.leadingIcon = AppIcons.leaf,
    this.selected,
    this.selectionMode = false,
    this.onSelectedChanged,
    this.onTap,
    this.onMore,
    this.compact = false,
    super.key,
  });

  final String name;
  final String subtitle;
  final int? daysUntilExpiry;
  final StorageTier? tier;
  final String? category;
  final int? referenceShelfLifeDays;
  final String? mediaUrl;
  final IconData leadingIcon;

  /// When non-null, tapping the leading icon toggles multi-select state.
  final bool? selected;

  /// When true, renders a clear checkbox indicator so selection is discoverable.
  final bool selectionMode;
  final ValueChanged<bool?>? onSelectedChanged;

  final VoidCallback? onTap;
  final VoidCallback? onMore;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final sweep = context.sweep;
    final cs = context.colors;
    final l10n = context.l10n;
    final level = Expiry.levelFromDays(daysUntilExpiry);
    final expColors = sweep.expiry(level);
    final isSelected = selected ?? false;
    final selectable = selected != null && onSelectedChanged != null;
    final catColors = sweep.categoryForLabel(
      category ?? '',
      fallbackName: name,
    );
    final stackExpiryBelow =
        MediaQuery.textScalerOf(context).scale(14) > 18 ||
        MediaQuery.sizeOf(context).width < 340;

    final bgColor = isSelected
        ? Color.alphaBlend(
            cs.primaryContainer.withValues(alpha: 0.45),
            cs.surfaceContainerLowest,
          )
        : cs.surfaceContainerLowest;
    final borderColor = isSelected ? cs.primary : sweep.hairline;

    return TactileCard(
      color: bgColor,
      borderColor: borderColor,
      borderWidth: isSelected ? 1.5 : 1,
      borderRadius: Radii.brLg,
      padding: EdgeInsets.symmetric(
        horizontal: Gap.md - 2,
        vertical: compact ? Gap.sm : Gap.sm + 2,
      ),
      onTap: onTap,
      onLongPress: !selectable
          ? null
          : () {
              AppHaptics.medium();
              onSelectedChanged!(!isSelected);
            },
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _CategorySelectTile(
            name: name,
            icon: leadingIcon,
            mediaUrl: mediaUrl,
            bg: catColors.bg,
            fg: catColors.fg,
            selected: isSelected,
            selectable: selectable,
            selectionMode: selectionMode,
            onToggle: selectable
                ? () {
                    AppHaptics.selection();
                    onSelectedChanged!(!isSelected);
                  }
                : null,
          ),
          const SizedBox(width: Gap.sm + 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        maxLines: 2,
                        style: context.text.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: cs.onSurface,
                        ),
                      ),
                    ),
                    if (!compact && !stackExpiryBelow && daysUntilExpiry != null) ...[
                      const SizedBox(width: Gap.xs),
                      _ExpiryPill(
                        daysUntilExpiry: daysUntilExpiry!,
                        level: level,
                        fg: expColors.fg,
                        bg: expColors.bg,
                      ),
                    ],
                    if (onMore != null)
                      IconButton(
                        tooltip: MaterialLocalizations.of(
                          context,
                        ).showMenuTooltip,
                        constraints: const BoxConstraints(
                          minWidth: kMinTapTarget,
                          minHeight: kMinTapTarget,
                        ),
                        padding: EdgeInsets.zero,
                        icon: const Icon(AppIcons.moreVertical, size: 18),
                        onPressed: onMore,
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                _InlineMetaRow(
                  subtitle: subtitle,
                  tier: compact ? null : tier,
                  tierLabel: tier?.shortLabel(l10n),
                ),
                if (!compact && stackExpiryBelow && daysUntilExpiry != null) ...[
                  const SizedBox(height: Gap.xs),
                  _ExpiryPill(
                    daysUntilExpiry: daysUntilExpiry!,
                    level: level,
                    fg: expColors.fg,
                    bg: expColors.bg,
                  ),
                ],
                if (!compact && daysUntilExpiry != null) ...[
                  const SizedBox(height: 7),
                  FreshnessBar(
                    daysUntilExpiry: daysUntilExpiry,
                    referenceDays: referenceShelfLifeDays,
                    height: 3,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ExpiryPill extends StatelessWidget {
  const _ExpiryPill({
    required this.daysUntilExpiry,
    required this.level,
    required this.fg,
    required this.bg,
  });

  final int daysUntilExpiry;
  final ExpiryLevel level;
  final Color fg;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    final icon = switch (level) {
      ExpiryLevel.expired => AppIcons.warning,
      ExpiryLevel.critical => AppIcons.clock,
      ExpiryLevel.soon => AppIcons.clock,
      ExpiryLevel.ok => null,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Gap.xs + 2, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(Radii.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            ExcludeSemantics(child: Icon(icon, size: 13, color: fg)),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              expiryText(daysUntilExpiry, context.l10n),
              style: AppTypography.tabular(
                context.text.labelSmall?.copyWith(
                  letterSpacing: 0,
                  color: fg,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategorySelectTile extends StatelessWidget {
  const _CategorySelectTile({
    required this.name,
    required this.icon,
    required this.mediaUrl,
    required this.bg,
    required this.fg,
    required this.selected,
    required this.selectable,
    required this.selectionMode,
    this.onToggle,
  });

  final String name;
  final IconData icon;
  final String? mediaUrl;
  final Color bg;
  final Color fg;
  final bool selected;
  final bool selectable;
  final bool selectionMode;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final sweep = context.sweep;
    final duration = AppMotion.resolve(context, context.motion.fast);

    final tile = AnimatedContainer(
      duration: duration,
      curve: AppMotion.resolveCurve(context, context.motion.enterCurve),
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: selected
            ? cs.primary
            : selectionMode
            ? cs.surfaceContainerLowest
            : bg,
        borderRadius: Radii.brMd,
        border: selectionMode && !selected
            ? Border.all(color: cs.outline, width: 1.5)
            : null,
      ),
      child: AnimatedSwitcher(
        duration: duration,
        child: selected
            ? Icon(
                AppIcons.check,
                key: const ValueKey('checked'),
                size: 20,
                color: cs.onPrimary,
              )
            : selectionMode
            ? Icon(
                icon,
                key: const ValueKey('mode-icon'),
                size: 19,
                color: sweep.textSecondary,
              )
            : IngredientThumbnail(
                mediaUrl: mediaUrl,
                fallback: DuotoneCategoryBadge(
                  key: const ValueKey('cat-icon'),
                  icon: icon,
                  bg: bg,
                  fg: fg,
                ),
              ),
      ),
    );

    if (!selectable) return ExcludeSemantics(child: tile);

    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label:
          '${selected ? context.l10n.pantryDeselectItem : context.l10n.pantrySelectItem} $name',
      child: GestureDetector(
        key: const ValueKey('pantry-select-toggle'),
        behavior: HitTestBehavior.opaque,
        onTap: onToggle,
        child: SizedBox(
          width: kMinTapTarget,
          height: kMinTapTarget,
          child: Center(child: ExcludeSemantics(child: tile)),
        ),
      ),
    );
  }
}

class _InlineMetaRow extends StatelessWidget {
  const _InlineMetaRow({required this.subtitle, this.tier, this.tierLabel});

  final String subtitle;
  final StorageTier? tier;
  final String? tierLabel;

  @override
  Widget build(BuildContext context) {
    final color = context.sweep.textSecondary;
    final style = context.text.bodySmall?.copyWith(color: color);

    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: Gap.xs,
      runSpacing: 2,
      children: [
        Text(
          subtitle,
          style: style,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        if (tier != null && tierLabel != null)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeSemantics(
                child: Icon(AppIcons.forTier(tier!), size: 13, color: color),
              ),
              const SizedBox(width: Gap.xxs),
              Flexible(
                child: Text(
                  tierLabel!,
                  style: style,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
      ],
    );
  }
}
