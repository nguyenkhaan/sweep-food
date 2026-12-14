import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/app/theme/app_typography.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/safety_sync_controller.dart';
import 'package:sweepfood/shared/domain/nutrition_profile.dart';

class FoodProfileRow extends StatelessWidget {
  const FoodProfileRow({
    required this.icon,
    required this.label,
    required this.empty,
    required this.onTap,
    this.chips = const [],
    this.limit,
    this.warning = false,
    super.key,
  });
  final IconData icon;
  final String label, empty;
  final List<String> chips;
  final int? limit;
  final bool warning;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final shown = limit ?? chips.length;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        child: Row(
          children: [
            Icon(icon, size: 20, color: context.sweep.textSecondary),
            Gap.gapSm,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: context.text.titleSmall),
                  Gap.gapXs,
                  if (chips.isEmpty)
                    Text(
                      empty,
                      style: AppTypography.tabular(
                        context.text.bodyMedium?.copyWith(
                          color: context.sweep.textSecondary,
                        ),
                      ),
                    )
                  else
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final name in [
                          ...chips.take(shown),
                          if (chips.length > shown) '+${chips.length - shown}',
                        ])
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: warning
                                  ? context.sweep.soon.bg
                                  : context.sweep.subtleFill,
                              borderRadius: BorderRadius.circular(Radii.pill),
                              border: warning
                                  ? Border.all(color: context.sweep.hairline)
                                  : null,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              child: Text(
                                name,
                                style: context.text.labelMedium?.copyWith(
                                  color: warning
                                      ? context.sweep.soon.fg
                                      : context.colors.onSurface,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
            Gap.gapSm,
            Icon(
              AppIcons.chevronRight,
              size: 16,
              color: context.sweep.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

class DefaultServingsControl extends ConsumerStatefulWidget {
  const DefaultServingsControl({
    required this.value,
    this.plain = false,
    super.key,
  });
  final bool plain;
  final int value;
  @override
  ConsumerState<DefaultServingsControl> createState() => _ServingsState();
}

class _ServingsState extends ConsumerState<DefaultServingsControl> {
  bool busy = false;
  int? _optimisticValue;

  @override
  void didUpdateWidget(covariant DefaultServingsControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value && _optimisticValue == widget.value) {
      _optimisticValue = null;
    }
  }

  Future<void> change(int next) async {
    if (busy) return;
    final sync = ref.read(safetySyncControllerProvider.notifier);
    final base = sync.captureBase();
    if (base == null) return;
    HapticFeedback.selectionClick();
    setState(() {
      busy = true;
      _optimisticValue = next;
    });
    try {
      final saved = await sync.submit(base, {'household_size': next});
      if (!mounted) return;
      if (!saved) {
        setState(() => _optimisticValue = null);
        context.showSnack(context.l10n.safetySyncPending);
      } else {
        setState(() => _optimisticValue = null);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _optimisticValue = null);
        context.showSnack(context.l10n.safetySyncError);
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final value = _optimisticValue ?? widget.value;
    final enabled =
        !busy &&
        ref.watch(safetySyncControllerProvider).asData?.value ==
            SafetySyncStatus.clear;
    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: Gap.xs,
        horizontal: widget.plain ? 0 : Gap.md,
      ),
      child: Row(
        children: [
          if (!widget.plain) ...[
            Icon(AppIcons.users, size: 20, color: context.sweep.textSecondary),
            Gap.gapSm,
          ],
          Expanded(
            child: Text(
              context.l10n.nutritionKitchenPrefs,
              style: context.text.titleSmall,
            ),
          ),
          Gap.gapXs,
          DecoratedBox(
            decoration: BoxDecoration(
              color: context.colors.surfaceContainerLowest,
              borderRadius: Radii.brMd,
              border: Border.all(color: context.sweep.hairline),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: context.l10n.foodDecreaseServings,
                  icon: const Icon(AppIcons.minus, size: 16),
                  onPressed:
                      enabled && value > NutritionProfile.minHouseholdSize
                      ? () => change(value - 1)
                      : null,
                ),
                Text(
                  context.l10n.nutritionProfileHouseholdValue(value),
                  style: AppTypography.tabular(context.text.labelLarge),
                ),
                IconButton(
                  tooltip: context.l10n.foodIncreaseServings,
                  icon: const Icon(AppIcons.add, size: 16),
                  onPressed:
                      enabled && value < NutritionProfile.maxHouseholdSize
                      ? () => change(value + 1)
                      : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
