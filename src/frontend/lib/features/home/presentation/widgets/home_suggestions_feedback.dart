import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/error/error_mapper.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/widgets/loading_skeleton.dart';
import 'package:sweepfood/core/widgets/secondary_button.dart';
import 'package:sweepfood/features/suggestions/domain/entities/dish_suggestion.dart';

/// Feedback for the recommendation region without replacing the kitchen hub.
class HomeSuggestionsFeedback extends StatelessWidget {
  const HomeSuggestionsFeedback({
    required this.value,
    required this.onRetry,
    required this.onViewSuggestions,
    super.key,
  });

  final AsyncValue<List<DishSuggestion>> value;
  final VoidCallback onRetry;
  final VoidCallback onViewSuggestions;

  @override
  Widget build(BuildContext context) => value.when(
    loading: () => const DelayedSkeleton(
      child: SkeletonBox(height: Gap.xxl * 2, radius: Radii.lg),
    ),
    error: (error, stack) => _FeedbackCard(
      message: mapError(error, stack).localizedMessage(context.l10n),
      actionLabel: context.l10n.commonRetry,
      onAction: onRetry,
    ),
    data: (items) => items.isEmpty
        ? _FeedbackCard(
            title: context.l10n.suggestionsEmptyFilteredTitle,
            message: context.l10n.suggestionsEmptyFilteredBody,
            actionLabel: context.l10n.seeAll,
            onAction: onViewSuggestions,
          )
        : const SizedBox.shrink(),
  );
}

class _FeedbackCard extends StatelessWidget {
  const _FeedbackCard({
    this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final String? title;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: context.sweep.subtleFill,
        borderRadius: Radii.brLg,
      ),
      child: Padding(
        padding: Insets.card,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null) ...[
              Text(title!, style: context.text.titleSmall),
              Gap.gapXs,
            ],
            Text(message, style: context.text.bodyMedium),
            Gap.gapSm,
            SecondaryButton(label: actionLabel, onPressed: onAction),
          ],
        ),
      ),
    ),
  );
}
