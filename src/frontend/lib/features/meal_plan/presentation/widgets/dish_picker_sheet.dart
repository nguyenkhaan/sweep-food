import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/app/theme/app_typography.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/widgets/app_bottom_sheet.dart';
import 'package:sweepfood/core/widgets/async_value_widget.dart';
import 'package:sweepfood/core/widgets/recipe_image.dart';
import 'package:sweepfood/features/dishes/domain/repositories/dish_repository.dart';
import 'package:sweepfood/features/dishes/presentation/controllers/dish_library_controller.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_proposal.dart';
import 'package:sweepfood/features/meal_plan/presentation/controllers/meal_plan_proposal_controller.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/personalization_controller.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/safety_action_guard.dart';
import 'package:sweepfood/shared/presentation/allergy_warning_banner.dart';

class DishPickResult {
  const DishPickResult({
    required this.dishId,
    required this.name,
    required this.servings,
    this.imageUrl,
  });

  final String dishId;
  final String name;
  final double servings;
  final String? imageUrl;
}

enum _PickerTab { suggestions, catalog }

/// M-02 Gán món vào ô (Concept B · Format 1 Crisp Sheet).
class DishPickerSheet extends ConsumerStatefulWidget {
  const DishPickerSheet({required this.query, super.key});
  final MealChoiceQuery query;

  static Future<DishPickResult?> show(BuildContext context, MealChoiceQuery query) {
    return showAppBottomSheet<DishPickResult>(
      context,
      builder: (_) => DishPickerSheet(query: query),
    );
  }

  @override
  ConsumerState<DishPickerSheet> createState() => _DishPickerSheetState();
}

class _DishPickerSheetState extends ConsumerState<DishPickerSheet> {
  _PickerTab _tab = _PickerTab.suggestions;
  final TextEditingController _searchController = TextEditingController();

