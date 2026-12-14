import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/widgets/async_value_widget.dart';
import 'package:sweepfood/core/widgets/emerald_split_header.dart';
import 'package:sweepfood/core/widgets/empty_state.dart';
import 'package:sweepfood/core/widgets/loading_skeleton.dart';
import 'package:sweepfood/core/widgets/suggestion_card.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/safety_action_guard.dart';
import 'package:sweepfood/features/suggestions/domain/entities/dish_suggestion.dart';
import 'package:sweepfood/features/suggestions/domain/entities/suggestion_results.dart';
import 'package:sweepfood/features/suggestions/presentation/controllers/suggestion_list_controller.dart';
import 'package:sweepfood/features/suggestions/presentation/widgets/suggestion_card_chips.dart';
import 'package:sweepfood/shared/domain/safety_diagnostic.dart';
import 'package:sweepfood/shared/presentation/allergy_warning_banner.dart';
import 'package:sweepfood/shared/presentation/safety_diagnostic_view.dart';

/// Real recommendations for the pantry items selected by the user (Concept B · Format 1).
class CookableRecipesScreen extends ConsumerWidget {
  const CookableRecipesScreen({
    required this.selectedItems,
    this.initialPrompt = '',
    super.key,
  });

  final List<PantryItem> selectedItems;
  final String initialPrompt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = (items: selectedItems, prompt: initialPrompt, alternativeToRecipeId: null);
    final allowed = ref.watch(safetyActionsAllowedProvider);
    final suggestions = ref.watch(cookableSuggestionProvider(query));
    final results = suggestions.asData?.value;
    final cs = context.colors;

