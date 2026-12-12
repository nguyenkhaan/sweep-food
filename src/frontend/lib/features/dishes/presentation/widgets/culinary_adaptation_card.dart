import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/features/suggestions/domain/entities/dish_suggestion.dart';
import 'package:sweepfood/l10n/app_localizations.dart';

/// Compact-by-default, expandable read-only card showing culinary adjustments
/// without mutating pantry deduction or shopping quantities.
class CulinaryAdaptationCard extends StatefulWidget {
  const CulinaryAdaptationCard({
    required this.adaptations,
    super.key,
  });

  final List<CulinaryAdaptation> adaptations;

  @override
  State<CulinaryAdaptationCard> createState() => _CulinaryAdaptationCardState();
}

class _CulinaryAdaptationCardState extends State<CulinaryAdaptationCard> {
  late bool _expanded;

  @override
  void initState() {
    super.initState();
    _expanded = _dedupe(widget.adaptations).length <= 2;
  }

  @override
  void didUpdateWidget(covariant CulinaryAdaptationCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.adaptations.length != widget.adaptations.length) {
      _expanded = _dedupe(widget.adaptations).length <= 2;
    }
  }

  static List<CulinaryAdaptation> _dedupe(List<CulinaryAdaptation> source) {
    final seen = <String>{};
    final out = <CulinaryAdaptation>[];
    for (final item in source) {
      final key =
          '${item.action.trim().toLowerCase()}|${item.ingredientName.trim().toLowerCase()}';
      if (seen.add(key)) out.add(item);
    }
    return out;
  }

  static String _capitalize(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return trimmed;
    return trimmed[0].toUpperCase() + trimmed.substring(1);
  }

  static String _actionSymbol(String action) => switch (action.toLowerCase()) {
    'reduce' => '↓',
    'omit' => '✕',
    'substitute' => '⇄',
    _ => '•',
  };

  static String _actionLabel(String action, AppL10n l10n) =>
      switch (action.toLowerCase()) {
        'reduce' => l10n.adaptationActionReduce,
        'substitute' => l10n.adaptationActionSubstitute,
        'omit' => l10n.adaptationActionOmit,
        _ => l10n.adaptationActionNote,
      };

  static List<_AdaptationGroup> _groupItems(
    List<CulinaryAdaptation> items,
    String lang,
  ) {
    final map = <String, _AdaptationGroup>{};
    for (final item in items) {
      final action = item.action.trim().toLowerCase();
      final guidance = item.localizedGuidance(lang).trim();
      final key = '$action|$guidance';
      final existing = map[key];
      if (existing != null) {
        existing.ingredients.add(_capitalize(item.ingredientName));
      } else {
        map[key] = _AdaptationGroup(
          action: action,
          guidance: guidance,
          ingredients: [_capitalize(item.ingredientName)],
        );
      }
    }
    return map.values.toList();
  }

  @override
  Widget build(BuildContext context) {
    final unique = _dedupe(widget.adaptations);
    if (unique.isEmpty) return const SizedBox.shrink();

    final l10n = context.l10n;
    final lang = Localizations.localeOf(context).languageCode;
    final cs = context.colors;
    final sweep = context.sweep;
    final text = context.text;
    final groups = _groupItems(unique, lang);
    final animDuration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 220);

    final accentFg = cs.primary;
    final accentTint = cs.primaryContainer.withValues(alpha: 0.45);
    final pillBg = cs.surfaceContainerLowest;
    final pillBorder = sweep.hairline;

    return Semantics(
      container: true,
      label: l10n.adaptationCardTitle,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: cs.surfaceContainerLow,
          borderRadius: Radii.brXl,
          border: Border.all(color: sweep.hairline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Compact tappable header (44px+ touch target)
            Semantics(
              button: true,
              expanded: _expanded,
              label:
                  '${l10n.adaptationCardTitle}, ${l10n.adaptationCardCount(unique.length)}',
              child: InkWell(
                borderRadius: Radii.brXl,
                onTap: () => setState(() => _expanded = !_expanded),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Gap.md,
                    Gap.sm + 2,
                    Gap.sm + 4,
                    Gap.sm + 2,
                  ),
                  child: Row(
                    children: [
                      ExcludeSemantics(
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: accentTint,
                            borderRadius: Radii.brSm,
                          ),
                          child: Icon(
                            Icons.tune_rounded,
                            size: 16,
                            color: accentFg,
                          ),
                        ),
                      ),
                      Gap.gapSm,
                      Expanded(
                        child: Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: Gap.xs,
                          runSpacing: 4,
                          children: [
                            Text(
                              l10n.adaptationCardTitle,
                              style: text.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: cs.onSurface,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: accentTint,
                                borderRadius: BorderRadius.circular(Radii.pill),
                              ),
                              child: Text(
                                l10n.adaptationCardCount(unique.length),
                                style: text.labelSmall?.copyWith(
                                  color: accentFg,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Gap.gapXs,
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _expanded
                                ? l10n.adaptationCardCollapse
                                : l10n.adaptationCardExpand,
                            style: text.labelSmall?.copyWith(
                              color: sweep.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 2),
                          ExcludeSemantics(
                            child: AnimatedRotation(
                              turns: _expanded ? 0.5 : 0.0,
                              duration: animDuration,
                              child: Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 18,
                                color: sweep.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Animated compact pills <-> expanded smart-grouped details
            AnimatedSize(
              duration: animDuration,
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(Gap.md, 0, Gap.md, Gap.sm),
                child: _expanded
                    ? _ExpandedAdaptationList(
                        groups: groups,
                        l10n: l10n,
                        accentFg: accentFg,
                        pillBg: pillBg,
                        pillBorder: pillBorder,
                        dividerColor: sweep.hairline,
                        secondaryColor: sweep.textSecondary,
                      )
                    : Wrap(
                        spacing: Gap.xs,
                        runSpacing: Gap.xs,
                        children: [
                          for (final item in unique)
                            _CompactSummaryPill(
                              symbol: _actionSymbol(item.action),
                              label: _capitalize(item.ingredientName),
                              accentFg: accentFg,
                              backgroundColor: pillBg,
                              borderColor: pillBorder,
                            ),
                        ],
                      ),
              ),
            ),

            // Footer disclaimer (secondary visual weight)
            Divider(
              height: 1,
              thickness: 1,
              color: sweep.hairline.withValues(alpha: 0.6),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Gap.md,
                Gap.xs + 2,
                Gap.md,
                Gap.sm,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: ExcludeSemantics(
                      child: Icon(
                        Icons.info_outline_rounded,
                        size: 13,
                        color: sweep.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      l10n.adaptationCardReadOnlyHint,
                      style: text.labelSmall?.copyWith(
                        fontSize: 11.5,
                        height: 1.35,
                        color: sweep.textSecondary,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AdaptationGroup {
  _AdaptationGroup({
    required this.action,
    required this.guidance,
    required this.ingredients,
  });

  final String action;
  final String guidance;
  final List<String> ingredients;
}

class _CompactSummaryPill extends StatelessWidget {
  const _CompactSummaryPill({
    required this.symbol,
    required this.label,
    required this.accentFg,
    required this.backgroundColor,
    required this.borderColor,
  });

  final String symbol;
  final String label;
  final Color accentFg;
  final Color backgroundColor;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(Radii.pill),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            symbol,
            style: context.text.labelMedium?.copyWith(
              color: accentFg,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              style: context.text.labelMedium?.copyWith(
                color: context.colors.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExpandedAdaptationList extends StatelessWidget {
  const _ExpandedAdaptationList({
    required this.groups,
    required this.l10n,
    required this.accentFg,
    required this.pillBg,
    required this.pillBorder,
    required this.dividerColor,
    required this.secondaryColor,
  });

  final List<_AdaptationGroup> groups;
  final AppL10n l10n;
  final Color accentFg;
  final Color pillBg;
  final Color pillBorder;
  final Color dividerColor;
  final Color secondaryColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (idx, group) in groups.indexed) ...[
          if (idx > 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Gap.xs + 2),
              child: Divider(
                height: 1,
                thickness: 1,
                color: dividerColor.withValues(alpha: 0.45),
              ),
            ),
          Wrap(
            spacing: Gap.xs,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: accentFg.withValues(alpha: 0.12),
                  borderRadius: Radii.brSm,
                ),
                child: Text(
                  '${_CulinaryAdaptationCardState._actionSymbol(group.action)} '
                  '${_CulinaryAdaptationCardState._actionLabel(group.action, l10n)}',
                  style: context.text.labelSmall?.copyWith(
                    color: accentFg,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              for (final name in group.ingredients)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: pillBg,
                    borderRadius: Radii.brSm,
                    border: Border.all(color: pillBorder),
                  ),
                  child: Text(
                    name,
                    style: context.text.labelMedium?.copyWith(
                      color: context.colors.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            group.guidance,
            style: context.text.bodySmall?.copyWith(
              color: secondaryColor,
              height: 1.4,
            ),
          ),
        ],
      ],
    );
  }
}
