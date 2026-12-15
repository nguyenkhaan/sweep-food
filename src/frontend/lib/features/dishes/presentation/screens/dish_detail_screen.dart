import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/app/theme/app_typography.dart';
import 'package:sweepfood/core/config/app_config_provider.dart';
import 'package:sweepfood/core/error/failure.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/utils/extensions/date_time_x.dart';
import 'package:sweepfood/core/widgets/app_snackbar.dart';
import 'package:sweepfood/core/widgets/async_value_widget.dart';
import 'package:sweepfood/core/widgets/kitchen_micro_interactions.dart';
import 'package:sweepfood/core/widgets/loading_skeleton.dart';
import 'package:sweepfood/core/widgets/recipe_image.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/features/cooking/presentation/controllers/cooking_controller.dart';
import 'package:sweepfood/features/cooking/domain/entities/cooking_preview.dart';
import 'package:sweepfood/features/cooking/presentation/widgets/custom_usage_sheet.dart';
import 'package:sweepfood/features/cooking/presentation/widgets/post_cook_confirm_sheet.dart';
import 'package:sweepfood/features/dishes/domain/entities/dish.dart';
import 'package:sweepfood/features/dishes/domain/entities/recipe_availability.dart';
import 'package:sweepfood/features/dishes/presentation/controllers/dish_detail_controller.dart';
import 'package:sweepfood/features/dishes/presentation/widgets/cooking_steps_view.dart';
import 'package:sweepfood/features/dishes/presentation/widgets/culinary_adaptation_card.dart';
import 'package:sweepfood/features/dishes/presentation/widgets/guided_cook_sheet.dart';
import 'package:sweepfood/features/dishes/presentation/widgets/ingredient_checklist.dart';
import 'package:sweepfood/features/dishes/presentation/widgets/recipe_shopping_button.dart';
import 'package:sweepfood/features/favorites/presentation/controllers/favorite_recipes_controller.dart';
import 'package:sweepfood/features/favorites/presentation/widgets/add_to_menu_sheet.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_entry.dart';
import 'package:sweepfood/features/meal_plan/presentation/controllers/meal_clock.dart';
import 'package:sweepfood/features/meal_plan/presentation/controllers/meal_plan_controller.dart';
import 'package:sweepfood/features/meal_plan/presentation/widgets/meal_target_sheet.dart';
import 'package:sweepfood/features/nutrition/presentation/widgets/macro_breakdown.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item.dart';
import 'package:sweepfood/features/pantry/presentation/controllers/pantry_list_controller.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/safety_action_guard.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/safety_sync_banner.dart';
import 'package:sweepfood/features/suggestions/domain/entities/dish_suggestion.dart';
import 'package:sweepfood/shared/domain/nutrition_profile.dart';
import 'package:sweepfood/shared/presentation/allergy_warning_banner.dart';

/// D-01 — Chi tiết món (Concept B · Format 1: Full-Bleed Photo Hero + Rising
/// Crisp Sheet + Inline Servings Stepper inside Ingredients Card).
class DishDetailScreen extends ConsumerWidget {
  const DishDetailScreen({
    required this.dishId,
    this.mealPlanItemId,
    this.suggestion,
    this.initialServings,
    super.key,
  });

  final String dishId;
  final String? mealPlanItemId;
  final DishSuggestion? suggestion;
  final int? initialServings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(dishByIdProvider(dishId));
    final isFav = ref.watch(isRecipeFavoriteProvider(dishId));
    final user = ref.watch(sessionControllerProvider).asData?.value?.user;
    final cs = context.colors;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: cs.surfaceContainerLowest,
        systemNavigationBarIconBrightness:
            Theme.of(context).brightness == Brightness.dark
            ? Brightness.light
            : Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: cs.surface,
        body: AsyncValueWidget<Dish>(
          value: async,
          loading: const DishDetailSkeleton(),
          onRetry: () => ref.invalidate(dishByIdProvider(dishId)),
          data: (dish) => _DishDetailVisit(
            key: ValueKey((dishId, user?.id, initialServings, mealPlanItemId)),
            mealPlanItemId: mealPlanItemId,
            dish: dish,
            defaultServings: initialServings != null && initialServings! > 0
                ? initialServings!
                : user?.nutritionProfile.householdSize ??
                    NutritionProfile.defaultHouseholdSize,
            score: suggestion?.score,
            suggestion: suggestion,
            isFav: isFav,
          ),
        ),
      ),
    );
  }
}

