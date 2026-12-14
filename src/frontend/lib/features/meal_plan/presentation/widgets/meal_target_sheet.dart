import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/utils/extensions/date_time_x.dart';
import 'package:sweepfood/features/cooking/presentation/controllers/cooking_controller.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_entry.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_target.dart';
import 'package:sweepfood/features/meal_plan/presentation/controllers/meal_slot_times_controller.dart';

import 'package:sweepfood/features/meal_plan/presentation/controllers/meal_clock.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/personalization_controller.dart';

/// Choosing a destination does not assign a recipe or deduct inventory.
class MealTargetSheet extends ConsumerStatefulWidget {
  const MealTargetSheet({
    required this.dishId,
    required this.servings,
    this.planning = false,
    super.key,
  });
  final String dishId;
  final double servings;
  final bool planning;

  static Future<MealTarget?> show(
    BuildContext context, {
    required String dishId,
    required double servings,
    bool planning = false,
  }) => showModalBottomSheet<MealTarget>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) =>
        MealTargetSheet(dishId: dishId, servings: servings, planning: planning),
  );

  @override
  ConsumerState<MealTargetSheet> createState() => _MealTargetSheetState();
}

class _MealTargetSheetState extends ConsumerState<MealTargetSheet> {
  late DateTime _date;
  late MealSlot _slot;
  late Future<MealPlan> _plan;
  String? _choice;

  @override
  void initState() {
    super.initState();
    final now = ref.read(mealClockProvider)();
    _date = vietnamMealDate(now);
    _slot = _firstSlot(now);
    _load();
  }

  MealSlot _firstSlot(DateTime now) {
    final profile = ref.read(personalizationControllerProvider).mealPlan;
    return MealSlot.values.firstWhere((slot) => !mealSlotHasPassed(_date, slot, now: now) &&
        profile.allows(_date, slot.wire), orElse: () => MealSlot.dinner);
  }

  void _load() {
    _choice = null;
    _plan = ref.read(cookingControllerProvider.notifier).planForDate(_date);
  }

