import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/widgets/async_value_widget.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_proposal.dart';
import 'package:sweepfood/features/meal_plan/presentation/controllers/meal_clock.dart';
import 'package:sweepfood/features/meal_plan/presentation/controllers/meal_plan_proposal_controller.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/safety_action_guard.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/safety_sync_banner.dart';
import 'package:sweepfood/shared/presentation/allergy_warning_banner.dart';
import 'package:sweepfood/shared/presentation/safety_diagnostic_view.dart';

class MealPlanProposalSheet extends ConsumerStatefulWidget {
  const MealPlanProposalSheet({
    required this.planId,
    required this.weekStart,
    required this.servings,
    super.key,
  });

  final String planId;
  final DateTime weekStart;
  final int servings;

  @override
  ConsumerState<MealPlanProposalSheet> createState() =>
      _MealPlanProposalSheetState();
}

class _MealPlanProposalSheetState extends ConsumerState<MealPlanProposalSheet> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted)
        ref
            .read(mealPlanProposalControllerProvider.notifier)
            .generate(widget.weekStart, widget.servings);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final proposal = ref.watch(mealPlanProposalControllerProvider);
    final allowed = ref.watch(safetyActionsAllowedProvider);
    final now = ref.watch(mealWindowProvider);
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.8,
        child: Padding(
          padding: const EdgeInsets.all(Gap.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.mealPlanProposalTitle, style: context.text.titleLarge),
              const SizedBox(height: Gap.sm),
              Text(l10n.mealPlanProposalReview),
              Text(l10n.mealNutritionBasis),
              if (allowed &&
                  !proposal.isLoading &&
                  (proposal.asData?.value?.warnings.isNotEmpty ?? false))
                AllergyWarningBanner(
                  warnings: proposal.asData?.value?.warnings ?? const [],
                ),
              const SizedBox(height: Gap.sm),
              Expanded(
                child: !allowed
                    ? const SafetySyncBanner()
                    : AsyncValueWidget<MealPlanProposal?>(
                        value: proposal.isLoading
                            ? const AsyncLoading()
                            : proposal,
                        onRetry: () => ref
                            .read(mealPlanProposalControllerProvider.notifier)
                            .generate(widget.weekStart, widget.servings),
                        data: (value) {
                          if (value == null) {
                            return Center(
                              child: TextButton(
                                onPressed: () => ref
                                    .read(
                                      mealPlanProposalControllerProvider
                                          .notifier,
                                    )
                                    .generate(
                                      widget.weekStart,
                                      widget.servings,
                                    ),
                                child: Text(l10n.safetySyncRetry),
                              ),
                            );
                          }
                          if (value.warnings.contains('ALL_MEAL_SLOTS_PASSED')) {
                            return Text(l10n.mealSlotsAllPassed);
                          }
                          if (value.warnings.contains('NO_EMPTY_MEAL_SLOTS')) {
                            return Text(l10n.mealAlreadyPlanned);
                          }
                          if (!value.canConfirm) {
                            if (value.safetyDiagnostic != null) {
                              return SingleChildScrollView(
                                child: SafetyDiagnosticView(
                                  diagnostic: value.safetyDiagnostic!,
                                ),
                              );
                            }
                            return Text(
                              value.warnings.contains(
                                    'NO_ACCOUNTABLE_SAFE_RECIPES',
                                  )
                                  ? l10n.mealPlanNoAccountableRecipes
                                  : value.status == 'NO_DATES'
                                  ? l10n.mealPlanNoDates
                                  : value.status == 'INFEASIBLE'
                                  ? l10n.mealPlanProposalInfeasible
                                  : l10n.mealPlanProposalUnknown,
                            );
                          }
                          if (value.hasElapsedMeal(now)) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(l10n.mealProposalExpired),
                                TextButton(
                                  onPressed: () => ref
                                      .read(mealPlanProposalControllerProvider.notifier)
                                      .generate(widget.weekStart, widget.servings),
                                  child: Text(l10n.mealPlanProposalButton),
                                ),
                              ],
                            );
                          }
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (value.warnings.contains(
                                'PARTIAL_NUTRITION_DATA',
                              ))
                                Text(l10n.mealPlanPartialNutrition),
                              if (value.warnings.isNotEmpty)
                                Text(l10n.mealPlanProposalWarnings),
                              Expanded(
                                child: ListView.builder(
                                  itemCount: value.items.length,
                                  itemBuilder: (context, index) {
                                    final item = value.items[index];
                                    return ListTile(
                                      title: Text(item.recipeName),
                                      subtitle: Text(
                                        '${item.date.day}/${item.date.month} · ${item.slot.label(l10n)}',
                                      ),
                                    );
                                  },
                                ),
                              ),
                              FilledButton(
                                onPressed: () async {
                                  final saved = await ref
                                      .read(
                                        mealPlanProposalControllerProvider
                                            .notifier,
                                      )
                                      .confirm(widget.planId);
                                  if (saved && context.mounted)
                                    Navigator.of(context).pop();
                                },
                                child: Text(l10n.mealPlanProposalConfirm),
                              ),
                            ],
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