class _DishDetailVisit extends StatefulWidget {
  const _DishDetailVisit({
    required this.dish,
    required this.defaultServings,
    required this.mealPlanItemId,
    required this.isFav,
    this.score,
    this.suggestion,
    super.key,
  });

  final Dish dish;
  final int defaultServings;
  final String? mealPlanItemId;
  final bool isFav;
  final int? score;
  final DishSuggestion? suggestion;

  @override
  State<_DishDetailVisit> createState() => _DishDetailVisitState();
}

class _DishDetailVisitState extends State<_DishDetailVisit> {
  int? _servings;

  void _setServings(int value) {
    if (mounted) setState(() => _servings = value < 1 ? 1 : value);
  }

  @override
  Widget build(BuildContext context) => _DishDetailBody(
    dish: widget.mealPlanItemId == null
        ? widget.dish.scaledTo(_servings ?? widget.defaultServings)
        : widget.dish,
    mealPlanItemId: widget.mealPlanItemId,
    isFav: widget.isFav,
    score: widget.score,
    suggestion: widget.suggestion,
    onServingsChanged: _setServings,
  );
}

class _DishDetailBody extends ConsumerWidget {
  const _DishDetailBody({
    required this.dish,
    required this.mealPlanItemId,
    required this.onServingsChanged,
    required this.isFav,
    this.score,
    this.suggestion,
  });

  final Dish dish;
  final String? mealPlanItemId;
  final ValueChanged<int> onServingsChanged;
  final bool isFav;
  final int? score;
  final DishSuggestion? suggestion;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final sweep = context.sweep;
    final cs = context.colors;
    final dish = _withRecommendationContext(this.dish, suggestion);
    final dishId = dish.id;
    final bound = mealPlanItemId != null;
    final meal = bound ? ref.watch(todayMealPlanProvider).asData?.value?.entries
        .where((e) => e.id == mealPlanItemId && e.dishId == dishId).firstOrNull ??
        ref.watch(mealPlanControllerProvider).asData?.value?.entries
            .where((e) => e.id == mealPlanItemId && e.dishId == dishId).firstOrNull : null;
    final now = meal == null ? null : ref.watch(mealWindowProvider);
    final elapsed = meal != null &&
        mealSlotHasPassed(meal.date, meal.slot, now: now!);
    final futureMeal = meal != null && meal.date.isAfter(vietnamMealDate(now!));
    final servings = dish.servings;
    final availabilityState = ref.watch(recipeAvailabilityProvider((dishId, meal?.servings ?? servings)));
    final availability = availabilityState.isLoading || availabilityState.hasError
        ? null
        : availabilityState.asData?.value;
    final pantryItems =
        ref.watch(pantryListControllerProvider).asData?.value ??
        const <PantryItem>[];

