import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/app/theme/app_typography.dart';
import 'package:sweepfood/core/error/failure.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/utils/extensions/date_time_x.dart';
import 'package:sweepfood/core/widgets/app_bottom_sheet.dart';
import 'package:sweepfood/core/widgets/app_page_header.dart';
import 'package:sweepfood/core/widgets/async_value_widget.dart';
import 'package:sweepfood/core/widgets/loading_skeleton.dart';
import 'package:sweepfood/core/widgets/recipe_image.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/features/cooking/presentation/controllers/cooking_controller.dart';
import 'package:sweepfood/features/cooking/presentation/widgets/custom_usage_sheet.dart';
import 'package:sweepfood/features/cooking/presentation/widgets/post_cook_confirm_sheet.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_entry.dart';
import 'package:sweepfood/features/meal_plan/presentation/controllers/meal_clock.dart';
import 'package:sweepfood/features/meal_plan/presentation/controllers/meal_plan_controller.dart';
import 'package:sweepfood/features/meal_plan/presentation/controllers/meal_slot_times_controller.dart';
import 'package:sweepfood/features/meal_plan/presentation/widgets/dish_picker_sheet.dart';
import 'package:sweepfood/features/meal_plan/presentation/widgets/meal_plan_proposal_sheet.dart';
import 'package:sweepfood/features/meal_plan/presentation/widgets/shopping_plan_sheet.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/personalization_controller.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/safety_action_guard.dart';
import 'package:sweepfood/features/personalization/presentation/screens/meal_plan_quick_generate_sheet.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/safety_sync_banner.dart';
import 'package:sweepfood/features/settings/presentation/controllers/nutrition_profile_controller.dart';
import 'package:sweepfood/shared/domain/nutrition_profile.dart';
import 'package:sweepfood/shared/presentation/allergy_warning_banner.dart';

/// M-01 Thực đơn tuần — crisp light M3 header with 48dp week navigation,
/// 7-day strip, and grouped meal-slot cards (Sáng → Trưa → Tối → Bữa phụ).
class MealPlanScreen extends ConsumerStatefulWidget {
  const MealPlanScreen({super.key});

  @override
  ConsumerState<MealPlanScreen> createState() => _MealPlanScreenState();
}

class _MealPlanScreenState extends ConsumerState<MealPlanScreen> {
  final _pendingRemoval = <String>{};
  late int _selectedDayIndex;

