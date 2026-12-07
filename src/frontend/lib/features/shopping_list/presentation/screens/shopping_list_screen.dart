import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/app/theme/app_typography.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/widgets/app_snackbar.dart';
import 'package:sweepfood/core/widgets/async_value_widget.dart';
import 'package:sweepfood/core/widgets/emerald_split_header.dart';
import 'package:sweepfood/core/widgets/empty_state.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_groups.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_list.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_list_item.dart';
import 'package:sweepfood/features/shopping_list/presentation/controllers/shopping_list_controller.dart';
import 'package:sweepfood/features/shopping_list/presentation/widgets/add_shopping_item_sheet.dart';
import 'package:sweepfood/features/shopping_list/presentation/widgets/purchase_detail_sheet.dart';
import 'package:sweepfood/features/shopping_list/presentation/widgets/shopping_item_row.dart';
import 'package:sweepfood/shared/presentation/allergy_warning_banner.dart';

/// B-01 Danh sách mua sắm (Concept B Split Hero + Grouped Category Cards).
class ShoppingListScreen extends ConsumerWidget {
  const ShoppingListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final sweep = context.sweep;
    final cs = context.colors;
    final async = ref.watch(shoppingListControllerProvider);
    final currentList = async.asData?.value;
    final rows = shoppingGroups(currentList?.items ?? const []);
    final bought = rows.where((g) => g.item.checked).length;
    final needed = rows
        .where((g) => g.section == ShoppingSection.needed)
        .toList();
    final picked = rows
        .where((g) => g.section == ShoppingSection.picked)
        .toList();