    return Column(
      children: [
        Expanded(
          child: CustomScrollView(
            slivers: [
              SliverAppBar(
                pinned: true,
                automaticallyImplyLeading: false,
                expandedHeight: 248,
                backgroundColor: cs.surface,
                surfaceTintColor: Colors.transparent,
                elevation: 0,
                scrolledUnderElevation: 0,
                toolbarHeight: 60,
                titleSpacing: Gap.md,
                leadingWidth: 64,
                leading: Center(
                  child: _FloatingHeroButton(
                    icon: AppIcons.arrowLeft,
                    tooltip: 'Quay lại',
                    onPressed: () => context.pop(),
                  ),
                ),
                actions: [
                  if (!bound) ...[
                  _FloatingHeroButton(
                    icon: AppIcons.calendar,
                    tooltip: l10n.mealAddToPlan,
                    onPressed: () {
                      AppHaptics.selection();
                      _scheduleDish(context, ref, dish);
                    },
                  ),
                  const SizedBox(width: Gap.xs),
                  ],
                  _FloatingHeroButton(
                    icon: isFav ? Icons.favorite_rounded : AppIcons.heart,
                    iconWidget: FavoriteHeartBurst(
                      isFavorite: isFav,
                      size: 19,
                      activeColor: sweep.ctaWarm,
                      inactiveColor: sweep.onHeroSurface,
                    ),
                    iconColor: isFav ? sweep.ctaWarm : sweep.onHeroSurface,
                    active: isFav,
                    bounceOnTap: false,
                    tooltip: isFav ? 'Bỏ thích' : 'Yêu thích',
                    onPressed: () {
                      AppHaptics.light();
                      ref
                          .read(favoriteRecipesControllerProvider.notifier)
                          .toggleFavorite(dishId);
                    },
                  ),
                  const SizedBox(width: Gap.xs),
                  Padding(
                    padding: const EdgeInsets.only(right: Gap.md),
                    child: _FloatingHeroButton(
                      icon: AppIcons.bookmark,
                      bounceOnTap: true,
                      tooltip: l10n.favAddToMenuTitle,
                      onPressed: () {
                        AppHaptics.selection();
                        AddToMenuSheet.show(
                          context,
                          recipeId: dishId,
                          recipeName: dish.name,
                        );
                      },
                    ),
                  ),
                ],
                flexibleSpace: LayoutBuilder(
                  builder: (context, constraints) {
                    final topPad = MediaQuery.paddingOf(context).top;
                    final collapsedHeight = topPad + 60;
                    final collapsed =
                        constraints.maxHeight <= collapsedHeight + 24;
                    return FlexibleSpaceBar(
                      centerTitle: false,
                      expandedTitleScale: 1.0,
                      collapseMode: MediaQuery.disableAnimationsOf(context)
                          ? CollapseMode.pin
                          : CollapseMode.parallax,
                      titlePadding: const EdgeInsetsDirectional.only(
                        start: 72,
                        end: 188,
                        bottom: 18,
                      ),
                      title: AnimatedOpacity(
                        opacity: collapsed ? 1.0 : 0.0,
                        duration: AppMotion.resolve(
                          context,
                          context.motion.fast,
                        ),
                        child: Text(
                          dish.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.titleMedium?.copyWith(
                            color: cs.onSurface,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      background: Stack(
                        fit: StackFit.expand,
                        children: [
                          RecipeImage(
                            imageUrl: dish.imageUrl,
                            heroTag: 'dish-$dishId',
                            fit: BoxFit.cover,
                            iconSize: 48,
                          ),
                          IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.black.withValues(alpha: 0.42),
                                    Colors.transparent,
                                    Colors.black.withValues(alpha: 0.28),
                                  ],
                                  stops: const [0.0, 0.48, 1.0],
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: -1,
                            child: Container(
                              height: 20,
                              decoration: BoxDecoration(
                                color: cs.surface,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(20),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),

              // Rising Crisp Sheet Body
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  Gap.lg,
                  Gap.xs,
                  Gap.lg,
                  Gap.xxl,
                ),
                sliver: SliverList.list(
                  children: [
                    Text(
                      dish.name,
                      style: context.text.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: Gap.sm),
                    // Compact metric pill strip
                    Wrap(
                      spacing: Gap.xs,
                      runSpacing: Gap.xs,
                      children: [
                        if (score != null)
                          _MetaPill(
                            label: '$score ${l10n.scoreBadgeLabel}',
                            emphasized: true,
                          ),
                        if (dish.totalTimeMin > 0)
                          _MetaPill(
                            icon: AppIcons.clock,
                            label: '${dish.totalTimeMin} phút',
                          ),
                        if (dish.nutritionPerServing.hasEnergy)
                          _MetaPill(
                            icon: AppIcons.flame,
                            label: l10n.dishMetaKcalPerServing(
                              dish.nutritionPerServing.energyKcal.round(),
                            ),
                          ),
                      ],
                    ),
                    Gap.gapMd,

                    // Nutrition breakdown card
                    MacroBreakdown(nutrition: dish.nutritionPerServing),
                    Gap.gapMd,

                    if (suggestion != null &&
                        suggestion!.adaptations.isNotEmpty) ...[
                      CulinaryAdaptationCard(
                        adaptations: suggestion!.adaptations,
                      ),
                      Gap.gapMd,
                    ],

                    // Unified Ingredients + Inline Servings Stepper Card
                    IngredientCues.wrap(ref, _IngredientsCard(
                      dish: dish,
                      servings: servings,
                      meal: meal,
                      availability: availability,
                      pantryItems: pantryItems,
                      vegetarianConflict: !availabilityState.isLoading &&
                          _vegetarianConflict(availabilityState.error, dishId),
                      adaptations: suggestion?.adaptations ?? const [],
                      isDemo: ref.watch(appConfigProvider).backend.isMock,
                      onServingsChanged: (v) {
                        AppHaptics.selection();
                        onServingsChanged(v);
                      },
                    )),

                    // Unified Cooking Steps Card
                    if (dish.steps.isNotEmpty) ...[
                      Gap.gapMd,
                      _StepsCard(dish: dish),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        if (bound && (meal == null || meal.status != MealPlanItemStatus.planned || elapsed || futureMeal))
          SafeArea(child: Padding(
            padding: Insets.card,
            child: Text(meal == null ? l10n.mealItemUnavailable
                : meal.status != MealPlanItemStatus.planned ? meal.status.label(l10n)
                : elapsed ? l10n.mealTimePassed
                : '${meal.slot.label(l10n)} · ${meal.date.ddMM} · ${meal.servingsLabel(l10n)}'),
          ))
        else
        _CookBar(
          dish: dish,
          meal: meal,
          onCook: () => _previewCookDish(context, ref, dish, meal),
          onGuidedCook: dish.steps.isEmpty
              ? null
              : () => GuidedCookSheet.show(
                  context,
                  dishName: dish.name,
                  steps: dish.steps,
                  onFinishCooking: () => _previewCookDish(
                    context, ref, dish, meal,
                  ),
                ),
        ),
      ],
    );
  }
}

class _FloatingHeroButton extends StatefulWidget {
  const _FloatingHeroButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.iconWidget,
    this.iconColor,
    this.active = false,
    this.bounceOnTap = false,
  });

  final IconData icon;
  final Widget? iconWidget;
  final String tooltip;
  final VoidCallback onPressed;
  final Color? iconColor;
  final bool active;
  final bool bounceOnTap;

  @override
  State<_FloatingHeroButton> createState() => _FloatingHeroButtonState();
}

class _FloatingHeroButtonState extends State<_FloatingHeroButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bounceCtrl;
  late final Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _bounceCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
    );
    _scaleAnim = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(
          begin: 1.0,
          end: 0.92,
        ).chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 45,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: 0.92,
          end: 1.0,
        ).chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 55,
      ),
    ]).animate(_bounceCtrl);
  }

  @override
  void dispose() {
    _bounceCtrl.dispose();
    super.dispose();
  }

  void _handleTap() {
    if (widget.bounceOnTap && !MediaQuery.disableAnimationsOf(context)) {
      _bounceCtrl.forward(from: 0);
    }
    widget.onPressed();
  }

  @override
  Widget build(BuildContext context) {
    final sweep = context.sweep;
    return Tooltip(
      message: widget.tooltip,
      child: Material(
        color: sweep.heroSurface.withValues(alpha: 0.8),
        shape: RoundedRectangleBorder(
          borderRadius: Radii.brMd,
          side: BorderSide(
            color: widget.active
                ? sweep.ctaWarm.withValues(alpha: 0.65)
                : sweep.onHeroSurface.withValues(alpha: 0.18),
          ),
        ),
        child: InkWell(
          borderRadius: Radii.brMd,
          onTap: _handleTap,
          child: SizedBox(
            width: kMinTapTarget,
            height: kMinTapTarget,
            child: AnimatedBuilder(
              animation: _scaleAnim,
              builder: (context, child) => Transform.scale(
                scale: _bounceCtrl.isAnimating ? _scaleAnim.value : 1.0,
                child: child,
              ),
              child: widget.iconWidget ??
                  Icon(
                    widget.icon,
                    size: 19,
                    color: widget.iconColor ?? sweep.onHeroSurface,
                  ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({required this.label, this.icon, this.emphasized = false});

  final String label;
  final IconData? icon;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final sweep = context.sweep;
    final cs = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: emphasized ? sweep.heroSurface : cs.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(Radii.pill),
        border: Border.all(
          color: emphasized ? sweep.heroSurface : sweep.hairline,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              size: 13.5,
              color: emphasized ? sweep.onHeroMuted : cs.primary,
            ),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: AppTypography.tabular(
              context.text.labelSmall?.copyWith(
                letterSpacing: 0,
                color: emphasized ? sweep.onHeroSurface : sweep.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _IngredientsCard extends StatelessWidget {
  const _IngredientsCard({
    required this.dish,
    required this.servings,
    this.meal,
    required this.availability,
    this.pantryItems = const [],
    required this.vegetarianConflict,
    required this.isDemo,
    required this.onServingsChanged,
    this.adaptations = const [],
  });

  final Dish dish;
  final int servings;
  final MealPlanEntry? meal;
  final RecipeAvailability? availability;
  final List<PantryItem> pantryItems;
  final bool vegetarianConflict;
  final List<CulinaryAdaptation> adaptations;
  final bool isDemo;
  final ValueChanged<int> onServingsChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sweep = context.sweep;
    final cs = context.colors;
    final missing = availability?.items.where((item) =>
      !item.isOptional && item.state == AvailabilityState.shortage &&
      item.missingQuantity != null && item.missingQuantity! > 0).toList();
    final scale = (meal?.servings ?? servings) / servings;

    return Material(
      color: cs.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: Radii.brLg,
        side: BorderSide(color: sweep.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isDemo)
            Padding(
              padding: const EdgeInsets.all(Gap.md),
              child: Text(l10n.availabilityDemo, style: context.text.bodySmall),
            ),
          const AllergyWarningBanner(),
          // Header with inline servings stepper
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Gap.md,
              Gap.sm + 2,
              Gap.sm + 2,
              Gap.sm + 2,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.dishTabIngredients,
                    style: context.text.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: cs.surface,
                    borderRadius: BorderRadius.circular(Radii.pill),
                    border: Border.all(color: sweep.hairline),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (meal == null)
                      _StepperCircle(
                        icon: AppIcons.minus,
                        tooltip: 'Giảm khẩu phần',
                        onTap: servings > 1
                            ? () => onServingsChanged(servings - 1)
                            : null,
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          meal?.servingsLabel(l10n) ?? l10n.servingsCount(servings),
                          style: AppTypography.tabular(
                            context.text.labelMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      if (meal == null)
                      _StepperCircle(
                        icon: AppIcons.add,
                        tooltip: 'Tăng khẩu phần',
                        onTap: servings < 12
                            ? () => onServingsChanged(servings + 1)
                            : null,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: sweep.hairline),
          Padding(
            padding: const EdgeInsets.all(Gap.md),
            child: IngredientChecklist(
              ingredients: scale == 1 ? dish.mainIngredients : [
                for (final item in dish.mainIngredients) item.scaledBy(scale),
              ],
              seasonings: scale == 1 ? dish.seasonings : [
                for (final item in dish.seasonings) item.scaledBy(scale),
              ],
              availability: availability,
              pantryItems: pantryItems,
              vegetarianConflict: vegetarianConflict,
              adaptations: adaptations,
            ),
          ),
          if (missing != null && missing.isNotEmpty) ...[
            Divider(height: 1, color: sweep.hairline),
            Padding(
              padding: Insets.card,
              child: RecipeShoppingButton(
                key: ValueKey((dish.id, servings)),
                missing: missing,
              ),
            ),
          ],
        ],
      ),
    );
  }
}


class _StepperCircle extends StatelessWidget {
  const _StepperCircle({required this.icon, required this.tooltip, this.onTap});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final enabled = onTap != null;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: cs.surfaceContainerLowest,
        shape: CircleBorder(
          side: BorderSide(color: context.sweep.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 30,
            height: 30,
            child: Icon(
              icon,
              size: 14,
              color: enabled ? cs.primary : context.sweep.textTertiary,
            ),
          ),
        ),
      ),
    );
  }
}

class _StepsCard extends StatelessWidget {
  const _StepsCard({required this.dish});

  final Dish dish;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sweep = context.sweep;
    final cs = context.colors;

    return Material(
      color: cs.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: Radii.brLg,
        side: BorderSide(color: sweep.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Gap.md,
              vertical: Gap.sm + 4,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.dishHowTo,
                    style: context.text.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  '${dish.steps.length} bước',
                  style: context.text.labelSmall?.copyWith(
                    letterSpacing: 0,
                    color: sweep.textTertiary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: sweep.hairline),
          Padding(
            padding: const EdgeInsets.all(Gap.md),
            child: CookingStepsView(steps: dish.steps),
          ),
        ],
      ),
    );
  }
}

Dish _withRecommendationContext(Dish dish, DishSuggestion? suggestion) {
  if (suggestion == null) return dish;


  return dish.copyWith(
    prepTimeMin: dish.totalTimeMin == 0
        ? suggestion.dish.prepTimeMin
        : dish.prepTimeMin,
    cookTimeMin: dish.totalTimeMin == 0
        ? suggestion.dish.cookTimeMin
        : dish.cookTimeMin,
  );
}

// The safety API returns 409 with the first blocking decision after the ID.
bool _vegetarianConflict(Object? error, String dishId) =>
    error is ConflictFailure &&
    error.message.startsWith('Recipe $dishId: vegetarian (CONFLICT):');

Future<void> _previewCookDish(
  BuildContext context,
  WidgetRef ref,
  Dish dish,
  MealPlanEntry? meal,
) async {
  if (!ref.read(safetyActionsAllowedProvider)) {
    await showModalBottomSheet<void>(context: context, isScrollControlled: true, builder: (_) => const SafetySyncBanner());
    return;
  }
  try {
    final controller = ref.read(cookingControllerProvider.notifier);
    final CookingPreview preview;
    if (meal != null) {
      final current = ref.read(todayMealPlanProvider).asData?.value?.entries
          .where((e) => e.id == meal.id).firstOrNull;
      if (current != meal || meal.status != MealPlanItemStatus.planned ||
          mealSlotHasPassed(meal.date, meal.slot, now: ref.read(mealClockProvider)())) {
        context.showSnack(context.l10n.mealItemUnavailable);
        return;
      }
      preview = await controller.previewForItem(meal.id);
      if (!context.mounted) return;
      if (preview.mealPlanItemId != meal.id || preview.recipeId != dish.id ||
          preview.servings != meal.servings) {
        ref.invalidate(mealPlanForWeekProvider);
        context.showSnack(context.l10n.mealItemUnavailable);
        return;
      }
    } else {
      final servings = dish.servings.toDouble();
      final target = await MealTargetSheet.show(context, dishId: dish.id, servings: servings);
      if (target == null || !context.mounted) return;
      preview = await controller.previewForDish(dishId: dish.id, servings: servings, target: target);
    }
    if (!context.mounted) return;
    if (preview.hasMissingIngredients) {
      await CustomUsageSheet.show(
        context,
        preview: preview,
        dishName: dish.name,
      );
      return;
    }
    await PostCookConfirmSheet.show(
      context,
      preview: preview,
      dishName: dish.name,
    );
  } catch (error) {
    if (context.mounted) {
      final message = _vegetarianConflict(error, dish.id)
          ? context.l10n.dishVegetarianConflict
          : error is ConflictFailure &&
                error.message.startsWith('Recipe ${dish.id}:')
          ? context.l10n.safetyCookUnavailable
          : error is Failure && error is! ConflictFailure
          ? error.localizedMessage(context.l10n)
          : context.l10n.cookPreviewUnavailable;
      AppSnack.show(context, message);
    }
  }
}

Future<void> _scheduleDish(
  BuildContext context,
  WidgetRef ref,
  Dish dish,
) async {
  if (!ref.read(safetyActionsAllowedProvider)) {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const SafetySyncBanner(),
    );
    return;
  }
  try {
    final target = await MealTargetSheet.show(
      context,
      dishId: dish.id,
      servings: dish.servings.toDouble(),
      planning: true,
    );
    if (target == null || !context.mounted) return;
    await ref
        .read(cookingControllerProvider.notifier)
        .scheduleDish(
          dishId: dish.id,
          servings: dish.servings.toDouble(),
          target: target,
        );
    if (context.mounted) context.showSnack(context.l10n.mealSaved);
  } catch (_) {
    if (context.mounted) context.showSnack(context.l10n.cookPreviewUnavailable);
  }
}

class _CookBar extends ConsumerStatefulWidget {
  const _CookBar({
    required this.dish,
    required this.meal,
    required this.onCook,
    this.onGuidedCook,
  });

  final Dish dish;
  final MealPlanEntry? meal;
  final Future<void> Function() onCook;
  final VoidCallback? onGuidedCook;

  @override
  ConsumerState<_CookBar> createState() => _CookBarState();
}

class _CookBarState extends ConsumerState<_CookBar> {
  bool _busy = false;

  Future<void> _handleCook() async {
    if (!ref.read(safetyActionsAllowedProvider)) {
      await showModalBottomSheet<void>(context: context, isScrollControlled: true, builder: (_) => const SafetySyncBanner());
      return;
    }
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.onCook();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sweep = context.sweep;
    final cs = context.colors;
    final allowed = ref.watch(safetyActionsAllowedProvider);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: cs.surfaceContainerLowest,
        border: Border(top: BorderSide(color: sweep.hairline)),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.sm),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (widget.meal case final meal?)
            Text('${meal.slot.label(context.l10n)} · ${meal.date.ddMM} · ${meal.servingsLabel(context.l10n)}'),
          Row(
          children: [
            if (widget.onGuidedCook != null) ...[
              Expanded(
                flex: 42,
                child: SizedBox(
                  height: kMinTapTarget,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: cs.primary,
                      side: BorderSide(color: sweep.hairline),
                      padding: const EdgeInsets.symmetric(horizontal: Gap.sm),
                      shape: const RoundedRectangleBorder(
                        borderRadius: Radii.brLg,
                      ),
                    ),
                    onPressed: _busy || !allowed ? null : widget.onGuidedCook,
                    icon: const Icon(AppIcons.timer, size: 17),
                    label: const Text(
                      'Từng bước',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: Gap.sm),
            ],
            Expanded(
              flex: 58,
              child: SizedBox(
                height: kMinTapTarget,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: sweep.ctaWarm,
                    foregroundColor: sweep.onCtaWarm,
                    elevation: 0,
                    shadowColor: Colors.transparent,
                    padding: const EdgeInsets.symmetric(horizontal: Gap.sm),
                    shape: const RoundedRectangleBorder(
                      borderRadius: Radii.brLg,
                    ),
                  ),
                  onPressed: _busy ? null : _handleCook,
                  icon: _busy
                      ? SizedBox(
                          width: 17,
                          height: 17,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: sweep.onCtaWarm,
                          ),
                        )
                      : const Icon(AppIcons.cook, size: 18),
                  label: Text(
                    _busy ? 'Đang tải...' : context.l10n.dishCookedThis,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
          ],
          ),
        ]),
      ),
    );
  }
}
