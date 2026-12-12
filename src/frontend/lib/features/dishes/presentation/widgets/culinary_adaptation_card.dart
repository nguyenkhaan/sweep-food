import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/features/suggestions/domain/entities/dish_suggestion.dart';
import 'package:sweepfood/l10n/app_localizations.dart';

/// Read-only guidance card showing how to adapt a dish for the user's
/// health conditions or flexible vegetarian diet without mutating pantry/shopping.
class CulinaryAdaptationCard extends StatelessWidget {
  const CulinaryAdaptationCard({
    required this.adaptations,
    super.key,
  });

  final List<CulinaryAdaptation> adaptations;

  String _actionLabel(String action, AppL10n l10n) => switch (action) {
    'reduce' => l10n.adaptationActionReduce,
    'substitute' => l10n.adaptationActionSubstitute,
    'omit' => l10n.adaptationActionOmit,
    _ => l10n.adaptationActionNote,
  };

  IconData _actionIcon(String action) => switch (action) {
    'reduce' => Icons.tune_rounded,
    'substitute' => Icons.swap_horiz_rounded,
    'omit' => Icons.remove_circle_outline_rounded,
    _ => Icons.info_outline_rounded,
  };

  @override
  Widget build(BuildContext context) {
    if (adaptations.isEmpty) return const SizedBox.shrink();
    final l10n = context.l10n;
    final lang = Localizations.localeOf(context).languageCode;
    final theme = Theme.of(context);

    return Semantics(
      container: true,
      label: l10n.adaptationCardTitle,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(Gap.md),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(Radii.lg),
          border: Border.all(color: theme.colorScheme.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ExcludeSemantics(
                  child: Icon(
                    Icons.tune_rounded,
                    size: 18,
                    color: theme.colorScheme.primary,
                  ),
                ),
                Gap.gapXs,
                Expanded(
                  child: Text(
                    l10n.adaptationCardTitle,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
              ],
            ),
            Gap.gapXs,
            Text(
              l10n.adaptationCardReadOnlyHint,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            Gap.gapSm,
            for (final item in adaptations) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: Gap.xs),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ExcludeSemantics(
                      child: Icon(
                        _actionIcon(item.action),
                        size: 16,
                        color: theme.colorScheme.secondary,
                      ),
                    ),
                    Gap.gapXs,
                    Expanded(
                      child: Text(
                        '${_actionLabel(item.action, l10n)} (${item.ingredientName}): '
                        '${item.localizedGuidance(lang)}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