  @override
  void initState() {
    super.initState();
    _selectedDayIndex =
        vietnamMealDate(ref.read(mealClockProvider)()).weekday - 1;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sweep = context.sweep;
    final cs = context.colors;
    final now = ref.watch(mealWindowProvider);
    final schedule = ref.watch(personalizationControllerProvider.select((p) => p.mealPlan));
    final dayLabels = [
      l10n.wdMon,
      l10n.wdTue,
      l10n.wdWed,
      l10n.wdThu,
      l10n.wdFri,
      l10n.wdSat,
      l10n.wdSun,
    ];
    final weekStart = ref.watch(mealPlanWeekStartProvider);
    final async = ref.watch(mealPlanControllerProvider).whenData((plan) {
      if (_pendingRemoval.isEmpty) return plan;
      return plan.copyWith(entries: [
        for (final entry in plan.entries)
          if (!_pendingRemoval.contains(entry.id)) entry,
      ]);
    });
    final slotTimes = ref.watch(mealSlotTimesProvider);
    final currentPlan = async.asData?.value;
    final hasMeals =
        currentPlan?.entries.any(
          (entry) => entry.status == MealPlanItemStatus.planned,
        ) ??
        false;
    final weekLabel =
        '${weekStart.ddMM} – '
        '${weekStart.add(const Duration(days: 6)).ddMM}';

    String? daySummarySubtitle;
    if (currentPlan != null && currentPlan.days.isNotEmpty) {
      final safeIdx = _selectedDayIndex.clamp(0, currentPlan.days.length - 1);
      final day = currentPlan.days[safeIdx];
      final planned = MealSlot.values
          .where((s) => currentPlan.countsForDay(day, s))
          .length;
      final visibleSlots = MealSlot.values.where((s) =>
          schedule.allows(day, s.wire) || currentPlan.countsForDay(day, s)).length;
      daySummarySubtitle = visibleSlots == 0 ? l10n.mealScheduleOff :
          '${dayLabels[safeIdx]}, ${day.ddMM} · $planned/$visibleSlots bữa';
    }

    return SurfaceSystemOverlay(
      child: Scaffold(
        backgroundColor: cs.surface,
        body: Column(
          children: [
            AppPageHeader(
              showBack: true,
              title: l10n.mealPlanTitle,
              actions: [
                AppHeaderIconButton(
                  icon: AppIcons.clock,
                  tooltip: Localizations.localeOf(context).languageCode == 'vi'
                      ? 'Cài đặt giờ ăn'
                      : 'Configure meal times',
                  onTap: () => _openMealTimesSheet(context),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Gap.lg,
                0,
                Gap.lg,
                Gap.sm,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      daySummarySubtitle ?? weekLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodySmall?.copyWith(
                        color: sweep.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: Gap.sm),
                  _WeekNavigatorCapsule(
                    weekLabel: weekLabel,
                    onPrevWeek: () {
                      AppHaptics.selection();
                      ref.read(mealPlanWeekStartProvider.notifier).previous();
                    },
                    onNextWeek: () {
                      AppHaptics.selection();
                      ref.read(mealPlanWeekStartProvider.notifier).next();
                    },
                  ),
                ],
              ),
            ),
            if (currentPlan != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Gap.lg,
                  0,
                  Gap.lg,
                  Gap.sm,
                ),
                child: _DayStrip(
                  days: currentPlan.days,
                  dayLabels: dayLabels,
                  selectedIndex: _selectedDayIndex.clamp(
                    0,
                    currentPlan.days.length - 1,
                  ),
                  plan: currentPlan,
                  onSelected: (idx) {
                    AppHaptics.selection();
                    setState(() => _selectedDayIndex = idx);
                  },
                ),
              ),
            Expanded(
              child: AsyncValueWidget<MealPlan>(
                value: async,
                loading: const MealPlanSkeleton(),
                onRetry: () => ref.invalidate(mealPlanForWeekProvider(weekStart)),
                data: (plan) {
                  final days = plan.days;
                  final safeIdx = _selectedDayIndex.clamp(0, days.length - 1);
                  final selectedDay = days[safeIdx];
                  final visibleSlots = MealSlot.values.where((slot) =>
                      schedule.allows(selectedDay, slot.wire) || plan.entries.any((entry) => entry.isAt(selectedDay, slot)));

                  return ListView(
                    padding: const EdgeInsets.fromLTRB(
                      Gap.lg,
                      Gap.xs,
                      Gap.lg,
                      Gap.xxl,
                    ),
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(bottom: Gap.sm),
                        child: Text(
                          l10n.mealNutritionBasis.replaceAll(
                            'khẩu phần nấu.',
                            'khẩu\u00A0phần\u00A0nấu.',
                          ),
                          style: context.text.labelSmall?.copyWith(
                            letterSpacing: 0,
                            color: sweep.textSecondary,
                          ),
                        ),
                      ),
                      for (final slot in visibleSlots) ...[
                        _MealSlotCard(
                          slot: slot,
                          past: mealSlotHasPassed(selectedDay, slot, now: now),
                          scheduledTime: slotTimes[slot],
                          entries: plan.entries
                              .where((e) => e.isAt(selectedDay, slot))
                              .toList(),
                          onEditTime: () => _pickMealSlotTime(
                            context,
                            slot,
                            slotTimes[slot],
                          ),
                          onAddDish: !schedule.allows(selectedDay, slot.wire) || mealSlotHasPassed(selectedDay, slot, now: now) ? null : () =>
                              _assign(context, ref, selectedDay, slot),
                          onOpenDish: _openDish,
                          onEntryActions: _entryActions,
                        ),
                        Gap.gapSm,
                      ],
                      Gap.gapXs,
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(
                            double.infinity,
                            kMinTapTarget,
                          ),
                          shape: const RoundedRectangleBorder(
                            borderRadius: Radii.brLg,
                          ),
                          side: BorderSide(color: sweep.hairline),
                        ),
                        onPressed: plan.id == null || MealSlot.values.every((slot) => mealSlotHasPassed(days.last, slot, now: now))
                            ? null
                            : () => _openSmartProposal(
                                context,
                                ref,
                                plan.id!,
                                plan.weekStart,
                              ),
                        icon: const Icon(AppIcons.sparkles, size: 18),
                        label: Text(l10n.mealPlanProposalButton),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
        bottomNavigationBar: async.hasValue
            ? DecoratedBox(
                decoration: BoxDecoration(
                  color: cs.surfaceContainerLowest,
                  border: Border(top: BorderSide(color: sweep.hairline)),
                ),
                child: SafeArea(
                  top: false,
                  minimum: const EdgeInsets.fromLTRB(
                    Gap.lg,
                    Gap.sm,
                    Gap.lg,
                    Gap.sm,
                  ),
                  child: SizedBox(
                    height: kMinTapTarget,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: sweep.ctaWarm,
                        foregroundColor: sweep.onCtaWarm,
                        elevation: 0,
                        shadowColor: Colors.transparent,
                        shape: const RoundedRectangleBorder(
                          borderRadius: Radii.brLg,
                        ),
                      ),
                      onPressed: hasMeals
                          ? () => _generateShoppingList(context, ref)
                          : null,
                      icon: const Icon(AppIcons.shopping, size: 18),
                      label: Text(l10n.mealPlanGenerateShopping),
                    ),
                  ),
                ),
              )
            : null,
      ),
    );
  }

  bool _locked(DateTime day, MealSlot slot) =>
      mealSlotHasPassed(day, slot, now: ref.read(mealClockProvider)());

  Future<void> _openDish(MealPlanEntry entry) async {
    if (entry.dishId.isEmpty) {
      await _entryActions(entry);
      return;
    }
    final servings = entry.servings.round();
    await context.push(Uri(path: '${Routes.suggestions}/dish/${entry.dishId}', queryParameters: {
      if (servings > 0) 'servings': '$servings',
      'mealPlanItemId': entry.id,
    }).toString());
  }

  Future<void> _entryActions(MealPlanEntry entry) async {
    if (_locked(entry.date, entry.slot)) return;
    final l10n = context.l10n;
    final planned = entry.status == MealPlanItemStatus.planned;
    final action = await showAppBottomSheet<String>(
      context,
      builder: (sheetCtx) => Consumer(builder: (context, ref, _) {
        final now = ref.watch(mealWindowProvider);
        final enabled = ref.watch(personalizationControllerProvider).mealPlan.allows(entry.date, entry.slot.wire);
        if (mealSlotHasPassed(entry.date, entry.slot, now: now)) return ListTile(title: Text(l10n.mealTimePassed));
        return SheetBody(
        title: entry.dishName ?? l10n.mealSlotChosen,
        child: Material(
          type: MaterialType.transparency,
          child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (planned) const AllergyWarningBanner(),
              if (entry.dishId.isNotEmpty)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(AppIcons.cook),
                  title: Text(l10n.homeRecipe),
                  onTap: () => Navigator.pop(sheetCtx, 'view'),
                ),
              if (planned) ...[
                if (entry.date.isSameDay(vietnamMealDate(now)))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(AppIcons.utensils),
                    title: Text(l10n.dishCookedThis),
                    onTap: () => Navigator.pop(sheetCtx, 'cook'),
                  ),
                if (enabled) ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(AppIcons.arrowLeftRight),
                  title: Text(l10n.mealReplaceDish),
                  onTap: () => Navigator.pop(sheetCtx, 'replace'),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(AppIcons.calendar),
                  title: Text(l10n.mealMove),
                  onTap: () => Navigator.pop(sheetCtx, 'move'),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(AppIcons.arrowRight),
                  title: Text(l10n.mealSkip),
                  onTap: () => Navigator.pop(sheetCtx, 'skip'),
                ),
              ],
              if (enabled && entry.status == MealPlanItemStatus.skipped)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(AppIcons.refresh),
                  title: Text(l10n.mealRestore),
                  onTap: () => Navigator.pop(sheetCtx, 'restore'),
                ),
              if (planned || entry.status == MealPlanItemStatus.skipped)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  textColor: Theme.of(sheetCtx).colorScheme.error,
                  iconColor: Theme.of(sheetCtx).colorScheme.error,
                  leading: const Icon(AppIcons.trash),
                  title: Text(l10n.mealRemove),
                  onTap: () => Navigator.pop(sheetCtx, 'remove'),
                ),
              if (entry.status == MealPlanItemStatus.completed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: Gap.md),
                  child: Text(
                    l10n.mealCompletedPreserved,
                    style: context.text.bodyMedium,
                  ),
                ),
            ],
          ),
        ),
        ),
      );
      }),
    );
    if (action == null || !mounted) return;
    final today = vietnamMealDate(ref.read(mealClockProvider)());
    if (_locked(entry.date, entry.slot)) {
      context.showSnack(l10n.mealTimePassed);
      return;
    }
    if (action == 'view') {
      await _openDish(entry);
      return;
    }
    if (!ref.read(safetyActionsAllowedProvider)) {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => const SafetySyncBanner(),
      );
      return;
    }
    try {
      final controller = ref.read(mealPlanControllerProvider.notifier);
      if (action == 'remove') {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: Text(l10n.mealRemoveConfirm(entry.dishName ?? l10n.mealSlotChosen)),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: Text(l10n.commonCancel),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialog, true),
                child: Text(l10n.commonDelete, style: TextStyle(color: Theme.of(dialog).colorScheme.error)),
              ),
            ],
          ),
        );
        if (!mounted || confirmed != true) return;
        if (_locked(entry.date, entry.slot)) {
          context.showSnack(l10n.mealTimePassed);
          return;
        }
        final messenger = ScaffoldMessenger.of(context);
        // Queue removals so each dish gets its own undo window.
        final bar = messenger.showSnackBar(SnackBar(
          content: Text(l10n.mealRemoved(entry.dishName ?? l10n.mealSlotChosen)),
          duration: const Duration(seconds: 5),
          persist: false,
          action: SnackBarAction(label: l10n.commonUndo, onPressed: () {}),
        ));
        setState(() => _pendingRemoval.add(entry.id));
        try {
          await ref.read(mealPlanControllerProvider.notifier).clear(
            entry.date,
            entry.slot,
            itemId: entry.id,
            undo: bar.closed.then((reason) => reason == SnackBarClosedReason.action),
          );
        } finally {
          if (mounted) setState(() => _pendingRemoval.remove(entry.id));
        }
      } else if (action == 'replace') {
        await _assign(context, ref, entry.date, entry.slot, itemId: entry.id);
      } else if (action == 'skip' || action == 'restore') {
        await controller.changeSchedule(
          entry,
          status: action == 'skip'
              ? MealPlanItemStatus.skipped
              : MealPlanItemStatus.planned,
        );
      } else if (action == 'move') {
        final week = MealPlan.weekStartOf(entry.date);
        final date = await showDatePicker(
          context: context,
          initialDate: entry.date,
          currentDate: today,
          firstDate: week.isBefore(today) ? today : week,
          lastDate: week.add(const Duration(days: 6)),
        );
        if (date == null || !mounted) return;
        final slot = await showAppBottomSheet<MealSlot>(
          context,
          builder: (sheetCtx) => Consumer(builder: (context, ref, _) {
            final now = ref.watch(mealWindowProvider);
            final schedule = ref.watch(personalizationControllerProvider).mealPlan;
            return SheetBody(
            title: l10n.mealMove,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final slot in MealSlot.values)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(slot.label(l10n)),
                    enabled: schedule.allows(date, slot.wire) && !mealSlotHasPassed(date, slot, now: now),
                    onTap: () => Navigator.pop(sheetCtx, slot),
                  ),
              ],
            ),
          );
          }),
        );
        if (slot != null && mounted) {
          if (_locked(entry.date, entry.slot) || _locked(date, slot)) {
            context.showSnack(l10n.mealTimePassed);
            return;
          }
          await controller.changeSchedule(entry, date: date, slot: slot);
        }
      } else if (action == 'cook') {
        final preview = await ref
            .read(cookingControllerProvider.notifier)
            .previewForItem(entry.id);
        if (!mounted) return;
        if (preview.hasMissingIngredients) {
          await CustomUsageSheet.show(
            context,
            preview: preview,
            dishName: entry.dishName ?? preview.recipeName,
          );
        } else {
          await PostCookConfirmSheet.show(
            context,
            preview: preview,
            dishName: entry.dishName ?? preview.recipeName,
          );
        }
      }
    } catch (_) {
      if (mounted) context.showSnack(action == 'remove' ? l10n.mealRemoveFailed : l10n.cookPreviewUnavailable);
    }
  }

  Future<void> _openSmartProposal(
    BuildContext context,
    WidgetRef ref,
    String planId,
    DateTime weekStart,
  ) async {
    if (!ref.read(safetyActionsAllowedProvider)) {
      context.showSnack(context.l10n.safetySyncPending);
      return;
    }
    final prefs = ref
        .read(sessionControllerProvider)
        .asData
        ?.value
        ?.user
        .rawPreferences;
    if (FoodSetupProgress.fromPreferences(prefs ?? const {}) !=
        FoodSetupProgress.complete) {
      final shouldGenerate = await context.push<bool>(
        Routes.settingsNutritionSetup,
      );
      if (shouldGenerate != true || !context.mounted) return;
      _showProposalSheet(context, ref, planId, weekStart);
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      builder: (_) => MealPlanQuickGenerateSheet(
        onGenerateNow: () =>
            _showProposalSheet(context, ref, planId, weekStart),
      ),
    );
  }

  void _showProposalSheet(
    BuildContext context,
    WidgetRef ref,
    String planId,
    DateTime weekStart,
  ) {
    if (!ref.read(safetyActionsAllowedProvider)) {
      context.showSnack(context.l10n.safetySyncPending);
      return;
    }
    final servings = ref
        .read(nutritionProfileControllerProvider)
        .profile
        .householdSize;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => MealPlanProposalSheet(
        planId: planId,
        weekStart: weekStart,
        servings: servings,
      ),
    );
  }

  Future<void> _pickMealSlotTime(
    BuildContext context,
    MealSlot slot,
    TimeOfDay? current,
  ) async {
    final fallback = switch (slot) {
      MealSlot.breakfast => const TimeOfDay(hour: 7, minute: 0),
      MealSlot.lunch => const TimeOfDay(hour: 12, minute: 0),
      MealSlot.dinner => const TimeOfDay(hour: 18, minute: 30),
      MealSlot.snack => const TimeOfDay(hour: 15, minute: 30),
    };
    final picked = await showTimePicker(
      context: context,
      initialTime: current ?? fallback,
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child ?? const SizedBox.shrink(),
      ),
    );
    if (picked == null || !mounted) return;
    AppHaptics.selection();
    await ref.read(mealSlotTimesProvider.notifier).setTime(slot, picked);
  }

  Future<void> _openMealTimesSheet(BuildContext context) async {
    await showAppBottomSheet<void>(
      context,
      builder: (_) => const _MealTimesConfigSheet(),
    );
  }

  Future<void> _assign(
    BuildContext context,
    WidgetRef ref,
    DateTime day,
    MealSlot slot, {
    String? itemId,
  }) async {
    if (_locked(day, slot)) return;
    if (!ref.read(safetyActionsAllowedProvider)) {
      context.showSnack(context.l10n.safetySyncPending);
      return;
    }
    if (!ref.read(personalizationControllerProvider).mealPlan.allows(day, slot.wire)) return;
    final picked = await DishPickerSheet.show(context, (day: day, slot: slot, replacingId: itemId));
    if (picked == null || !context.mounted) return;
    if (_locked(day, slot)) {
      context.showSnack(context.l10n.mealTimePassed);
      return;
    }
    try {
      await ref
          .read(mealPlanControllerProvider.notifier)
          .assign(
            date: day,
            slot: slot,
            dishId: picked.dishId,
            itemId: itemId,
            servings: picked.servings,
            dishName: picked.name,
            dishImageUrl: picked.imageUrl,
          );
    } on ConflictFailure catch (failure) {
      if (!context.mounted) return;
      final l10n = context.l10n;
      context.showSnack(switch (failure.message) {
        'Meal slot has already passed' => l10n.mealTimePassed,
        'Recipe no longer satisfies current profile or catalog' => l10n.mealPlanCatalogBlocked,
        final message when message.startsWith('Recipe ') => l10n.mealPlanProfileBlocked,
        _ => l10n.mealItemUnavailable,
      });
    } catch (_) {
      if (context.mounted) context.showSnack(context.l10n.safetySyncError);
    }
  }

  Future<void> _generateShoppingList(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final plan = ref.read(mealPlanControllerProvider).asData?.value;
    if (plan?.id == null) return;
    final updated = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ShoppingPlanSheet(plan: plan!),
    );
    if (updated == true && context.mounted) context.go(Routes.shopping);
  }
}