    return EmeraldSystemOverlay(
      child: Scaffold(
        backgroundColor: cs.surface,
        body: Column(
          children: [
            EmeraldSplitHeader(
              title: 'Gợi ý từ tủ',
              subtitle: selectedItems.isNotEmpty
                  ? 'Từ ${selectedItems.length} nguyên liệu đã chọn'
                  : null,
            ),
            if (allowed && !suggestions.isLoading && results.blockedDiagnostic == null && results.responseWarnings.isNotEmpty)
              AllergyWarningBanner(warnings: results.responseWarnings),
            Expanded(
              child: !allowed
                  ? Center(child: Text(context.l10n.safetySyncPending))
                  : RefreshIndicator(
                onRefresh: () =>
                    ref.refresh(cookableSuggestionProvider(query).future),
                child: AsyncValueWidget<List<DishSuggestion>>(
                  value: suggestions.isLoading ? const AsyncLoading() : suggestions,
                  loading: const _CookableRecipesSkeleton(),
                  delaySkeleton: false,
                  onRetry: () =>
                      ref.invalidate(cookableSuggestionProvider(query)),
                  data: (items) => _CookableRecipeList(items: items, pantry: selectedItems),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CookableRecipeList extends StatelessWidget {
  const _CookableRecipeList({required this.items, required this.pantry});

  final List<PantryItem> pantry;

  final List<DishSuggestion> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      final diagnostic = items.blockedDiagnostic;
      if (diagnostic != null) {
        return PantryAlternativeSearch(
          key: ValueKey(diagnostic.recipeId), diagnostic: diagnostic, pantry: pantry,
        );
      }
      return ListView(
        key: const Key('cookable-recipes-empty'),
        padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.xl, Gap.lg, Gap.xxl),
        children: [
          EmptyState(
            illustrationAsset: 'assets/illustrations/empty_search.svg',
            title: 'Chưa có công thức phù hợp',
            message: 'Hãy thử chọn thêm nguyên liệu hoặc thay đổi yêu cầu.',
            icon: AppIcons.utensils,
            actionLabel: 'Quay lại chọn nguyên liệu',
            onAction: () => context.pop(),
          ),
        ],
      );
    }

    return ListView.builder(
      key: const Key('cookable-recipes-results'),
      padding: EdgeInsets.fromLTRB(
        Gap.lg,
        Gap.xs,
        Gap.lg,
        MediaQuery.paddingOf(context).bottom + Gap.xl,
      ),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final suggestion = items[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: Gap.md),
          child: SuggestionCard(
            title: suggestion.dish.name,
            score: suggestion.score,
            rank: suggestion.rank,
            meta: suggestion.dish.shortMeta(context.l10n),
            chips: suggestion.cardChips(context.l10n),
            fitReasons: suggestion.fitReasons.take(3).toList(),
            imageUrl: suggestion.dish.imageUrl,
            heroTag: 'dish-${suggestion.id}',
            onTap: () => context.push(
              '${Routes.suggestions}/dish/${suggestion.id}',
              extra: suggestion,
            ),
          ),
        );
      },
    );
  }
}

/// A new search, not a modification or safety reassessment of the blocked dish.
class PantryAlternativeSearch extends ConsumerStatefulWidget {
  const PantryAlternativeSearch({
    required this.diagnostic,
    required this.pantry,
    super.key,
  });

  final SafetyDiagnostic diagnostic;
  final List<PantryItem> pantry;

  @override
  ConsumerState<PantryAlternativeSearch> createState() => _PantryAlternativeSearchState();
}

class _PantryAlternativeSearchState extends ConsumerState<PantryAlternativeSearch> {
  bool _searchRequested = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (!_searchRequested) {
      return ListView(
        padding: const EdgeInsets.all(Gap.lg),
        children: [
          SafetyDiagnosticView(diagnostic: widget.diagnostic),
          Gap.gapMd,
          FilledButton(
            onPressed: () => setState(() => _searchRequested = true),
            child: Text(l10n.findPantryAlternative),
          ),
        ],
      );
    }
    final provider = cookableSuggestionProvider((
      items: widget.pantry, prompt: '', alternativeToRecipeId: widget.diagnostic.recipeId,
    ));
    final results = ref.watch(provider);
    final items = results.asData?.value;
    return Column(
      children: [
        if (!results.isLoading && items != null && items.responseWarnings.isNotEmpty)
          AllergyWarningBanner(warnings: items.responseWarnings),
        Expanded(
          child: AsyncValueWidget<List<DishSuggestion>>(
            value: results.isLoading ? const AsyncLoading() : results,
            loading: const _CookableRecipesSkeleton(),
            delaySkeleton: false,
            onRetry: () => ref.invalidate(provider),
            data: (items) => items.isEmpty
                ? ListView(children: [
                    EmptyState(title: l10n.noPantryAlternative, message: l10n.noPantryAlternativeBody),
                  ])
                : _CookableRecipeList(items: items, pantry: widget.pantry),
          ),
        ),
      ],
    );
  }
}

class _CookableRecipesSkeleton extends StatelessWidget {
  const _CookableRecipesSkeleton();

  static const _cardCount = 4;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      key: const Key('cookable-recipes-skeleton'),
      padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.xs, Gap.lg, Gap.xl),
      itemCount: _cardCount,
      separatorBuilder: (_, __) => const SizedBox(height: Gap.md),
      itemBuilder: (_, __) => const _RecipeCardSkeleton(),
    );
  }
}

class _RecipeCardSkeleton extends StatelessWidget {
  const _RecipeCardSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: Padding(
        padding: EdgeInsets.all(Gap.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SkeletonBox(width: 44, height: 44, radius: Radii.md),
                SizedBox(width: Gap.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox(width: 180, height: 18),
                      SizedBox(height: Gap.xs),
                      SkeletonBox(width: 128, height: 12),
                    ],
                  ),
                ),
                SkeletonBox(width: 72, height: 24, radius: Radii.pill),
              ],
            ),
            SizedBox(height: Gap.md),
            SkeletonBox(height: 12),
            SizedBox(height: Gap.xs),
            SkeletonBox(width: 220, height: 12),
            SizedBox(height: Gap.md),
            SkeletonBox(height: 40, radius: Radii.md),
          ],
        ),
      ),
    );
  }
}
