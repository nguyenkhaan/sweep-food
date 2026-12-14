import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/utils/extensions/date_time_x.dart';
import 'package:sweepfood/core/utils/formatters/quantity_format.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_entry.dart';
import 'package:sweepfood/features/meal_plan/presentation/controllers/meal_clock.dart';
import 'package:sweepfood/features/shopping_list/data/repositories/shopping_list_repository_impl.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_plan_preview.dart';
import 'package:sweepfood/features/shopping_list/presentation/controllers/shopping_list_controller.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';

class ShoppingPlanSheet extends ConsumerStatefulWidget {
  const ShoppingPlanSheet({required this.plan, super.key});
  final MealPlan plan;

  @override
  ConsumerState<ShoppingPlanSheet> createState() => _ShoppingPlanSheetState();
}

class _ShoppingPlanSheetState extends ConsumerState<ShoppingPlanSheet> {
  late final List<ShoppingMealSelection> meals;
  late Set<int> selected;
  List<ShoppingPreviewLine>? preview;
  String? error;
  bool busy = false;
  final scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    final now = ref.read(mealClockProvider)();
    meals = [
      for (final day in widget.plan.days)
        for (final slot in MealSlot.values)
          if (!mealSlotHasPassed(day, slot, now: now) && widget.plan.entries.any(
            (e) => e.status == MealPlanItemStatus.planned && e.isAt(day, slot),
          ))
            ShoppingMealSelection(day, slot),
    ];
    selected = {for (var i = 0; i < meals.length; i++) i};
  }

  @override
  void dispose() {
    scrollController.dispose();
    super.dispose();
  }

  List<ShoppingMealSelection>? get scope => selected.length == meals.length
      ? null
      : [for (final index in selected) meals[index]];

  void changeSelection(void Function() change) => setState(() {
    change();
    preview = null;
    error = null;
  });

  Future<void> loadPreview() async {
    setState(() {
      busy = true;
      error = null;
    });
    final result = await ref
        .read(shoppingListRepositoryProvider)
        .preview(mealPlanId: widget.plan.id!, scope: scope);
    if (!mounted) return;
    result.fold(
      (failure) => setState(() {
        error = failure.localizedMessage(context.l10n);
        busy = false;
      }),
      (lines) {
        setState(() {
          preview = lines;
          busy = false;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && scrollController.hasClients) {
            scrollController.animateTo(
              0,
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
            );
          }
        });
      },
    );
  }

  Future<void> confirm() async {
    setState(() {
      busy = true;
      error = null;
    });
    final result = await ref
        .read(shoppingListControllerProvider.notifier)
        .generateFromWeek(widget.plan.id!, scope: scope, updateScope: true);
    if (!mounted) return;
    result.fold(
      (failure) => setState(() {
        error = failure.localizedMessage(context.l10n);
        busy = false;
      }),
      (_) => Navigator.of(context).pop(true),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final days = [
      l.wdMon,
      l.wdTue,
      l.wdWed,
      l.wdThu,
      l.wdFri,
      l.wdSat,
      l.wdSun,
    ];
    return SafeArea(
      child: FractionallySizedBox(
        heightFactor: .9,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l.shoppingScopeTitle,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(l.shoppingScopeHint),
                  Expanded(
                    child: ListView(
                      controller: scrollController,
                      children: [
                        if (preview != null) ...[
                          const SizedBox(height: 16),
                          Text(
                            l.shoppingPreviewButton,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          if (preview!.isEmpty) Text(l.shoppingPreviewEmpty),
                          for (final line in preview!)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(line.name),
                              subtitle: Text(
                                '${l.shoppingPreviewRequired}: ${formatQuantity(line.requiredQuantity, MeasurementUnit.fromWire(line.unit))} · '
                                '${l.shoppingPreviewStock}: ${formatQuantity(line.availableQuantity, MeasurementUnit.fromWire(line.unit))}\n'
                                '${l.shoppingPreviewCart}: ${formatQuantity(line.coveredByCart, MeasurementUnit.fromWire(line.unit))} · '
                                '${l.shoppingPreviewMissing}: ${formatQuantity(line.missingQuantity, MeasurementUnit.fromWire(line.unit))}',
                              ),
                            ),
                          const Divider(height: 32),
                        ],
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(l.shoppingScopeAll),
                          value: selected.length == meals.length,
                          onChanged: busy
                              ? null
                              : (v) => changeSelection(() {
                                  selected = v == true
                                      ? {
                                          for (var i = 0; i < meals.length; i++)
                                            i,
                                        }
                                      : {};
                                }),
                        ),
                        for (final day in widget.plan.days)
                          if (meals.any((m) => m.date.isSameDay(day))) ...[
                            CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                '${days[day.weekday - 1]}, ${day.ddMM}',
                              ),
                              value: meals
                                  .asMap()
                                  .entries
                                  .where((e) => e.value.date.isSameDay(day))
                                  .every((e) => selected.contains(e.key)),
                              onChanged: busy
                                  ? null
                                  : (value) => changeSelection(() {
                                      final indices = meals
                                          .asMap()
                                          .entries
                                          .where(
                                            (e) => e.value.date.isSameDay(day),
                                          )
                                          .map((e) => e.key);
                                      if (value == true) {
                                        selected.addAll(indices);
                                      } else {
                                        selected.removeAll(indices);
                                      }
                                    }),
                            ),
                            Wrap(
                              spacing: 8,
                              children: [
                                for (final entry in meals.asMap().entries.where(
                                  (e) => e.value.date.isSameDay(day),
                                ))
                                  FilterChip(
                                    label: Text(entry.value.slot.label(l)),
                                    selected: selected.contains(entry.key),
                                    selectedColor: Theme.of(
                                      context,
                                    ).colorScheme.primary,
                                    checkmarkColor: Theme.of(
                                      context,
                                    ).colorScheme.onPrimary,
                                    labelStyle: TextStyle(
                                      color: selected.contains(entry.key)
                                          ? Theme.of(
                                              context,
                                            ).colorScheme.onPrimary
                                          : Theme.of(
                                              context,
                                            ).colorScheme.onSurface,
                                    ),
                                    onSelected: busy
                                        ? null
                                        : (value) => changeSelection(() {
                                            if (value) {
                                              selected.add(entry.key);
                                            } else {
                                              selected.remove(entry.key);
                                            }
                                          }),
                                  ),
                              ],
                            ),
                          ],
                        const SizedBox(height: 16),
                        Text(l.shoppingScopePreserve),
                        if (selected.isEmpty) ...[
                          const SizedBox(height: 8),
                          Text(meals.isEmpty ? l.shoppingPreviewEmpty : l.shoppingSelectMeal),
                        ],
                      ],
                    ),
                  ),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  FilledButton(
                    onPressed: busy || selected.isEmpty
                        ? null
                        : preview == null
                        ? loadPreview
                        : confirm,
                    child: busy
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(
                            preview == null
                                ? l.shoppingPreviewButton
                                : l.shoppingConfirmButton,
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
}
