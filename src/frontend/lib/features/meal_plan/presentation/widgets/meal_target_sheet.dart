import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/utils/extensions/date_time_x.dart';
import 'package:sweepfood/features/cooking/presentation/controllers/cooking_controller.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_entry.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_target.dart';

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
    final now = DateTime.now();
    _date = DateTime(now.year, now.month, now.day);
    _slot = now.hour < 10
        ? MealSlot.breakfast
        : now.hour < 15
        ? MealSlot.lunch
        : MealSlot.dinner;
    _load();
  }

  void _load() {
    _choice = null;
    _plan = ref.read(cookingControllerProvider.notifier).planForDate(_date);
  }

  Future<void> _pickDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final date = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: today.subtract(const Duration(days: 7)),
      lastDate: widget.planning ? today.add(const Duration(days: 90)) : today,
    );
    if (date != null && mounted) {
      setState(() {
        _date = date;
        _load();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        16,
        24,
        24 +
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
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(l10n.mealDestinationHint),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _pickDate,
              icon: const Icon(AppIcons.calendar),
              label: Text(_date.ddMM),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final slot in MealSlot.values)
                  ChoiceChip(
                    label: Text(slot.label(l10n)),
                    selected: slot == _slot,
                    onSelected: (_) => setState(() {
                      _slot = slot;
                      _choice = null;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 16),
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
                final choice =
                    _choice ??
                    (reusable == null ? 'add' : 'reuse:${reusable.id}');
                final options = <({String id, String label})>[
                  if (reusable != null)
                    (
                      id: 'reuse:${reusable.id}',
                      label: l10n.mealUsePlannedDish,
                    ),
                  (id: 'add', label: l10n.mealAddDish),
                  for (final entry in entries.where(
                    (entry) => entry.status == MealPlanItemStatus.planned,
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
                      onPressed: () => Navigator.of(context).pop(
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
                      ),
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
