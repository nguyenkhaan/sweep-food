import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/widgets/recipe_image.dart';
import 'package:sweepfood/features/home/presentation/widgets/home_pressable.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_entry.dart';
import 'package:sweepfood/features/suggestions/domain/entities/dish_suggestion.dart';

/// Upcoming Meal Spotlight with interactive `Sáng · Trưa · Tối` sliding switcher,
/// auto-advance past `cooked` slots, and 1 primary CTA + 1 subtle link.
class UpcomingMealSpotlightCard extends StatefulWidget {
  const UpcomingMealSpotlightCard({
    required this.weeklyPlan,
    required this.fallbackSuggestion,
    super.key,
  });

  final MealPlan? weeklyPlan;
  final DishSuggestion? fallbackSuggestion;

  @override
  State<UpcomingMealSpotlightCard> createState() =>
      _UpcomingMealSpotlightCardState();
}

class _UpcomingMealSpotlightCardState extends State<UpcomingMealSpotlightCard> {
  static const _slots = [MealSlot.breakfast, MealSlot.lunch, MealSlot.dinner];
  late int _selectedIdx;
  int _direction = 1;

  @override
  void initState() {
    super.initState();
    _selectedIdx = _initialSlotIndex();
  }

  int _initialSlotIndex() {
    final now = DateTime.now();
    final hour = now.hour;
    var preferred = hour < 10 ? 0 : (hour < 14 ? 1 : 2);
    final plan = widget.weeklyPlan;
    if (plan != null) {
      for (var i = preferred; i < _slots.length; i++) {
        final entry = plan.entryAt(now, _slots[i]);
        if (entry != null && entry.status != MealPlanItemStatus.completed) {
          return i;
        }
      }
    }
    return preferred;
  }

