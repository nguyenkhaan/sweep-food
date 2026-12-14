import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/app/theme/app_typography.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/widgets/app_page_header.dart';
import 'package:sweepfood/core/widgets/app_snackbar.dart';
import 'package:sweepfood/core/widgets/async_value_widget.dart';
import 'package:sweepfood/core/widgets/empty_state.dart';
import 'package:sweepfood/core/widgets/loading_skeleton.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_groups.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_list.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_list_item.dart';
import 'package:sweepfood/features/shopping_list/presentation/controllers/shopping_list_controller.dart';
import 'package:sweepfood/features/shopping_list/presentation/widgets/add_shopping_item_sheet.dart';
import 'package:sweepfood/features/shopping_list/presentation/widgets/purchase_detail_sheet.dart';
import 'package:sweepfood/features/shopping_list/presentation/widgets/shopping_item_row.dart';
import 'package:sweepfood/shared/presentation/allergy_warning_banner.dart';

/// B-01 Danh sách mua sắm — Light Material 3 header, collapsed bought section,
/// contextual transfer bar when items are picked, and M3 FAB when browsing.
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
    final total = bought + needed.length;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final showTransferBar =
        currentList != null && picked.isNotEmpty && !keyboardOpen;
    final showAddFab =
        currentList != null && picked.isEmpty && !keyboardOpen;

    return Scaffold(
      backgroundColor: cs.surface,
      floatingActionButton: showAddFab
          ? FloatingActionButton.extended(
              heroTag: 'shopping_fab',
              backgroundColor: sweep.ctaWarm,
              foregroundColor: sweep.onCtaWarm,
              elevation: 2,
              shape: const StadiumBorder(),
              onPressed: () {
                AppHaptics.light();
                AddShoppingItemSheet.show(context);
              },
              icon: const Icon(AppIcons.add, size: 20),
              label: Text(l10n.shoppingAddItem),
            )
          : null,
      bottomNavigationBar: showTransferBar
          ? _TransferBottomBar(
              pickedCount: picked.length,
              onTransfer: () => _transfer(context, ref, picked, currentList),
              onAddItem: () {
                AppHaptics.light();
                AddShoppingItemSheet.show(context);
              },
            )
          : null,
      body: Column(
        children: [
          AppPageHeader(
            title: l10n.shoppingTitle,
            subtitle: currentList?.sourceLabel,
            showDivider: total == 0,
            bottom: total > 0
                ? _ShoppingProgressStrip(
                    bought: bought,
                    total: total,
                    remaining: needed.length,
                  )
                : null,
          ),
          Expanded(
            child: RefreshIndicator(
              color: cs.primary,
              onRefresh: () =>
                  ref.read(shoppingListControllerProvider.notifier).refresh(),
              child: AsyncValueWidget<ShoppingList?>(
                value: async,
                loading: const ShoppingSkeleton(),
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
                      104,
                    ),
                    children: [
                      if (list.items.isEmpty)
                        EmptyState(
                          illustrationAsset:
                              'assets/illustrations/empty_shopping.svg',
                          title: l10n.shoppingEmptyTitle,
                          message: l10n.shoppingEmptyBody,
                        ),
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
                      if (picked.isNotEmpty)
                        _CartSection(
                          title: l10n.cartPicked,
                          groups: picked,
                          collapsible: true,
                          initiallyExpanded: false,
                          onToggle: (g) => _select(context, ref, g),
                        ),
                      if (stored.isNotEmpty)
                        _CartSection(
                          title: l10n.cartStocked,
                          groups: stored,
                          collapsible: true,
                        ),
                      if (transferred.isNotEmpty) ...[
                        _CartSection(
                          title: l10n.cartTransferred,
                          groups: transferred,
                          collapsible: true,
                        ),
                        const SizedBox(height: Gap.xs),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton(
                            onPressed: () => context.go(Routes.pantry),
                            child: Text(l10n.cartOpenPantry),
                          ),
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
    if (!ok && context.mounted) {
      AppSnack.show(context, context.l10n.cartUpdateFailed);
    }
  }

  Future<void> _transfer(
    BuildContext context,
    WidgetRef ref,
    List<ShoppingGroup> picked,
    ShoppingList list,
  ) async {
    final purchase = await PurchaseDetailSheet.show(context, picked);
    if (purchase == null || !context.mounted) return;
    final retained = picked.where((g) => purchase.containsKey(g.item.id));
    final ids = [for (final group in retained) ...group.ids];
    final byId = {for (final line in list.items) line.id: line};
    final amounts = {
      for (final group in retained)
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
            for (final group in retained)
              for (final id in group.ids)
                id: purchase[group.item.id]!.purchase,
          },
          amounts: amounts,
        );
    if (context.mounted) {
      AppSnack.show(
        context,
        ok ? context.l10n.cartTransferred : context.l10n.cartUpdateFailed,
      );
    }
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
    if (!ok && context.mounted) {
      AppSnack.show(context, context.l10n.cartUpdateFailed);
    }
  }

  /// Swiping horizontally removes a manual ingredient with instant Undo support.
  Future<void> _removeItem(
    BuildContext context,
    WidgetRef ref,
    ShoppingListItem item,
  ) async {
    final notifier = ref.read(shoppingListControllerProvider.notifier);
    final l10n = context.l10n;
    final draft = ShoppingListItemDraft(
      name: item.name,
      quantity: item.quantity,
      unit: item.unit,
    );
    final success = await notifier.removeItem(item.id);
    if (!context.mounted) return;
    if (success) {
      AppSnack.undoable(
        context,
        'Đã xóa "${item.name}" khỏi danh sách',
        onUndo: () {
          notifier.addManualItem(draft);
        },
      );
    } else {
      AppSnack.show(context, l10n.cartUpdateFailed);
    }
  }
}

class _TransferBottomBar extends StatelessWidget {
  const _TransferBottomBar({
    required this.pickedCount,
    required this.onTransfer,
    required this.onAddItem,
  });

  final int pickedCount;
  final VoidCallback onTransfer;
  final VoidCallback onAddItem;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sweep = context.sweep;
    final cs = context.colors;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: cs.surfaceContainerLowest,
        border: Border(top: BorderSide(color: sweep.hairline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.sm),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(kMinTapTarget),
                    padding: const EdgeInsets.symmetric(horizontal: Gap.sm),
                    backgroundColor: sweep.ctaWarm,
                    foregroundColor: sweep.onCtaWarm,
                    shape: const RoundedRectangleBorder(
                      borderRadius: Radii.brMd,
                    ),
                  ),
                  icon: const Icon(AppIcons.pantry, size: 18),
                  onPressed: onTransfer,
                  label: Text(
                    l10n.cartTransfer(pickedCount),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.labelMedium?.copyWith(
                      color: sweep.onCtaWarm,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: Gap.sm),
              Semantics(
                button: true,
                label: l10n.shoppingAddItem,
                child: Tooltip(
                  message: l10n.shoppingAddItem,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(kMinTapTarget, kMinTapTarget),
                      padding: EdgeInsets.zero,
                      side: BorderSide(color: sweep.hairline),
                      foregroundColor: cs.onSurface,
                      shape: const RoundedRectangleBorder(
                        borderRadius: Radii.brMd,
                      ),
                    ),
                    onPressed: onAddItem,
                    child: const Icon(AppIcons.add, size: 20),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShoppingProgressStrip extends StatelessWidget {
  const _ShoppingProgressStrip({
    required this.bought,
    required this.total,
    required this.remaining,
  });

  final int bought;
  final int total;
  final int remaining;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sweep = context.sweep;
    final cs = context.colors;
    final allDone = total > 0 && remaining == 0;
    final progress = total == 0 ? 0.0 : (bought / total).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: Gap.sm),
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
              Icon(
                allDone ? AppIcons.badgeCheck : AppIcons.shopping,
                size: 16,
                color: allDone ? sweep.successFg : cs.primary,
              ),
              const SizedBox(width: Gap.xs),
              Expanded(
                child: Text(
                  l10n.shoppingProgressLabel(bought, total),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.tabular(
                    context.text.labelMedium?.copyWith(
                      color: cs.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: Gap.xs),
              if (allDone)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: Gap.xs + 2,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: sweep.successBg,
                    borderRadius: BorderRadius.circular(Radii.pill),
                  ),
                  child: Text(
                    l10n.commonDone,
                    style: context.text.labelSmall?.copyWith(
                      letterSpacing: 0,
                      color: sweep.successFg,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                )
              else
                Text(
                  l10n.shoppingRemainingLabel(remaining),
                  maxLines: 1,
                  style: AppTypography.tabular(
                    context.text.bodySmall?.copyWith(
                      color: sweep.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: Gap.xs),
          ClipRRect(
            borderRadius: BorderRadius.circular(Radii.pill),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: progress),
              duration: AppMotion.resolve(context, context.motion.medium),
              curve: AppMotion.resolveCurve(context, context.motion.enterCurve),
              builder: (_, val, __) => LinearProgressIndicator(
                value: val,
                minHeight: 6,
                backgroundColor: sweep.subtleFill,
                valueColor: AlwaysStoppedAnimation(
                  allDone ? sweep.successFg : cs.primary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CartSection extends ConsumerWidget {
  const _CartSection({
    required this.title,
    required this.groups,
    this.onToggle,
    this.onRemove,
    this.collapsible = false,
    this.initiallyExpanded = false,
  });

  final String title;
  final List<ShoppingGroup> groups;
  final void Function(ShoppingGroup)? onToggle;
  final void Function(ShoppingGroup)? onRemove;
  final bool collapsible;
  final bool initiallyExpanded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return IngredientCues.wrap(ref, _content(context));
  }

  Widget _content(BuildContext context) {
    final cs = context.colors;
    final sweep = context.sweep;
    final children = [
      for (final group in groups) ...[
        if (group != groups.first) Divider(height: 1, color: sweep.hairline),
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

    if (collapsible) {
      return Padding(
        padding: const EdgeInsets.only(top: Gap.md),
        child: Material(
          color: cs.surfaceContainerLowest,
          shape: RoundedRectangleBorder(
            borderRadius: Radii.brLg,
            side: BorderSide(color: sweep.hairline),
          ),
          clipBehavior: Clip.antiAlias,
          child: Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              key: PageStorageKey(title),
              initiallyExpanded: initiallyExpanded,
              tilePadding: const EdgeInsets.symmetric(
                horizontal: Gap.md,
                vertical: 2,
              ),
              title: Text(
                '$title (${groups.length})',
                style: context.text.titleSmall?.copyWith(
                  color: sweep.textSecondary,
                ),
              ),
              children: [
                Divider(height: 1, color: sweep.hairline),
                ...children,
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(2, Gap.md, 2, Gap.xs),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: context.text.titleSmall?.copyWith(
                      color: sweep.textSecondary,
                    ),
                  ),
                ),
              ),
              Text(
                '${groups.length}',
                style: AppTypography.tabular(
                  context.text.labelMedium?.copyWith(
                    color: sweep.textTertiary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        Material(
          color: cs.surfaceContainerLowest,
          shape: RoundedRectangleBorder(
            borderRadius: Radii.brLg,
            side: BorderSide(color: sweep.hairline),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(children: children),
        ),
      ],
    );
  }
}