  String _keyword = '';
  String? _dishType;
  int _page = 1;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _applyFilters(String? type) {
    FocusScope.of(context).unfocus();
    setState(() {
      _keyword = _searchController.text.trim();
      _dishType = type;
      _page = 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sweep = context.sweep;
    final allowed = ref.watch(safetyActionsAllowedProvider);
    final asyncSuggestions = ref.watch(mealChoicesProvider(widget.query));
    final servings = ref.watch(personalizationControllerProvider.select((p) => p.nutrition.householdSize));
    final library = dishLibraryProvider((keyword: _keyword, dishType: _dishType, page: _page));

    return SheetBody(
      icon: AppIcons.chefHat,
      title: l10n.mealPlanPickDish,
      subtitle: l10n.mealPlanPickDishSub,
      child: !allowed
          ? Padding(padding: const EdgeInsets.all(Gap.lg), child: Text(l10n.safetySyncPending))
          : SizedBox(
        height: 460,
        child: Column(
          children: [
            if (_tab == _PickerTab.suggestions && !asyncSuggestions.isLoading &&
                (asyncSuggestions.asData?.value.warnings.isNotEmpty ?? false))
              AllergyWarningBanner(warnings: asyncSuggestions.requireValue.warnings),
            SheetSegmentedControl<_PickerTab>(
              selected: _tab,
              options: [
                (
                  value: _PickerTab.suggestions,
                  label: l10n.dishLibrarySuggestions,
                  icon: AppIcons.chefHat,
                ),
                (
                  value: _PickerTab.catalog,
                  label: l10n.dishLibrary,
                  icon: AppIcons.search,
                ),
              ],
              onChanged: (next) => setState(() => _tab = next),
            ),
            Gap.gapSm,
            Expanded(
              child: _tab == _PickerTab.suggestions
                  ? AsyncValueWidget<MealPlanProposal>(
                      value: asyncSuggestions,
                      onRetry: () => ref.invalidate(mealChoicesProvider(widget.query)),
                      data: (proposal) {
                        final list = proposal.items;
                        if (list.isEmpty) {
                          return Center(
                            child: Text(
                              proposal.status == 'UNKNOWN' ? l10n.mealPlanProposalUnknown : l10n.mealPlanNoAccountableRecipes,
                              textAlign: TextAlign.center,
                              style: context.text.bodyMedium?.copyWith(
                                color: sweep.textSecondary,
                              ),
                            ),
                          );
                        }
                        return SheetGroupCard(
                          child: ListView.separated(
                            itemCount: list.length,
                            separatorBuilder: (_, __) =>
                                Divider(height: 1, color: sweep.hairline),
                            itemBuilder: (context, i) {
                              final s = list[i];
                              return _DishPickRow(
                                name: s.recipeName,
                                imageUrl: s.imageUrl,
                                subtitle: s.missingIngredients == 0 ? l10n.mealProjectedEnough :
                                    s.missingIngredients == null ? l10n.mealPlanProposalUnknown :
                                    l10n.mealProjectedMissing(s.missingIngredients!),
                                scoreBadge: l10n.homeMealServings(s.servings),
                                onTap: () => Navigator.of(context).pop(
                                  DishPickResult(
                                    dishId: s.recipeId,
                                    imageUrl: s.imageUrl,
                                    name: s.recipeName,
                                    servings: s.servings,
                                  ),
                                ),
                              );
                            },
                          ),
                        );
                      },
                    )
                  : Column(
                      children: [
                        TextField(
                          controller: _searchController,
                          decoration: InputDecoration(
                            hintText: l10n.dishLibrarySearch,
                            prefixIcon: const Icon(AppIcons.search, size: 18),
                            suffixIcon: IconButton(
                              tooltip: l10n.dishLibrarySearch,
                              icon: const Icon(AppIcons.arrowRight, size: 18),
                              onPressed: () => _applyFilters(_dishType),
                            ),
                            isDense: true,
                          ),
                          textInputAction: TextInputAction.search,
                          onSubmitted: (_) => _applyFilters(_dishType),
                        ),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            spacing: Gap.xs,
                            children: [
                              for (final (type, label) in <(String?, String)>[
                                (null, l10n.suggestionsFilterAll),
                                ('Món chính', l10n.dishLibraryMain),
                                ('Canh', l10n.dishLibrarySoup),
                                ('Món khai vị / Gỏi', l10n.dishLibraryStarter),
                                ('Món ăn vặt', l10n.dishLibrarySnack),
                              ])
                                ChoiceChip(
                                  label: Text(label),
                                  selected: type == _dishType,
                                  onSelected: (_) => _applyFilters(type),
                                ),
                            ],
                          ),
                        ),
                        Gap.gapSm,
                        Expanded(
                          child: AsyncValueWidget(
                            value: ref.watch(library),
                            onRetry: () => ref.invalidate(library),
                            data: (page) {
                              if (page.items.isEmpty) {
                                return Center(child: SingleChildScrollView(child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(l10n.dishLibraryEmpty, textAlign: TextAlign.center),
                                    if (_keyword.isNotEmpty || _dishType != null)
                                      TextButton(onPressed: () {
                                        _searchController.clear();
                                        _applyFilters(null);
                                      }, child: Text(l10n.dishLibraryClear)),
                                  ],
                                )));
                              }
                              return Column(children: [
                                Expanded(child: SheetGroupCard(
                                  child: ListView.separated(
                                    key: ValueKey((_keyword, _dishType, _page)),
                                    itemCount: page.items.length,
                                    separatorBuilder: (_, __) => Divider(height: 1, color: sweep.hairline),
                                    itemBuilder: (context, i) {
                                      final dish = page.items[i];
                                      final block = page.planBlocks[dish.id];
                                      return _DishPickRow(
                                        name: dish.name,
                                        subtitle: switch (block) {
                                          PlanBlock.catalog => l10n.mealPlanCatalogBlocked,
                                          PlanBlock.profile => l10n.mealPlanProfileBlocked,
                                          null => '${l10n.minutesLabel(dish.cookTimeMin)} · ${l10n.homeMealServings(servings.toDouble())}',
                                        },
                                        imageUrl: dish.imageUrl,
                                        onTap: block != null ? null : () => Navigator.of(context).pop(
                                          DishPickResult(
                                            dishId: dish.id,
                                            name: dish.name,
                                            servings: servings.toDouble(),
                                            imageUrl: dish.imageUrl,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                )),
                                if (page.total > page.perPage)
                                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                                    IconButton(
                                      tooltip: MaterialLocalizations.of(context).previousPageTooltip,
                                      onPressed: page.page > 1 ? () => setState(() => _page--) : null,
                                      icon: const Icon(AppIcons.chevronLeft),
                                    ),
                                    Text(l10n.dishLibraryPage(page.page, (page.total / page.perPage).ceil())),
                                    IconButton(
                                      tooltip: MaterialLocalizations.of(context).nextPageTooltip,
                                      onPressed: page.page * page.perPage < page.total
                                          ? () => setState(() => _page++) : null,
                                      icon: const Icon(AppIcons.chevronRight),
                                    ),
                                  ]),
                              ]);
                            },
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

class _DishPickRow extends StatelessWidget {
  const _DishPickRow({
    required this.name,
    required this.subtitle,
    required this.onTap,
    this.imageUrl,
    this.scoreBadge,
  });

  final String name;
  final String subtitle;
  final VoidCallback? onTap;
  final String? imageUrl;
  final String? scoreBadge;

  @override
  Widget build(BuildContext context) {
    final sweep = context.sweep;
    return InkWell(
      onTap: onTap == null ? null : () {
        AppHaptics.selection();
        onTap!();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Gap.md,
          vertical: Gap.sm + 3,
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: Radii.brMd,
              child: RecipeImage(
                imageUrl: imageUrl,
                width: 46,
                height: 46,
                iconSize: 20,
              ),
            ),
            const SizedBox(width: Gap.sm + 2),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: onTap == null ? 3 : 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodySmall?.copyWith(
                      color: sweep.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: Gap.xs),
            if (scoreBadge != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: sweep.heroSurface,
                  borderRadius: BorderRadius.circular(Radii.pill),
                ),
                child: Text(
                  scoreBadge!,
                  style: AppTypography.tabular(
                    context.text.labelSmall?.copyWith(
                      letterSpacing: 0,
                      color: sweep.onHeroSurface,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              )
            else if (onTap != null)
              Icon(AppIcons.chevronRight, size: 17, color: sweep.textTertiary),
          ],
        ),
      ),
    );
  }
}