  void _selectSlot(int next) {
    if (next == _selectedIdx) return;
    AppHaptics.selection();
    setState(() {
      _direction = next > _selectedIdx ? 1 : -1;
      _selectedIdx = next;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final sweep = context.sweep;
    final now = DateTime.now();
    final slot = _slots[_selectedIdx];
    final entry = widget.weeklyPlan?.entryAt(now, slot);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final switchDuration = AppMotion.resolve(
      context,
      const Duration(milliseconds: 200),
    );

    return Container(
      padding: const EdgeInsets.all(Gap.md),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLowest,
        borderRadius: Radii.brLg,
        border: Border.all(color: sweep.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Bữa ăn sắp tới',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: Gap.xs),
              InkWell(
                borderRadius: BorderRadius.circular(Radii.sm),
                onTap: () => context.push(Routes.mealPlan),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  child: Text(
                    'Lịch cả tuần',
                    style: context.text.labelMedium?.copyWith(
                      color: cs.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: Gap.sm),
          // Sliding segmented bar: Sáng · Trưa · Tối
          Container(
            height: 36,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: sweep.subtleFill,
              borderRadius: BorderRadius.circular(Radii.pill),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final segWidth = constraints.maxWidth / 3;
                return Stack(
                  children: [
                    AnimatedAlign(
                      duration: AppMotion.resolve(
                        context,
                        const Duration(milliseconds: 220),
                      ),
                      curve: AppMotion.easeInOutEmil,
                      alignment: _selectedIdx == 0
                          ? Alignment.centerLeft
                          : (_selectedIdx == 1
                                ? Alignment.center
                                : Alignment.centerRight),
                      child: Container(
                        width: segWidth,
                        height: double.infinity,
                        decoration: BoxDecoration(
                          color: cs.primary,
                          borderRadius: BorderRadius.circular(Radii.pill),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        for (var i = 0; i < _slots.length; i++)
                          Expanded(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => _selectSlot(i),
                              child: Center(
                                child: Text(
                                  _slots[i].label(context.l10n),
                                  style: context.text.labelMedium?.copyWith(
                                    color: i == _selectedIdx
                                        ? cs.onPrimary
                                        : sweep.textSecondary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: Gap.md),
          AnimatedSwitcher(
            duration: switchDuration,
            switchInCurve: AppMotion.easeOutEmil,
            switchOutCurve: AppMotion.easeOutEmil,
            transitionBuilder: (child, anim) {
              if (reduceMotion) {
                return FadeTransition(opacity: anim, child: child);
              }
              final slide = Tween<Offset>(
                begin: Offset(0.05 * _direction, 0),
                end: Offset.zero,
              ).animate(anim);
              return FadeTransition(
                opacity: anim,
                child: SlideTransition(position: slide, child: child),
              );
            },
            child: KeyedSubtree(
              key: ValueKey('meal_slot_${slot.wire}_${entry?.id ?? "fb"}'),
              child: _buildSlotBody(context, entry, widget.fallbackSuggestion),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSlotBody(
    BuildContext context,
    MealPlanEntry? entry,
    DishSuggestion? fallback,
  ) {
    final cs = context.colors;
    final sweep = context.sweep;

    if (entry != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: Radii.brMd,
                child: SizedBox(
                  width: 64,
                  height: 64,
                  child: RecipeImage(
                    imageUrl: entry.dishImageUrl,
                    fit: BoxFit.cover,
                    iconSize: 24,
                  ),
                ),
              ),
              const SizedBox(width: Gap.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (entry.status == MealPlanItemStatus.completed)
                      Container(
                        margin: const EdgeInsets.only(bottom: 4),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: sweep.successBg,
                          borderRadius: BorderRadius.circular(Radii.pill),
                        ),
                        child: Text(
                          'Đã nấu ✓',
                          style: context.text.labelSmall?.copyWith(
                            letterSpacing: 0,
                            color: sweep.successFg,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    Text(
                      entry.dishName ?? 'Món đã chọn',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${entry.servings.round()} khẩu phần · Trong thực đơn tuần',
                      style: context.text.bodySmall?.copyWith(
                        color: sweep.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: Gap.sm),
          HomePressable(
            onTap: () => context.push('${Routes.suggestions}/dish/${entry.dishId}'),
            builder: (context, pressed) => Container(
              height: 46,
              decoration: BoxDecoration(
                color: sweep.ctaWarm,
                borderRadius: Radii.brMd,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Xem cách nấu',
                    style: context.text.labelLarge?.copyWith(
                      color: sweep.onCtaWarm,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 6),
                  TrailingIconNudge(
                    pressed: pressed,
                    icon: AppIcons.arrowRight,
                    color: sweep.onCtaWarm,
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    if (fallback != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: Radii.brMd,
                child: SizedBox(
                  width: 64,
                  height: 64,
                  child: RecipeImage(
                    imageUrl: fallback.dish.imageUrl,
                    fit: BoxFit.cover,
                    iconSize: 24,
                  ),
                ),
              ),
              const SizedBox(width: Gap.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(bottom: 4),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: cs.primaryContainer,
                        borderRadius: BorderRadius.circular(Radii.pill),
                      ),
                      child: Text(
                        'Gợi ý cứu tủ hôm nay',
                        style: context.text.labelSmall?.copyWith(
                          letterSpacing: 0,
                          color: cs.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      fallback.dish.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${fallback.dish.totalTimeMin} phút · ${fallback.dish.nutritionPerServing.energyKcal.round()} kcal',
                      style: context.text.bodySmall?.copyWith(
                        color: sweep.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: Gap.sm),
          HomePressable(
            onTap: () => context.push(
              '${Routes.suggestions}/dish/${fallback.dish.id}',
              extra: fallback,
            ),
            builder: (context, pressed) => Container(
              height: 46,
              decoration: BoxDecoration(
                color: sweep.ctaWarm,
                borderRadius: Radii.brMd,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Xem cách nấu',
                    style: context.text.labelLarge?.copyWith(
                      color: sweep.onCtaWarm,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 6),
                  TrailingIconNudge(
                    pressed: pressed,
                    icon: AppIcons.arrowRight,
                    color: sweep.onCtaWarm,
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Gap.xs),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Chưa có món cho bữa này.',
              style: context.text.bodyMedium?.copyWith(
                color: sweep.textSecondary,
              ),
            ),
          ),
          TextButton(
            onPressed: () => context.push(Routes.mealPlan),
            child: const Text('Chọn món'),
          ),
        ],
      ),
    );
  }
}