  Future<void> _pickDate() async {
    final today = vietnamMealDate(ref.read(mealClockProvider)());
    final date = await showDatePicker(
      context: context,
      currentDate: today,
      initialDate: _date.isBefore(today) ? today : _date,
      firstDate: today,
      lastDate: widget.planning ? today.add(const Duration(days: 90)) : today,
    );
    if (date != null && mounted) {
      setState(() {
        _date = date;
        final now = ref.read(mealClockProvider)();
        if (mealSlotHasPassed(date, _slot, now: now) ||
            !ref.read(personalizationControllerProvider).mealPlan.allows(date, _slot.wire)) {
          // Midnight may have passed while the calendar was open.
          _date = date.isBefore(vietnamMealDate(now))
              ? vietnamMealDate(now)
              : date;
          _slot = _firstSlot(now);
        }
        _load();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final now = ref.watch(mealWindowProvider);
    final locked = mealSlotHasPassed(_date, _slot, now: now);
    final profile = ref.watch(personalizationControllerProvider).mealPlan;
    final enabled = profile.allows(_date, _slot.wire);
    final cs = context.colors;
    final sweep = context.sweep;
    final slotTimes = ref.watch(mealSlotTimesProvider);

    IconData iconFor(MealSlot slot) => switch (slot) {
      MealSlot.breakfast => AppIcons.sun,
      MealSlot.lunch => AppIcons.utensils,
      MealSlot.dinner => AppIcons.moon,
      MealSlot.snack => AppIcons.coffee,
    };

    Widget buildSlotTile(MealSlot slot) {
      final disabled = mealSlotHasPassed(_date, slot, now: now) ||
          (widget.planning && !profile.allows(_date, slot.wire));
      final selected = slot == _slot;
      final time = slotTimes[slot];
      final timeText =
          time != null ? MealSlotTimesController.formatTime(time) : null;
      return Expanded(
        child: Material(
          color: selected ? cs.primaryContainer : cs.surfaceContainerLowest,
          shape: RoundedRectangleBorder(
            borderRadius: Radii.brMd,
            side: BorderSide(
              color: selected ? cs.primary : sweep.hairline,
              width: selected ? 1.5 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: disabled ? null : () {
              AppHaptics.selection();
              setState(() {
                _slot = slot;
                _choice = null;
              });
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: Gap.sm,
                  vertical: Gap.xs + 2,
                ),
                child: Row(
                  children: [
                    Icon(
                      selected ? AppIcons.check : iconFor(slot),
                      size: 16,
                      color: disabled ? cs.onSurface.withValues(alpha: 0.38) : selected ? cs.primary : sweep.textSecondary,
                    ),
                    const SizedBox(width: Gap.xs),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            slot.label(l10n),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.labelLarge?.copyWith(
                              color: selected
                                  ? cs.onPrimaryContainer
                                  : cs.onSurface,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                            ),
                          ),
                          if (timeText != null)
                            Text(
                              timeText,
                              style: context.text.labelSmall?.copyWith(
                                letterSpacing: 0,
                                fontSize: 11,
                                color: selected
                                    ? cs.primary
                                    : sweep.textTertiary,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    const slots = MealSlot.values;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        Gap.lg,
        Gap.md,
        Gap.lg,
        Gap.lg +
            MediaQuery.viewInsetsOf(context).bottom +
            MediaQuery.paddingOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.mealChooseDestination,
              style: context.text.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.mealDestinationHint,
              style: context.text.bodySmall?.copyWith(
                color: sweep.textSecondary,
              ),
            ),
            const SizedBox(height: Gap.md),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(44),
                side: BorderSide(color: cs.primary.withValues(alpha: 0.45)),
                shape: const RoundedRectangleBorder(borderRadius: Radii.brMd),
              ),
              onPressed: widget.planning || _date.isBefore(vietnamMealDate(now)) ? _pickDate : null,
              icon: const Icon(AppIcons.calendar, size: 18),
              label: Text(
                _date.ddMM,
                style: context.text.titleSmall?.copyWith(
                  color: cs.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: Gap.sm),
            Row(
              children: [
                buildSlotTile(slots[0]),
                const SizedBox(width: Gap.xs),
                buildSlotTile(slots[1]),
              ],
            ),
            const SizedBox(height: Gap.xs),
            Row(
              children: [
                buildSlotTile(slots[2]),
                const SizedBox(width: Gap.xs),
                buildSlotTile(slots[3]),
              ],
            ),
            const SizedBox(height: Gap.md),
            if (locked)
              Text(l10n.mealTimePassed)
            else if (!enabled && widget.planning)
              Text(l10n.mealScheduleOff)
            else
              FutureBuilder<MealPlan>(
                future: _plan,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Column(
                      children: [
                        Text(l10n.cookPreviewUnavailable),
                        TextButton(
                          onPressed: () => setState(_load),
                          child: Text(l10n.commonRetry),
                        ),
                      ],
                    );
                  }
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final entries = snapshot.data!.entriesAt(_date, _slot);
                  final reusable = entries
                      .where(
                        (entry) =>
                            entry.status == MealPlanItemStatus.planned &&
                            entry.dishId == widget.dishId &&
                            entry.servings == widget.servings,
                      )
                      .firstOrNull;
                  if (!enabled && reusable == null) return Text(l10n.mealScheduleOff);
                  final choice =
                      (enabled ? _choice : null) ??
                      (reusable == null ? 'add' : 'reuse:${reusable.id}');
                  final options = <({String id, String label})>[
                    if (reusable != null)
                      (
                        id: 'reuse:${reusable.id}',
                        label: l10n.mealUsePlannedDish,
                      ),
                    if (enabled) (id: 'add', label: l10n.mealAddDish),
                    for (final entry in entries.where(
                      (entry) => enabled && entry.status == MealPlanItemStatus.planned,
                    ))
                      (
                        id: 'replace:${entry.id}',
                        label:
                            '${l10n.mealReplaceDish}: ${entry.dishName ?? entry.dishId} · ${entry.servings % 1 == 0 ? entry.servings.toInt() : entry.servings} ${l10n.mealPortions} · #${entries.indexOf(entry) + 1}',
                      ),
                  ];
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (entries.any(
                        (entry) => entry.status == MealPlanItemStatus.completed,
                      ))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(l10n.mealCompletedPreserved),
                        ),
                      RadioGroup<String>(
                        groupValue: choice,
                        onChanged: (value) => setState(() => _choice = value),
                        child: Column(
                          children: [
                            for (final option in options)
                              RadioListTile<String>(
                                value: option.id,
                                title: Text(option.label),
                                contentPadding: EdgeInsets.zero,
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () {
                          if (mealSlotHasPassed(
                            _date,
                            _slot,
                            now: ref.read(mealClockProvider)(),
                          )) {
                            ref.invalidate(mealWindowProvider);
                            return;
                          }
                          Navigator.of(context).pop(
                            MealTarget(
                              date: _date,
                              slot: _slot,
                              reuseItemId: choice.startsWith('reuse:')
                                  ? choice.substring(6)
                                  : null,
                              replaceItemId: choice.startsWith('replace:')
                                  ? choice.substring(8)
                                  : null,
                            ),
                          );
                        },
                        child: Text(l10n.commonContinue),
                      ),
                    ],
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}
