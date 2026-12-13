import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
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
        bottomNavigationBar: currentList == null
            ? null
            : SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: Gap.lg,
                    vertical: Gap.xs,
                  ),
                  child: FloatingActionButton.extended(
                    heroTag: 'shopping_fab',
                    backgroundColor: sweep.ctaWarm,
                    foregroundColor: sweep.onCtaWarm,
                    shape: const RoundedRectangleBorder(
                      borderRadius: Radii.brLg,
                    ),
                    onPressed: () {
                      AppHaptics.light();
                      AddShoppingItemSheet.show(context);
                    },
                    icon: const Icon(AppIcons.add, size: 20),
                    label: Text(l10n.shoppingAddItem),
                  ),
                ),
              ),
        body: Column(
          children: [
            _ShoppingEmeraldHeader(
              bought: bought,
              list: currentList,
              total: bought + needed.length,
              onOpenMealPlan: () => context.push(Routes.mealPlan),
            ),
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
                        96,
                      ),
                      children: [
                        if (list.items.isEmpty)
                          const EmptyState(
                            illustrationAsset:
                                'assets/illustrations/empty_shopping.svg',
                            title: 'Danh sách đã sẵn sàng',
                            message:
                                'Thực đơn hiện không có nguyên liệu nào cần mua thêm. Dùng nút “Thêm món” để bổ sung thủ công.',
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

class _CartSection extends ConsumerWidget {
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
  Widget build(BuildContext context, WidgetRef ref) {
    return IngredientCues.wrap(ref, _content(context));
  }

  Widget _content(BuildContext context) {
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
    if (collapsible) {
      return Padding(
        padding: const EdgeInsets.only(top: Gap.md),
        child: Material(
          color: context.colors.surfaceContainerLowest,
          shape: RoundedRectangleBorder(
            borderRadius: Radii.brXl,
            side: BorderSide(color: context.sweep.hairline),
          ),
          clipBehavior: Clip.antiAlias,
          child: ExpansionTile(
            key: PageStorageKey(title),
            title: Text('$title (${groups.length})'),
            children: children,
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(2, Gap.md + 2, 2, Gap.xs + 2),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  title.toUpperCase(),
                  style: context.text.labelSmall?.copyWith(
                    letterSpacing: 0.7,
                    fontWeight: FontWeight.w800,
                    color: context.sweep.textTertiary,
                  ),
                ),
              ),
              Text(
                '${groups.length} món',
                style: context.text.labelSmall?.copyWith(
                  letterSpacing: 0,
                  color: context.sweep.textTertiary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        Material(
          color: context.colors.surfaceContainerLowest,
          shape: RoundedRectangleBorder(
            borderRadius: Radii.brXl,
            side: BorderSide(color: context.sweep.hairline),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(children: children),
        ),
      ],
    );
  }
}

class _ShoppingEmeraldHeader extends StatelessWidget {
  const _ShoppingEmeraldHeader({
    required this.onOpenMealPlan,
    required this.bought,
    required this.total,
    this.list,
  });

  final int bought, total;

  final ShoppingList? list;
  final VoidCallback onOpenMealPlan;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sweep = context.sweep;
    final cs = context.colors;

    final hasItems = total > 0;
    final totalItems = total;
    final boughtItems = bought;
    final allDone = hasItems && boughtItems >= totalItems;
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final progress = totalItems == 0
        ? 0.0
        : (boughtItems / totalItems).clamp(0.0, 1.0);

    return DecoratedBox(
      decoration: BoxDecoration(color: sweep.heroSurface),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                Gap.lg,
                Gap.sm,
                Gap.lg,
                Gap.md,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.shoppingTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.headlineSmall?.copyWith(
                                color: sweep.onHeroSurface,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if (list?.sourceLabel != null) ...[
                              const SizedBox(height: 2),
                              Text(
                                list!.sourceLabel!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.text.bodySmall?.copyWith(
                                  color: sweep.onHeroMuted,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: Gap.sm),
                      Tooltip(
                        message: l10n.mealPlanTitle,
                        child: Material(
                          color: sweep.heroSurfaceElevated,
                          shape: RoundedRectangleBorder(
                            borderRadius: Radii.brMd,
                            side: BorderSide(
                              color: sweep.onHeroSurface.withValues(
                                alpha: 0.14,
                              ),
                            ),
                          ),
                          child: InkWell(
                            borderRadius: Radii.brMd,
                            onTap: () {
                              AppHaptics.selection();
                              onOpenMealPlan();
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: Gap.sm + 2,
                                vertical: 9,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    AppIcons.calendar,
                                    size: 16,
                                    color: sweep.onHeroMuted,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Thực đơn',
                                    style: context.text.labelSmall?.copyWith(
                                      letterSpacing: 0,
                                      color: sweep.onHeroSurface,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (hasItems) ...[
                    Gap.gapMd,
                    Container(
                      padding: const EdgeInsets.all(Gap.sm + 4),
                      decoration: BoxDecoration(
                        color: sweep.heroSurfaceElevated,
                        borderRadius: Radii.brLg,
                        border: Border.all(
                          color: sweep.onHeroSurface.withValues(alpha: 0.14),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                allDone
                                    ? AppIcons.badgeCheck
                                    : AppIcons.shopping,
                                size: 15,
                                color: allDone
                                    ? sweep.onHeroSurface
                                    : sweep.onHeroMuted,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  l10n.shoppingProgressLabel(
                                    boughtItems,
                                    totalItems,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.tabular(
                                    context.text.labelMedium?.copyWith(
                                      color: sweep.onHeroSurface,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              AnimatedSwitcher(
                                duration: AppMotion.resolve(
                                  context,
                                  context.motion.medium,
                                ),
                                transitionBuilder: (child, anim) =>
                                    ScaleTransition(
                                      scale: CurvedAnimation(
                                        parent: anim,
                                        curve: AppMotion.resolveCurve(
                                          context,
                                          Curves.easeOutBack,
                                        ),
                                      ),
                                      child: FadeTransition(
                                        opacity: anim,
                                        child: child,
                                      ),
                                    ),
                                child: allDone
                                    ? Container(
                                        key: const ValueKey('all-done-pill'),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: sweep.ctaWarm,
                                          borderRadius: BorderRadius.circular(
                                            Radii.pill,
                                          ),
                                        ),
                                        child: Text(
                                          isVi ? 'Hoàn tất!' : 'All done!',
                                          maxLines: 1,
                                          style: context.text.labelSmall
                                              ?.copyWith(
                                                letterSpacing: 0,
                                                color: sweep.onCtaWarm,
                                                fontWeight: FontWeight.w800,
                                              ),
                                        ),
                                      )
                                    : Text(
                                        l10n.shoppingRemainingLabel(
                                          total - bought,
                                        ),
                                        key: const ValueKey('remaining-label'),
                                        maxLines: 1,
                                        style: context.text.labelSmall
                                            ?.copyWith(
                                              letterSpacing: 0,
                                              color: sweep.onHeroMuted,
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                              ),
                            ],
                          ),
                          const SizedBox(height: Gap.sm),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(Radii.pill),
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0, end: progress),
                              duration: AppMotion.resolve(
                                context,
                                context.motion.medium,
                              ),
                              curve: AppMotion.resolveCurve(
                                context,
                                context.motion.enterCurve,
                              ),
                              builder: (_, val, __) => LinearProgressIndicator(
                                value: val,
                                minHeight: 6,
                                backgroundColor: sweep.onHeroSurface.withValues(
                                  alpha: 0.16,
                                ),
                                valueColor: AlwaysStoppedAnimation(
                                  sweep.ctaWarm,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Container(
            height: 20,
            decoration: BoxDecoration(
              color: cs.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(26),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
