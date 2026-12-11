import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/features/suggestions/domain/entities/dish_suggestion.dart';
import 'package:sweepfood/l10n/app_localizations.dart';

/// Read-only cooking guidance; pantry and shopping quantities remain unchanged.
class CulinaryAdaptationCard extends StatelessWidget {
  const CulinaryAdaptationCard({required this.adaptations, super.key});

  final List<CulinaryAdaptation> adaptations;

  String _actionLabel(String action, AppL10n l10n) => switch (action) {
    'reduce' => l10n.adaptationActionReduce,
    'substitute' => l10n.adaptationActionSubstitute,
    'omit' => l10n.adaptationActionOmit,
    _ => l10n.adaptationActionNote,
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
            Text(l10n.adaptationCardTitle, style: theme.textTheme.titleSmall),
            Gap.gapXs,
            Text(
              l10n.adaptationCardReadOnlyHint,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            Gap.gapSm,
            for (final item in adaptations)
              Padding(
                padding: const EdgeInsets.only(bottom: Gap.xs),
                child: Text(
                  '${_actionLabel(item.action, l10n)} (${item.ingredientName}): '
                  '${item.localizedGuidance(lang)}',
                  style: theme.textTheme.bodySmall,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
