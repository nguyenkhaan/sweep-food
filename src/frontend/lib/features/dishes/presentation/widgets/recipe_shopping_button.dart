import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/cart_target.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';
import 'package:sweepfood/features/dishes/domain/entities/recipe_availability.dart';
import 'package:sweepfood/features/shopping_list/presentation/controllers/shopping_list_controller.dart';

class RecipeShoppingButton extends ConsumerStatefulWidget {
  const RecipeShoppingButton({required this.missing, super.key});

  final List<RecipeAvailabilityItem> missing;

  @override
  ConsumerState<RecipeShoppingButton> createState() =>
      _RecipeShoppingButtonState();
}

class _RecipeShoppingButtonState extends ConsumerState<RecipeShoppingButton> {
  bool _saving = false;
  bool _failed = false;

  Future<void> _add(List<CartTarget> targets) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      await ref
          .read(shoppingListControllerProvider.notifier)
          .coverTargets(targets);
    } catch (_) {
      _failed = true;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(shoppingListControllerProvider);
    final targets = CartTarget.totals(
      widget.missing.map(
        (i) => CartTarget(
          i.name,
          i.missingQuantity!,
          MeasurementUnit.fromWire(i.unit),
        ),
      ),
    );
    final basket = CartTarget.totals([
      for (final i in cart.asData?.value?.toBuy ?? [])
        CartTarget(i.name, i.quantity, i.unit),
    ]);
    final pending = targets.values
        .where((t) => t.quantity - (basket[t.key]?.quantity ?? 0) > 1e-9)
        .length;
    final partial = targets.keys.any(basket.containsKey);
    final failed = _failed || cart.hasError;
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (failed || (!cart.isLoading && partial))
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.xs),
            child: Semantics(
              liveRegion: true,
              child: Text(
                failed
                    ? l10n.cartCheckFailed
                    : pending == 0
                    ? l10n.cartCovered
                    : l10n.cartPartial,
                textAlign: TextAlign.center,
                style: context.text.bodySmall?.copyWith(
                  color: failed
                      ? context.colors.error
                      : context.sweep.successFg,
                ),
              ),
            ),
          ),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            alignment: Alignment.center,
            minimumSize: const Size(0, kMinInteractiveDimension),
            padding: const EdgeInsets.symmetric(horizontal: Gap.sm),
          ),
          icon: const Icon(AppIcons.shopping),
          label: Text(
            _saving
                ? l10n.cartSaving
                : cart.isLoading
                ? l10n.cartChecking
                : failed
                ? l10n.commonRetry
                : pending == 0
                ? l10n.cartOpen
                : partial
                ? l10n.cartTopUp(pending)
                : l10n.dishAddMissing(pending),
            textAlign: TextAlign.center,
          ),
          onPressed: _saving || cart.isLoading
              ? null
              : cart.hasError
              ? () => ref.invalidate(shoppingListControllerProvider)
              : pending == 0
              ? () => context.go(Routes.shopping)
              : () => _add(targets.values.toList()),
        ),
      ],
    );
  }
}
