import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/app/theme/home_theme.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/widgets/recipe_image.dart';
import 'package:sweepfood/features/dishes/domain/entities/dish.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_entry.dart';
import 'package:sweepfood/features/suggestions/domain/entities/dish_suggestion.dart';

/// Upcoming Meal Spotlight with interactive `Sáng · Trưa · Tối` sliding switcher,
/// auto-advance past `cooked` slots, and 1 primary CTA + 1 subtle link.
class UpcomingMealSpotlightCard extends StatefulWidget {
  const UpcomingMealSpotlightCard({
    required this.weeklyPlan,
    required this.suggestions,
    this.dishes = const {},
    this.readyPercentByPortion = const {},
    super.key,
  });

  final MealPlan? weeklyPlan;
  final List<DishSuggestion> suggestions;
  final Map<String, Dish> dishes;
  final Map<(String, int), int> readyPercentByPortion;

  @override
  State<UpcomingMealSpotlightCard> createState() =>
      _UpcomingMealSpotlightCardState();
}

class _UpcomingMealSpotlightCardState extends State<UpcomingMealSpotlightCard>
    with SingleTickerProviderStateMixin {
  static const _slots = [MealSlot.breakfast, MealSlot.lunch, MealSlot.dinner];
  late final _fade = AnimationController(vsync: this, value: 1);
  late List<MealPlanEntry?> _entries;
  late Map<String, DishSuggestion> _suggestions;
  late int _selected, _shown;
  int _direction = 1;
  bool _entering = true;
  final _images = <String, ImageProvider>{};
  int _pixels = 0;

  void _prepare() {
    final now = DateTime.now();
    _entries = List.filled(3, null);
    for (final e in widget.weeklyPlan?.entries ?? const <MealPlanEntry>[]) {
      if (!DateUtils.isSameDay(e.date, now) ||
          e.slot == MealSlot.snack ||
          e.status == MealPlanItemStatus.skipped) {
        continue;
      }
      final i = _slots.indexOf(e.slot);
      if (_entries[i] == null ||
          _entries[i]!.status == MealPlanItemStatus.completed) {
        _entries[i] = e;
      }
    }
    _suggestions = {for (final s in widget.suggestions) s.id: s};
  }

  int _nextSlot() {
    final hour = DateTime.now().hour;
    final start = hour < 10
        ? 0
        : hour < 14
        ? 1
        : 2;
    for (var i = start; i < 3; i++) {
      if (_entries[i]?.status == MealPlanItemStatus.planned) return i;
    }
    for (var i = start; i < 3; i++) {
      if (_entries[i] == null) return i;
    }
    return start;
  }

  @override
  void initState() {
    super.initState();
    _prepare();
    _selected = _shown = _nextSlot();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _warmImages();
  }

  @override
  void didUpdateWidget(UpcomingMealSpotlightCard old) {
    super.didUpdateWidget(old);
    if (old.weeklyPlan == widget.weeklyPlan &&
        identical(old.suggestions, widget.suggestions) &&
        identical(old.dishes, widget.dishes)) {
      return;
    }
    final wasCooked =
        _entries[_selected]?.status == MealPlanItemStatus.completed;
    _prepare();
    if (!wasCooked &&
        _entries[_selected]?.status == MealPlanItemStatus.completed) {
      _fade.stop();
      _fade.value = 1;
      _selected = _shown = _nextSlot();
    }
    _warmImages();
  }

  String? _url(MealPlanEntry? entry) =>
      entry?.dishImageUrl ?? widget.dishes[entry?.dishId]?.imageUrl;

  void _warmImages() {
    final pixels = (72 * MediaQuery.devicePixelRatioOf(context)).round();
    if (pixels != _pixels) {
      _pixels = pixels;
      _images.clear();
    }
    final urls = _entries
        .map(_url)
        .whereType<String>()
        .where((u) => u.isNotEmpty)
        .toSet();
    _images.removeWhere((key, _) => !urls.contains(key));
    for (final url in urls) {
      _images.putIfAbsent(url, () {
        final image = ResizeImage(NetworkImage(url), width: pixels);
        precacheImage(
          image,
          context,
          onError: (Object error, StackTrace? stack) {},
        );
        return image;
      });
    }
  }

  Future<void> _selectSlot(int next) async {
    if (next == _selected) return;
    AppHaptics.selection();
    final reduced = MediaQuery.disableAnimationsOf(context);
    setState(() {
      _direction = next > _shown ? 1 : -1;
      _selected = next;
      _entering = false;
      if (reduced) _shown = next;
    });
    if (reduced) {
      _fade.value = 1;
      return;
    }
    try {
      await _fade
          .animateTo(0, duration: const Duration(milliseconds: 75))
          .orCancel;
      setState(() {
        _shown = next;
        _entering = true;
      });
      await _fade
          .animateTo(
            1,
            duration: const Duration(milliseconds: 155),
            curve: Curves.easeOutCubic,
          )
          .orCancel;
    } on TickerCanceled {
      /* A newer tap or disposal owns the transition. */
    }
  }

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final sweep = context.sweep;
    final entry = _entries[_shown];
    final slot = _slots[_shown];
    final suggestion = _suggestions[entry?.dishId];
    final dish = widget.dishes[entry?.dishId] ?? suggestion?.dish;
    final cooked = entry?.status == MealPlanItemStatus.completed;
    final photo = _images[_url(entry)];
    final percent = entry == null || entry.servings != entry.servings.truncateToDouble()
        ? null : widget.readyPercentByPortion[(entry.dishId, entry.servings.toInt())];
    final meta = cooked ? context.l10n.homeMealCooked : [
      if (percent != null) context.l10n.homeMealStockPercent(percent),
      if (dish != null && dish.totalTimeMin > 0) '${dish.totalTimeMin} phút',
      if (entry != null)
        '${entry.servings % 1 == 0 ? entry.servings.toInt() : entry.servings} phần',
    ].join(' · ');

    return Container(
      padding: const EdgeInsets.all(Gap.md),
      decoration: context.homePanel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('Bữa ăn sắp tới', style: context.homeTitle)),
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
            height: 44,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: context.homeSubtle,
              borderRadius: BorderRadius.circular(Radii.pill),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final segWidth = constraints.maxWidth / 3;
                return Stack(
                  children: [
                    AnimatedSlide(
                      offset: Offset(_selected.toDouble(), 0),
                      duration: AppMotion.resolve(
                        context,
                        const Duration(milliseconds: 200),
                      ),
                      curve: Curves.easeOutCubic,
                      child: Container(
                        width: segWidth,
                        height: double.infinity,
                        decoration: BoxDecoration(
                          color: context.homeBrand,
                          borderRadius: BorderRadius.circular(Radii.pill),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        for (var i = 0; i < _slots.length; i++)
                          Expanded(
                            child: Semantics(
                              button: true,
                              selected: i == _selected,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => _selectSlot(i),
                                child: Center(
                                  child: Text(
                                    '${_entries[i]?.status == MealPlanItemStatus.completed ? '✓ ' : ''}${_slots[i].label(context.l10n)}',
                                    style: context.text.labelMedium?.copyWith(
                                      color: i == _selected
                                          ? cs.onPrimary
                                          : sweep.textSecondary,
                                      fontWeight: FontWeight.w700,
                                    ),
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
          IgnorePointer(
            ignoring: _shown != _selected,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final offset = Tween<Offset>(
                  begin: Offset(
                    (_entering ? 10 : -8) * _direction / constraints.maxWidth,
                    0,
                  ),
                  end: Offset.zero,
                ).animate(_fade);
                return SlideTransition(
                  position: offset,
                  child: FadeTransition(
                    opacity: _fade,
                    child: RepaintBoundary(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight:
                                  84 *
                                  MediaQuery.textScalerOf(context).scale(1),
                            ),
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: Radii.brMd,
                                  child: SizedBox.square(
                                    dimension: 72,
                                    child: photo == null
                                        ? const RecipeImage()
                                        : Image(
                                            image: photo,
                                            fit: BoxFit.cover,
                                            gaplessPlayback: true,
                                            errorBuilder: (_, __, ___) =>
                                                const RecipeImage(),
                                          ),
                                  ),
                                ),
                                Gap.gapSm,
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        entry?.dishName ??
                                            dish?.name ??
                                            (entry == null
                                                ? 'Bữa này chưa lên lịch'
                                                : 'Món đã chọn'),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: context.homeTitle?.copyWith(
                                          fontWeight: FontWeight.w600,
                                          height: 1.3,
                                        ),
                                      ),
                                      Text(
                                        entry == null
                                            ? 'Chọn món từ nguyên liệu trong kho'
                                            : meta,
                                        style: context.text.bodySmall?.copyWith(
                                          color: context.homeMeta,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Gap.gapSm,
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(44),
                              shape: const RoundedRectangleBorder(
                                borderRadius: Radii.brMd,
                              ),
                              backgroundColor: cooked || entry == null
                                  ? context.homeTonal
                                  : context.homeAction,
                              foregroundColor: cooked || entry == null
                                  ? context.homeBrand
                                  : sweep.onCtaWarm,
                            ),
                            onPressed: () => entry == null
                                ? context.push(Routes.mealPlan)
                                : context.push(
                                    '${Routes.suggestions}/dish/${entry.dishId}?servings=${entry.servings.toInt()}',
                                    extra: suggestion,
                                  ),
                            icon: Icon(
                              entry == null
                                  ? AppIcons.add
                                  : cooked
                                  ? AppIcons.check
                                  : AppIcons.arrowRight,
                              size: 17,
                            ),
                            label: Text(
                              entry == null
                                  ? 'Chọn món cho bữa ${slot.label(context.l10n).toLowerCase()}'
                                  : cooked
                                  ? 'Xem lại công thức'
                                  : 'Xem cách nấu',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