class _WeekNavigatorCapsule extends StatelessWidget {
  const _WeekNavigatorCapsule({
    required this.weekLabel,
    required this.onPrevWeek,
    required this.onNextWeek,
  });

  final String weekLabel;
  final VoidCallback onPrevWeek;
  final VoidCallback onNextWeek;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final sweep = context.sweep;
    return Material(
      color: cs.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.pill),
        side: BorderSide(color: sweep.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Tuần trước',
            constraints: const BoxConstraints(
              minWidth: kMinTapTarget,
              minHeight: kMinTapTarget,
            ),
            padding: EdgeInsets.zero,
            onPressed: onPrevWeek,
            icon: Icon(AppIcons.chevronLeft, size: 18, color: cs.onSurface),
          ),
          Text(
            weekLabel,
            style: AppTypography.tabular(
              context.text.labelSmall?.copyWith(
                letterSpacing: 0,
                color: cs.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Tuần sau',
            constraints: const BoxConstraints(
              minWidth: kMinTapTarget,
              minHeight: kMinTapTarget,
            ),
            padding: EdgeInsets.zero,
            onPressed: onNextWeek,
            icon: Icon(AppIcons.chevronRight, size: 18, color: cs.onSurface),
          ),
        ],
      ),
    );
  }
}

class _DayStrip extends ConsumerWidget {
  const _DayStrip({
    required this.days,
    required this.dayLabels,
    required this.selectedIndex,
    required this.plan,
    required this.onSelected,
  });