    return EmeraldSystemOverlay(
      child: Scaffold(
        backgroundColor: cs.surface,
        body: Column(
          children: [
            _ShoppingEmeraldHeader(
              bought: bought,
              total: bought + needed.length,
              onOpenMealPlan: () => context.push(Routes.mealPlan),
            ),
            const AllergyWarningBanner(),
            Expanded(
              child: RefreshIndicator(
                color: sweep.ctaWarm,
                onRefresh: () =>
                    ref.read(shoppingListControllerProvider.notifier).refresh(),
                child: AsyncValueWidget<ShoppingList?>(
                  value: async,
                  onRetry: () => ref.invalidate(shoppingListControllerProvider),
                  data: (list) {
                    if (list == null) {
                      return ListView(
                        padding: const EdgeInsets.fromLTRB(
                          Gap.lg,
                          Gap.xl,
                          Gap.lg,
                          Gap.xxl,
                        ),
                        children: [
                          EmptyState(
                            illustrationAsset:
                                'assets/illustrations/empty_shopping.svg',
                            title: l10n.shoppingEmptyTitle,
                            message: l10n.shoppingEmptyBody,
                            actionLabel: l10n.mealPlanPickDish,
                            onAction: () => context.go(Routes.suggestions),
                          ),
                        ],
                      );
                    }
                    final stored = rows
                        .where((g) => g.section == ShoppingSection.stocked)
                        .toList();
                    final transferred = rows
                        .where((g) => g.section == ShoppingSection.transferred)
                        .toList();
                    String aisleLabel(MarketAisle aisle) => switch (aisle) {
                      MarketAisle.protein => l10n.cartMeat,
                      MarketAisle.produce => l10n.cartProduce,
                      MarketAisle.dairy => l10n.cartDairy,
                      MarketAisle.dry => l10n.cartDry,
                      MarketAisle.other => l10n.cartOther,
                    };
                    return ListView(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        Gap.lg,
                        Gap.sm,
                        Gap.lg,
                        Gap.xl,
                      ),
                      children: [
                        for (final aisle in MarketAisle.values)
                          if (needed.any((g) => g.aisle == aisle))
                            _CartSection(
                              title: aisleLabel(aisle),
                              groups: needed
                                  .where((g) => g.aisle == aisle)
                                  .toList(),
                              onToggle: (g) => _select(context, ref, g),
                              onRemove: (g) => _removeGroup(context, ref, g),
                            ),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton.icon(
                            onPressed: () => AddShoppingItemSheet.show(context),
                            icon: const Icon(AppIcons.add),
                            label: Text(l10n.shoppingAddItem),
                          ),
                        ),
                        if (stored.isNotEmpty)
                          _CartSection(
                            title: l10n.cartStocked,
                            groups: stored,
                            collapsible: true,
                          ),
                        if (picked.isNotEmpty) ...[
                          _CartSection(
                            title: l10n.cartPicked,
                            groups: picked,
                            onToggle: (g) => _select(context, ref, g),
                          ),
                          Gap.gapSm,
                          FilledButton.icon(
                            icon: const Icon(AppIcons.pantry),
                            onPressed: () =>
                                _transfer(context, ref, picked, list),
                            label: Text(l10n.cartTransfer(picked.length)),
                          ),
                        ],
                        if (transferred.isNotEmpty) ...[
                          _CartSection(
                            title: l10n.cartTransferred,
                            groups: transferred,
                            collapsible: true,
                          ),
                          TextButton(
                            onPressed: () => context.go(Routes.pantry),
                            child: Text(l10n.cartOpenPantry),
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _select(
    BuildContext context,
    WidgetRef ref,
    ShoppingGroup group,
  ) async {
    final ok = await ref
        .read(shoppingListControllerProvider.notifier)
        .setSelection(
          group.ids,
          group.section == ShoppingSection.picked ? 'unpick' : 'pick',
        );
    if (!ok && context.mounted)
      AppSnack.show(context, context.l10n.cartUpdateFailed);
  }

  Future<void> _transfer(
    BuildContext context,
    WidgetRef ref,
    List<ShoppingGroup> picked,
    ShoppingList list,
  ) async {
    final ids = [for (final g in picked) ...g.ids];
    final purchase = await PurchaseDetailSheet.show(context, picked);
    if (purchase == null || !context.mounted) return;
    final byId = {for (final line in list.items) line.id: line};
    final amounts = {
      for (final group in picked)
        for (final id in group.ids)
          id:
              byId[id]!.quantity *
              (purchase[group.item.id]!.quantity / group.item.quantity),
    };
    final ok = await ref
        .read(shoppingListControllerProvider.notifier)
        .setSelection(
          ids,
          'transfer',
          purchases: {
            for (final group in picked)
              for (final id in group.ids) id: purchase[group.item.id]!.purchase,
          },
          amounts: amounts,
        );
    if (context.mounted)
      AppSnack.show(
        context,
        ok ? context.l10n.cartTransferred : context.l10n.cartUpdateFailed,
      );
  }

  Future<void> _removeGroup(
    BuildContext context,
    WidgetRef ref,
    ShoppingGroup group,
  ) async {
    if (group.ids.length == 1) return _removeItem(context, ref, group.item);
    final ok = await ref
        .read(shoppingListControllerProvider.notifier)
        .setSelection(group.ids, 'remove');
    if (!ok && context.mounted)
      AppSnack.show(context, context.l10n.cartUpdateFailed);
  }

  /// Swiping horizontally removes the ingredient from the shopping list.
  Future<void> _removeItem(
    BuildContext context,
    WidgetRef ref,
    ShoppingListItem item,
  ) async {
    final notifier = ref.read(shoppingListControllerProvider.notifier);
    final success = await notifier.removeItem(item.id);
    if (context.mounted) {
      if (success) {
        AppSnack.show(context, 'Đã xóa "${item.name}" khỏi danh sách');
      } else {
        AppSnack.show(context, 'Không thể xóa "${item.name}"');
      }
    }
  }
}

class _CartSection extends StatelessWidget {
  const _CartSection({
    required this.title,
    required this.groups,
    this.onToggle,
    this.onRemove,
    this.collapsible = false,
  });
  final String title;
  final List<ShoppingGroup> groups;
  final void Function(ShoppingGroup)? onToggle, onRemove;
  final bool collapsible;

  @override
  Widget build(BuildContext context) {
    final label = '$title (${groups.length})';
    final children = [
      for (final group in groups) ...[
        if (group != groups.first)
          Divider(height: 1, color: context.sweep.hairline),
        ShoppingItemRow(
          key: ValueKey(group.item.id),
          item: group.item,
          onToggle: onToggle == null ? null : () => onToggle!(group),
          onDismissed: onRemove == null || group.item.isGenerated
              ? null
              : () => onRemove!(group),
        ),
      ],
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Gap.xs),
      child: Material(
        color: context.colors.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: Radii.brLg,
          side: BorderSide(color: context.sweep.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: collapsible
            ? ExpansionTile(
                key: PageStorageKey(title),
                title: Text(label),
                children: children,
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      Gap.md,
                      Gap.md,
                      Gap.md,
                      Gap.xs,
                    ),
                    child: Row(
                      children: [
                        if (groups.first.section == ShoppingSection.needed) ...[
                          Icon(
                            AppIcons.forCategory(
                              title,
                              fallbackName: groups.first.item.name,
                            ),
                            size: 18,
                            color: context.colors.primary,
                          ),
                          Gap.gapXs,
                        ],
                        Expanded(
                          child: Text(
                            label,
                            style: context.text.labelLarge?.copyWith(
                              color: context.sweep.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  ...children,
                ],
              ),
      ),
    );
  }
}

class _ShoppingEmeraldHeader extends StatelessWidget {
  const _ShoppingEmeraldHeader({
    required this.onOpenMealPlan,
    required this.bought,
    required this.total,
  });
  final int bought, total;

  final VoidCallback onOpenMealPlan;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sweep = context.sweep;
    return ColoredBox(
      color: sweep.heroSurface,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            Gap.lg,
            Gap.xs,
            Gap.md,
            Gap.sm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.shoppingTitle,
                      style: context.text.titleLarge?.copyWith(
                        color: sweep.onHeroSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.mealPlanTitle,
                    onPressed: onOpenMealPlan,
                    icon: Icon(AppIcons.calendar, color: sweep.onHeroMuted),
                  ),
                ],
              ),
              if (total > 0)
                Row(
                  children: [
                    Text(
                      l10n.shoppingProgressLabel(bought, total),
                      style: context.text.labelMedium?.copyWith(
                        color: sweep.onHeroSurface,
                      ),
                    ),
                    Gap.gapSm,
                    Expanded(
                      child: LinearProgressIndicator(
                        value: bought / total,
                        borderRadius: Radii.brSm,
                        color: sweep.onHeroSurface,
                        backgroundColor: sweep.heroSurfaceElevated,
                      ),
                    ),
                    Gap.gapSm,
                    Text(
                      '${(100 * bought / total).round()}%',
                      style: AppTypography.tabular(
                        context.text.labelMedium?.copyWith(
                          color: sweep.onHeroMuted,
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
