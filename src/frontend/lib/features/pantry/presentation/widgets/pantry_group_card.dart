import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/app/theme/app_typography.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/utils/formatters/expiry_text.dart';
import 'package:sweepfood/core/widgets/ingredient_thumbnail.dart';
import 'package:sweepfood/core/widgets/kitchen_micro_interactions.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item.dart';

/// Unified flat Material 3 expandable card for multi-lot Pantry items (e.g.
/// `Cà chua · 6 lô`). Shares the exact 16dp hairline shell and urgency pill of
/// [PantryItemCard] and sorts expanded lots nearest-expiry first.
class PantryGroupCard extends StatefulWidget {
  const PantryGroupCard({
    required this.lots,
    required this.lotBuilder,
    this.initiallyExpanded = false,
    super.key,
  });

  final List<PantryItem> lots;
  final Widget Function(PantryItem lot) lotBuilder;
  final bool initiallyExpanded;

  @override
  State<PantryGroupCard> createState() => _PantryGroupCardState();
}

class _PantryGroupCardState extends State<PantryGroupCard> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  void didUpdateWidget(covariant PantryGroupCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initiallyExpanded && !_expanded) {
      _expanded = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cs = context.colors;
    final sweep = context.sweep;
    final sortedLots = [...widget.lots]
      ..sort((a, b) {
        final da = a.daysUntilExpiry;
        final db = b.daysUntilExpiry;
        if (da == null && db == null) return b.addedAt.compareTo(a.addedAt);
        if (da == null) return 1;
        if (db == null) return -1;
        return da.compareTo(db);
      });
    final first = sortedLots.first;
    final earliest = sortedLots
        .map((i) => i.daysUntilExpiry)
        .whereType<int>()
        .fold<int?>(
          null,
          (best, day) => best == null || day < best ? day : best,
        );
    final catColors = sweep.categoryForLabel(
      first.category,
      fallbackName: first.name,
    );
    final expColors = sweep.expiry(first.expiryLevel);

    final metaText = '${sortedLots.length} ${l10n.pantryLots}';

    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.xs),
      child: Material(
        color: cs.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: Radii.brLg,
          side: BorderSide(color: _expanded ? cs.primary.withValues(alpha: 0.4) : sweep.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              onTap: () {
                AppHaptics.selection();
                setState(() => _expanded = !_expanded);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: Gap.md - 2,
                  vertical: Gap.sm + 2,
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: kMinTapTarget,
                      height: kMinTapTarget,
                      child: Center(
                        child: ExcludeSemantics(
                          child: IngredientThumbnail(
                            mediaUrl: sortedLots
                                .map((lot) => lot.mediaUrl)
                                .nonNulls
                                .firstOrNull,
                            fallback: DuotoneCategoryBadge(
                              icon: AppIcons.forCategory(
                                first.category,
                                fallbackName: first.name,
                              ),
                              bg: catColors.bg,
                              fg: catColors.fg,
                            ),
                          ),
                        ),
                      ),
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
                                  first.name,
                                  maxLines: 2,
                                  style: context.text.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: cs.onSurface,
                                  ),
                                ),
                              ),
                              if (earliest != null) ...[
                                const SizedBox(width: Gap.xs),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: Gap.xs + 2,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: expColors.bg,
                                    borderRadius: BorderRadius.circular(
                                      Radii.pill,
                                    ),
                                  ),
                                  child: Text(
                                    first.pastDeadline && earliest == 0
                                        ? l10n.pastExpiry
                                        : expiryText(earliest, l10n),
                                    style: AppTypography.tabular(
                                      context.text.labelSmall?.copyWith(
                                        letterSpacing: 0,
                                        color: expColors.fg,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            metaText,
                            style: context.text.bodySmall?.copyWith(
                              color: sweep.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: Gap.xs),
                    AnimatedRotation(
                      turns: _expanded ? 0.5 : 0,
                      duration: AppMotion.resolve(context, context.motion.fast),
                      child: Icon(
                        AppIcons.chevronDown,
                        size: 20,
                        color: sweep.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            AnimatedSize(
              duration: AppMotion.resolve(context, context.motion.fast),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: _expanded
                  ? Ink(
                      color: cs.surface,
                      padding: const EdgeInsets.fromLTRB(
                        Gap.sm,
                        Gap.xs + 2,
                        Gap.sm,
                        Gap.xs,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (var i = 0; i < sortedLots.length; i++) ...[
                            if (i == 0 &&
                                sortedLots.length > 1 &&
                                first.usable)
                              Padding(
                                padding: const EdgeInsets.only(
                                  left: 4,
                                  bottom: 4,
                                ),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: cs.primaryContainer,
                                    borderRadius: BorderRadius.circular(
                                      Radii.pill,
                                    ),
                                  ),
                                  child: Text(
                                    Localizations.localeOf(
                                              context,
                                            ).languageCode ==
                                            'vi'
                                        ? 'Dùng trước'
                                        : 'Use first',
                                    style: context.text.labelSmall?.copyWith(
                                      letterSpacing: 0,
                                      color: cs.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            widget.lotBuilder(sortedLots[i]),
                          ],
                        ],
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}