  final List<DateTime> days;
  final List<String> dayLabels;
  final int selectedIndex;
  final MealPlan plan;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sweep = context.sweep;
    final cs = context.colors;
    final now = vietnamMealDate(ref.watch(mealWindowProvider));

    return Row(
      children: [
        for (var i = 0; i < days.length; i++)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: i == days.length - 1 ? 0 : 5),
              child: Builder(
                builder: (context) {
                  final d = days[i];
                  final selected = i == selectedIndex;
                  final isToday = d.isSameDay(now);
                  final plannedCount = MealSlot.values
                      .where((s) => plan.countsForDay(d, s))
                      .length;

                  return InkWell(
                    borderRadius: Radii.brMd,
                    onTap: () => onSelected(i),
                    child: AnimatedContainer(
                      duration: AppMotion.resolve(context, context.motion.fast),
                      curve: AppMotion.resolveCurve(
                        context,
                        context.motion.enterCurve,
                      ),
                      padding: const EdgeInsets.symmetric(vertical: Gap.sm),
                      decoration: BoxDecoration(
                        color: selected
                            ? cs.primary
                            : cs.surfaceContainerLowest,
                        borderRadius: Radii.brMd,
                        border: Border.all(
                          color: selected
                              ? cs.primary
                              : isToday
                              ? cs.primary.withValues(alpha: 0.65)
                              : sweep.hairline,
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            dayLabels[i],
                            style: context.text.labelSmall?.copyWith(
                              letterSpacing: 0,
                              color: selected
                                  ? cs.onPrimary.withValues(alpha: 0.85)
                                  : sweep.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${d.day}',
                            style: AppTypography.tabular(
                              context.text.titleSmall?.copyWith(
                                color: selected ? cs.onPrimary : cs.onSurface,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(height: 5),
                          SizedBox(
                            height: 6,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (plannedCount == 0)
                                  Container(
                                    width: 4,
                                    height: 4,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color:
                                          (selected
                                                  ? cs.onPrimary
                                                  : sweep.textTertiary)
                                              .withValues(alpha: 0.35),
                                    ),
                                  )
                                else
                                  for (
                                    var dot = 0;
                                    dot < plannedCount.clamp(1, 3);
                                    dot++
                                  )
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 1,
                                      ),
                                      child: Container(
                                        width: 5,
                                        height: 5,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: selected
                                              ? cs.onPrimary
                                              : sweep.ctaWarm,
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
                },
              ),
            ),
          ),
      ],
    );
  }
}

class _MealSlotCard extends StatelessWidget {
  const _MealSlotCard({
    required this.slot,
    required this.past,
    required this.scheduledTime,
    required this.entries,
    required this.onEditTime,
    required this.onAddDish,
    required this.onOpenDish,
    required this.onEntryActions,
  });

  final MealSlot slot;
  final TimeOfDay? scheduledTime;
  final List<MealPlanEntry> entries;
  final VoidCallback onEditTime;
  final bool past;
  final VoidCallback? onAddDish;
  final ValueChanged<MealPlanEntry> onOpenDish;
  final ValueChanged<MealPlanEntry> onEntryActions;

  IconData _slotIcon(MealSlot slot) => switch (slot) {
    MealSlot.breakfast => AppIcons.sun,
    MealSlot.lunch => AppIcons.utensils,
    MealSlot.dinner => AppIcons.moon,
    MealSlot.snack => AppIcons.coffee,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sweep = context.sweep;
    final cs = context.colors;
    final filled = entries.isNotEmpty;
    final timeLabel = scheduledTime != null
        ? MealSlotTimesController.formatTime(scheduledTime!)
        : null;
    final isVi = Localizations.localeOf(context).languageCode == 'vi';

    return Material(
      color: cs.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: Radii.brLg,
        side: BorderSide(
          color: filled ? cs.primary.withValues(alpha: 0.28) : sweep.hairline,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Gap.md,
              Gap.xs,
              Gap.xs,
              Gap.xs,
            ),
            child: Row(
              children: [
                ExcludeSemantics(
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: filled ? cs.primaryContainer : sweep.subtleFill,
                      borderRadius: Radii.brSm,
                    ),
                    child: Icon(
                      _slotIcon(slot),
                      size: 15,
                      color: filled ? cs.primary : sweep.textTertiary,
                    ),
                  ),
                ),
                const SizedBox(width: Gap.sm),
                Expanded(
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: Gap.xs,
                    runSpacing: Gap.xxs,
                    children: [
                      Text(
                        slot.label(l10n),
                        style: context.text.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: filled ? cs.primary : sweep.textSecondary,
                        ),
                      ),
                      Semantics(
                        button: true,
                        label: isVi
                            ? 'Chỉnh giờ ${slot.label(l10n)}'
                            : 'Edit ${slot.label(l10n)} time',
                        child: InkWell(
                          onTap: past ? null : onEditTime,
                          borderRadius: BorderRadius.circular(Radii.pill),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: sweep.subtleFill,
                              borderRadius: BorderRadius.circular(Radii.pill),
                              border: Border.all(color: sweep.hairline),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  AppIcons.clock,
                                  size: 12,
                                  color: sweep.textSecondary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  timeLabel ?? (isVi ? 'Đặt giờ' : 'Set time'),
                                  style: context.text.labelSmall?.copyWith(
                                    letterSpacing: 0,
                                    color: sweep.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (past)
                  Text(l10n.mealTimePassed, style: context.text.labelSmall)
                else if (onAddDish != null) TextButton.icon(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(kMinTapTarget, 40),
                    padding: const EdgeInsets.symmetric(horizontal: Gap.sm),
                  ),
                  onPressed: onAddDish,
                  icon: const Icon(AppIcons.add, size: 16),
                  label: Text(filled ? 'Thêm món' : 'Chọn món'),
                ),
              ],
            ),
          ),
          if (!filled)
            InkWell(
              onTap: onAddDish,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  Gap.md,
                  0,
                  Gap.md,
                  Gap.md,
                ),
                child: Text(
                  l10n.mealPlanDayEmpty,
                  style: context.text.bodyMedium?.copyWith(
                    color: sweep.textTertiary,
                  ),
                ),
              ),
            )
          else
            for (var i = 0; i < entries.length; i++) ...[
              Divider(height: 1, color: sweep.hairline),
              InkWell(
                onTap: past ? null : () {
                  AppHaptics.selection();
                  onOpenDish(entries[i]);
                },
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Gap.md,
                    Gap.sm + 2,
                    Gap.xs,
                    Gap.sm + 2,
                  ),
                  child: Row(
                    children: [
                      if (entries[i].dishImageUrl != null) ...[
                        ClipRRect(
                          borderRadius: Radii.brMd,
                          child: SizedBox(
                            width: 48,
                            height: 48,
                            child: RecipeImage(
                              imageUrl: entries[i].dishImageUrl,
                              fit: BoxFit.cover,
                              iconSize: 20,
                            ),
                          ),
                        ),
                        const SizedBox(width: Gap.sm + 2),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              entries[i].dishName ?? l10n.mealSlotChosen,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${entries[i].servingsLabel(l10n)} · ${switch (entries[i].status) {
                                MealPlanItemStatus.planned => l10n.mealStatusPlanned,
                                MealPlanItemStatus.completed => l10n.mealStatusCompleted,
                                MealPlanItemStatus.skipped => l10n.mealStatusSkipped,
                              }}',
                              style: context.text.bodySmall?.copyWith(
                                color: sweep.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!past) IconButton(
                        tooltip: 'Tùy chọn bữa ăn',
                        constraints: const BoxConstraints(
                          minWidth: kMinTapTarget,
                          minHeight: kMinTapTarget,
                        ),
                        onPressed: () {
                          AppHaptics.selection();
                          onEntryActions(entries[i]);
                        },
                        icon: Icon(
                          AppIcons.moreVertical,
                          size: 18,
                          color: sweep.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
        ],
      ),
    );
  }
}

class _MealTimesConfigSheet extends ConsumerWidget {
  const _MealTimesConfigSheet();

  IconData _slotIcon(MealSlot slot) => switch (slot) {
    MealSlot.breakfast => AppIcons.sun,
    MealSlot.lunch => AppIcons.utensils,
    MealSlot.dinner => AppIcons.moon,
    MealSlot.snack => AppIcons.coffee,
  };

  TimeOfDay _fallbackFor(MealSlot slot) => switch (slot) {
    MealSlot.breakfast => const TimeOfDay(hour: 7, minute: 0),
    MealSlot.lunch => const TimeOfDay(hour: 12, minute: 0),
    MealSlot.dinner => const TimeOfDay(hour: 18, minute: 30),
    MealSlot.snack => const TimeOfDay(hour: 15, minute: 30),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final cs = context.colors;
    final sweep = context.sweep;
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final times = ref.watch(mealSlotTimesProvider);
    final controller = ref.read(mealSlotTimesProvider.notifier);

    return SheetBody(
      icon: AppIcons.clock,
      title: isVi ? 'Cài đặt giờ ăn' : 'Meal schedule times',
      subtitle: isVi
          ? 'Chạm từng bữa để chọn giờ ăn phù hợp thói quen của bạn'
          : 'Tap any meal to set your preferred time',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetGroupCard(
            padding: EdgeInsets.zero,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final slot in MealSlot.values) ...[
                  if (slot != MealSlot.values.first)
                    Divider(height: 1, color: sweep.hairline),
                  InkWell(
                    onTap: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: times[slot] ?? _fallbackFor(slot),
                        builder: (ctx, child) => MediaQuery(
                          data: MediaQuery.of(ctx).copyWith(
                            alwaysUse24HourFormat: true,
                          ),
                          child: child ?? const SizedBox.shrink(),
                        ),
                      );
                      if (picked == null) return;
                      AppHaptics.selection();
                      await controller.setTime(slot, picked);
                    },
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 56),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: Gap.md,
                          vertical: Gap.sm,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: cs.primaryContainer,
                                borderRadius: Radii.brSm,
                              ),
                              child: Icon(
                                _slotIcon(slot),
                                size: 17,
                                color: cs.primary,
                              ),
                            ),
                            const SizedBox(width: Gap.sm),
                            Expanded(
                              child: Text(
                                slot.label(l10n),
                                style: context.text.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: Gap.sm,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: sweep.subtleFill,
                                borderRadius: BorderRadius.circular(Radii.pill),
                                border: Border.all(color: sweep.hairline),
                              ),
                              child: Text(
                                times[slot] != null
                                    ? MealSlotTimesController.formatTime(
                                        times[slot]!,
                                      )
                                    : (isVi ? 'Chưa đặt' : 'Not set'),
                                style: context.text.labelMedium?.copyWith(
                                  color: times[slot] != null
                                      ? cs.primary
                                      : sweep.textTertiary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (slot == MealSlot.snack &&
                                times[slot] != null) ...[
                              const SizedBox(width: Gap.xxs),
                              IconButton(
                                tooltip: l10n.commonDelete,
                                icon: Icon(
                                  AppIcons.close,
                                  size: 16,
                                  color: sweep.textTertiary,
                                ),
                                onPressed: () {
                                  AppHaptics.selection();
                                  controller.setTime(slot, null);
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Gap.gapSm,
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () {
                AppHaptics.selection();
                controller.resetDefaults();
              },
              icon: const Icon(AppIcons.refresh, size: 16),
              label: Text(
                isVi ? 'Đặt lại mặc định' : 'Reset defaults',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
