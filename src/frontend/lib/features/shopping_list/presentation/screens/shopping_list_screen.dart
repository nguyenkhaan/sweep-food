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
import 'package:sweepfood/core/widgets/app_search_field.dart';
import 'package:sweepfood/core/widgets/app_snackbar.dart';
import 'package:sweepfood/core/widgets/async_value_widget.dart';
import 'package:sweepfood/core/widgets/empty_state.dart';
import 'package:sweepfood/core/widgets/kitchen_micro_interactions.dart';
import 'package:sweepfood/core/widgets/loading_skeleton.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_groups.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_list.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_list_item.dart';
import 'package:sweepfood/features/shopping_list/presentation/controllers/shopping_list_controller.dart';
import 'package:sweepfood/features/shopping_list/presentation/widgets/add_shopping_item_sheet.dart';
import 'package:sweepfood/features/shopping_list/presentation/widgets/purchase_detail_sheet.dart';
import 'package:sweepfood/features/shopping_list/presentation/widgets/shopping_item_row.dart';
import 'package:sweepfood/shared/presentation/allergy_warning_banner.dart';

enum _CartTab { needed, picked, done }

/// B-01 Danh sách mua sắm — Light Material 3 header with fixed add action,
/// clear progress breakdown, 3 focused tabs (Cần mua · Đã mua · Đã chuyển vào kho),
/// quick search, per-aisle bulk check, optimistic picking with Undo, and full-width transfer CTA.
class ShoppingListScreen extends ConsumerStatefulWidget {
  const ShoppingListScreen({super.key});

  @override
  ConsumerState<ShoppingListScreen> createState() => _ShoppingListScreenState();
}

class _ShoppingListScreenState extends ConsumerState<ShoppingListScreen> {
  _CartTab _tab = _CartTab.needed;
  String _query = '';

  List<ShoppingGroup> _filter(List<ShoppingGroup> groups) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return groups;
    return groups
        .where((g) => g.item.name.toLowerCase().contains(q))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cs = context.colors;
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final async = ref.watch(shoppingListControllerProvider);
    final currentList = async.asData?.value;
    final rows = shoppingGroups(currentList?.items ?? const []);
    final needed = rows
        .where((g) => g.section == ShoppingSection.needed)
        .toList();
    final picked = rows
        .where((g) => g.section == ShoppingSection.picked)
        .toList();
    final stored = rows
        .where((g) => g.section == ShoppingSection.stocked)
        .toList();
    final transferred = rows
        .where((g) => g.section == ShoppingSection.transferred)
        .toList();
    final bought = picked.length + transferred.length;
    final total = bought + needed.length;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final showTransferBar =
        currentList != null && picked.isNotEmpty && !keyboardOpen;
    final showSearch = rows.length > 6;

    return Scaffold(
      backgroundColor: cs.surface,
      bottomNavigationBar: showTransferBar
          ? _TransferBottomBar(
              pickedCount: picked.length,
              onTransfer: () => _transfer(context, ref, picked, currentList),
            )
          : null,
      body: Column(
        children: [
          AppPageHeader(
            title: l10n.shoppingTitle,
            subtitle: currentList?.sourceLabel,
            showDivider: total == 0 && rows.isEmpty,
            trailing: currentList != null
                ? AppHeaderIconButton(
                    icon: AppIcons.add,
                    tooltip: l10n.shoppingAddItem,
                    onTap: () {
                      AppHaptics.light();
                      AddShoppingItemSheet.show(context);
                    },
                  )
                : null,
            bottom: total > 0
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _ShoppingProgressStrip(
                        bought: bought,
                        total: total,
                        remaining: needed.length,
                        pickedCount: picked.length,
                      ),
                      const SizedBox(height: Gap.xs + 2),
                      _CartTabStrip(
                        selected: _tab,
                        neededCount: needed.length,
                        pickedCount: picked.length,
                        doneCount: transferred.length + stored.length,
                        pickedLabel: l10n.cartPicked,
                        doneLabel: l10n.cartTransferred,
                        onSelected: (next) {
                          AppHaptics.selection();
                          setState(() => _tab = next);
                        },
                      ),
                      if (showSearch) ...[
                        const SizedBox(height: Gap.xs + 2),
                        AppSearchField(
                          hintText: isVi
                              ? 'Tìm món trong giỏ...'
                              : 'Search shopping items...',
                          onChanged: (q) => setState(() => _query = q),
                        ),
                      ],
                    ],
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

                  if (list.items.isEmpty) {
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
                          actionLabel: l10n.shoppingAddItem,
                          onAction: () => AddShoppingItemSheet.show(context),
                        ),
                      ],
                    );
                  }

                  final filteredNeeded = _filter(needed);
                  final filteredPicked = _filter(picked);
                  final filteredTransferred = _filter(transferred);
                  final filteredStored = _filter(stored);

                  String aisleLabel(MarketAisle aisle) => switch (aisle) {
                    MarketAisle.protein => l10n.cartMeat,
                    MarketAisle.produce => l10n.cartProduce,
                    MarketAisle.dairy => l10n.cartDairy,
                    MarketAisle.dry => l10n.cartDry,
                    MarketAisle.other => l10n.cartOther,
                  };

                  return ListView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      Gap.lg,
                      Gap.xs,
                      Gap.lg,
                      Gap.xxl,
                    ),
                    children: [
                      if (_tab == _CartTab.needed) ...[
                        if (needed.isEmpty && picked.isNotEmpty)
                          _AllPickedCard(
                            pickedCount: picked.length,
                            onReviewPicked: () =>
                                setState(() => _tab = _CartTab.picked),
                            onTransfer: () =>
                                _transfer(context, ref, picked, list),
                          )
                        else if (needed.isEmpty)
                          _AllDoneCard(
                            onOpenPantry: () => context.go(Routes.pantry),
                          )
                        else if (filteredNeeded.isEmpty)
                          _NoSearchMatch(query: _query)
                        else
                          for (final aisle in MarketAisle.values)
                            if (filteredNeeded.any((g) => g.aisle == aisle))
                              Builder(
                                builder: (_) {
                                  final aisleGroups = filteredNeeded
                                      .where((g) => g.aisle == aisle)
                                      .toList();
                                  return _CartSection(
                                    title: aisleLabel(aisle),
                                    groups: aisleGroups,
                                    actionLabel: aisleGroups.length > 1
                                        ? (isVi ? 'Tích hết' : 'Pick all')
                                        : null,
                                    onAction: aisleGroups.length > 1
                                        ? () => _pickAll(
                                            context,
                                            ref,
                                            aisleGroups,
                                          )
                                        : null,
                                    onToggle: (g) => _select(context, ref, g),
                                    onRemove: (g) =>
                                        _removeGroup(context, ref, g),
                                  );
                                },
                              ),
                      ] else if (_tab == _CartTab.picked) ...[
                        if (picked.isEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: Gap.xl),
                            child: EmptyState(
                              icon: AppIcons.shopping,
                              title: isVi
                                  ? 'Chưa có món nào chờ vào kho'
                                  : 'No picked items yet',
                              message: isVi
                                  ? 'Tích chọn nguyên liệu ở mục Cần mua khi bạn bỏ vào giỏ.'
                                  : 'Check off items in the To buy tab as you shop.',
                            ),
                          )
                        else if (filteredPicked.isEmpty)
                          _NoSearchMatch(query: _query)
                        else
                          _CartSection(
                            title: l10n.cartPicked,
                            groups: filteredPicked,
                            actionLabel: filteredPicked.length > 1
                                ? (isVi ? 'Bỏ tích hết' : 'Unpick all')
                                : null,
                            onAction: filteredPicked.length > 1
                                ? () => _unpickAll(
                                    context,
                                    ref,
                                    filteredPicked,
                                  )
                                : null,
                            onToggle: (g) => _select(context, ref, g),
                          ),
                      ] else ...[
                        if (transferred.isEmpty && stored.isEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: Gap.xl),
                            child: EmptyState(
                              icon: AppIcons.pantry,
                              title: isVi
                                  ? 'Chưa có món nào đã chuyển vào kho'
                                  : 'No items moved to pantry yet',
                              message: isVi
                                  ? 'Sau khi mua xong, bấm Chuyển vào Kho để cập nhật tủ bếp tự động.'
                                  : 'Transfer picked items to add them directly to your pantry.',
                            ),
                          )
                        else if (filteredTransferred.isEmpty &&
                            filteredStored.isEmpty)
                          _NoSearchMatch(query: _query)
                        else ...[
                          if (filteredTransferred.isNotEmpty) ...[
                            _CartSection(
                              title: l10n.cartTransferred,
                              groups: filteredTransferred,
                            ),
                            const SizedBox(height: Gap.xs),
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: TextButton.icon(
                                onPressed: () => context.go(Routes.pantry),
                                icon: const Icon(AppIcons.pantry, size: 16),
                                label: Text(l10n.cartOpenPantry),
                              ),
                            ),
                          ],
                          if (filteredStored.isNotEmpty)
                            _CartSection(
                              title: l10n.cartStocked,
                              groups: filteredStored,
                            ),
                        ],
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
    final wasPicked = group.section == ShoppingSection.picked;
    final action = wasPicked ? 'unpick' : 'pick';
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final notifier = ref.read(shoppingListControllerProvider.notifier);

    if (!wasPicked && context.mounted) {
      AppSnack.undoable(
        context,
        isVi
            ? 'Đã chọn "${group.item.name}" vào giỏ'
            : 'Picked "${group.item.name}"',
        onUndo: () {
          notifier.setSelection(group.ids, 'unpick');
        },
      );
    }

    final ok = await notifier.setSelection(group.ids, action);
    if (!ok && context.mounted) {
      AppSnack.show(context, context.l10n.cartUpdateFailed);
    }
  }

  Future<void> _pickAll(
    BuildContext context,
    WidgetRef ref,
    List<ShoppingGroup> groups,
  ) async {
    AppHaptics.selection();
    final ids = [for (final g in groups) ...g.ids];
    final notifier = ref.read(shoppingListControllerProvider.notifier);
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    if (context.mounted) {
      AppSnack.undoable(
        context,
        isVi
            ? 'Đã chọn ${groups.length} món vào giỏ'
            : 'Picked ${groups.length} items',
        onUndo: () {
          notifier.setSelection(ids, 'unpick');
        },
      );
    }
    final ok = await notifier.setSelection(ids, 'pick');
    if (!ok && context.mounted) {
      AppSnack.show(context, context.l10n.cartUpdateFailed);
    }
  }

  Future<void> _unpickAll(
    BuildContext context,
    WidgetRef ref,
    List<ShoppingGroup> groups,
  ) async {
    AppHaptics.selection();
    final ids = [for (final g in groups) ...g.ids];
    final ok = await ref
        .read(shoppingListControllerProvider.notifier)
        .setSelection(ids, 'unpick');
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
      if (!ok) {
        AppSnack.show(context, context.l10n.cartUpdateFailed);
      } else {
        AppHaptics.success();
        final messenger = ScaffoldMessenger.of(context);
        final isVi = Localizations.localeOf(context).languageCode == 'vi';
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 4),
              content: Row(
                children: [
                  AnimatedCheckmark(
                    size: 20,
                    color: context.colors.inversePrimary,
                    strokeWidth: 2.4,
                  ),
                  const SizedBox(width: Gap.sm),
                  Expanded(child: Text(context.l10n.cartTransferred)),
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: context.colors.inversePrimary,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 36),
                    ),
                    onPressed: () {
                      messenger.hideCurrentSnackBar();
                      context.go(Routes.pantry);
                    },
                    child: Text(isVi ? 'Xem Kho' : 'Open Pantry'),
                  ),
                ],
              ),
            ),
          );
      }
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

class _CartTabStrip extends StatelessWidget {
  const _CartTabStrip({
    required this.selected,
    required this.neededCount,
    required this.pickedCount,
    required this.doneCount,
    required this.pickedLabel,
    required this.doneLabel,
    required this.onSelected,
  });

  final _CartTab selected;
  final int neededCount;
  final int pickedCount;
  final int doneCount;
  final String pickedLabel;
  final String doneLabel;
  final ValueChanged<_CartTab> onSelected;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final sweep = context.sweep;
    final isVi = Localizations.localeOf(context).languageCode == 'vi';

    Widget buildPill(_CartTab tab, String label) {
      final active = tab == selected;
      return Material(
        color: active ? cs.primary : cs.surfaceContainerLowest,
        shape: StadiumBorder(
          side: BorderSide(color: active ? cs.primary : sweep.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onSelected(tab),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Gap.sm + 4,
              vertical: 7,
            ),
            child: Text(
              label,
              maxLines: 1,
              style: AppTypography.tabular(
                context.text.labelMedium?.copyWith(
                  letterSpacing: 0,
                  color: active ? cs.onPrimary : sweep.textSecondary,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          buildPill(
            _CartTab.needed,
            '${isVi ? 'Cần mua' : 'To buy'} ($neededCount)',
          ),
          const SizedBox(width: Gap.xs),
          buildPill(_CartTab.picked, '$pickedLabel ($pickedCount)'),
          const SizedBox(width: Gap.xs),
          buildPill(_CartTab.done, '$doneLabel ($doneCount)'),
        ],
      ),
    );
  }
}

class _TransferBottomBar extends StatelessWidget {
  const _TransferBottomBar({
    required this.pickedCount,
    required this.onTransfer,
  });

  final int pickedCount;
  final VoidCallback onTransfer;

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
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(kMinTapTarget),
              padding: const EdgeInsets.symmetric(horizontal: Gap.md),
              backgroundColor: sweep.ctaWarm,
              foregroundColor: sweep.onCtaWarm,
              shape: const RoundedRectangleBorder(borderRadius: Radii.brMd),
            ),
            icon: const Icon(AppIcons.pantry, size: 18),
            onPressed: onTransfer,
            label: Text(
              l10n.cartTransfer(pickedCount),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.labelLarge?.copyWith(
                color: sweep.onCtaWarm,
                fontWeight: FontWeight.w700,
              ),
            ),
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
    required this.pickedCount,
  });

  final int bought;
  final int total;
  final int remaining;
  final int pickedCount;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sweep = context.sweep;
    final cs = context.colors;
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final allDone = total > 0 && remaining == 0 && pickedCount == 0;
    final progress = total == 0 ? 0.0 : (bought / total).clamp(0.0, 1.0);
    final percent = (progress * 100).round();

    final String detailText;
    if (allDone) {
      detailText = l10n.commonDone;
    } else if (remaining > 0 && pickedCount > 0) {
      detailText = isVi
          ? 'Còn $remaining cần mua · $pickedCount chờ vào kho'
          : '$remaining to buy · $pickedCount awaiting pantry';
    } else if (remaining > 0) {
      detailText = l10n.shoppingRemainingLabel(remaining);
    } else {
      detailText = isVi
          ? '$pickedCount món chờ chuyển vào kho'
          : '$pickedCount ready for pantry';
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: Gap.md,
        vertical: Gap.sm + 2,
      ),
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
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: allDone ? sweep.successBg : cs.primaryContainer,
                  borderRadius: Radii.brSm,
                ),
                child: Icon(
                  allDone ? AppIcons.badgeCheck : AppIcons.shopping,
                  size: 17,
                  color: allDone ? sweep.successFg : cs.primary,
                ),
              ),
              const SizedBox(width: Gap.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedSwitcher(
                      duration: AppMotion.resolve(context, context.motion.fast),
                      layoutBuilder: (currentChild, previousChildren) => Stack(
                        alignment: AlignmentDirectional.centerStart,
                        children: [
                          ...previousChildren,
                          if (currentChild != null) currentChild,
                        ],
                      ),
                      child: Text(
                        l10n.shoppingProgressLabel(bought, total),
                        key: ValueKey('$bought-$total'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.tabular(
                          context.text.titleSmall?.copyWith(
                            color: cs.onSurface,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      detailText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.tabular(
                        context.text.bodySmall?.copyWith(
                          color: allDone ? sweep.successFg : sweep.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: Gap.xs),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: Gap.sm,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: allDone ? sweep.successBg : sweep.subtleFill,
                  borderRadius: BorderRadius.circular(Radii.pill),
                ),
                child: Text(
                  '$percent%',
                  style: AppTypography.tabular(
                    context.text.labelSmall?.copyWith(
                      letterSpacing: 0,
                      color: allDone ? sweep.successFg : cs.primary,
                      fontWeight: FontWeight.w800,
                    ),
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

class _AllPickedCard extends StatelessWidget {
  const _AllPickedCard({
    required this.pickedCount,
    required this.onReviewPicked,
    required this.onTransfer,
  });

  final int pickedCount;
  final VoidCallback onReviewPicked;
  final VoidCallback onTransfer;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final sweep = context.sweep;
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    return Padding(
      padding: const EdgeInsets.only(top: Gap.lg),
      child: Container(
        padding: const EdgeInsets.all(Gap.lg),
        decoration: BoxDecoration(
          color: cs.surfaceContainerLowest,
          borderRadius: Radii.brLg,
          border: Border.all(color: cs.primary.withValues(alpha: 0.25)),
        ),
        child: Column(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: sweep.successBg,
                borderRadius: Radii.brMd,
              ),
              child: Icon(
                AppIcons.badgeCheck,
                color: sweep.successFg,
                size: 24,
              ),
            ),
            Gap.gapSm,
            Text(
              isVi ? 'Đã mua đủ danh sách!' : 'All items picked!',
              style: context.text.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              isVi
                  ? 'Bạn có $pickedCount món đang chờ chuyển vào Kho.'
                  : 'You have $pickedCount items ready to move to your pantry.',
              textAlign: TextAlign.center,
              style: context.text.bodySmall?.copyWith(
                color: sweep.textSecondary,
              ),
            ),
            Gap.gapMd,
            Row(
              children: [
                Expanded(
                  flex: 44,
                  child: OutlinedButton(
                    onPressed: onReviewPicked,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: Gap.sm),
                      shape: const RoundedRectangleBorder(
                        borderRadius: Radii.brMd,
                      ),
                    ),
                    child: Text(
                      isVi ? 'Xem lại giỏ' : 'Review',
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(width: Gap.sm),
                Expanded(
                  flex: 56,
                  child: FilledButton(
                    onPressed: onTransfer,
                    style: FilledButton.styleFrom(
                      backgroundColor: cs.primary,
                      foregroundColor: cs.onPrimary,
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: Gap.sm),
                      shape: const RoundedRectangleBorder(
                        borderRadius: Radii.brMd,
                      ),
                    ),
                    child: Text(
                      isVi ? 'Chuyển vào Kho' : 'Move to pantry',
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AllDoneCard extends StatelessWidget {
  const _AllDoneCard({required this.onOpenPantry});

  final VoidCallback onOpenPantry;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final sweep = context.sweep;
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    return Padding(
      padding: const EdgeInsets.only(top: Gap.lg),
      child: Container(
        padding: const EdgeInsets.all(Gap.lg),
        decoration: BoxDecoration(
          color: cs.surfaceContainerLowest,
          borderRadius: Radii.brLg,
          border: Border.all(color: sweep.hairline),
        ),
        child: Column(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: sweep.successBg,
                borderRadius: Radii.brMd,
              ),
              child: Icon(
                AppIcons.badgeCheck,
                color: sweep.successFg,
                size: 24,
              ),
            ),
            Gap.gapSm,
            Text(
              isVi ? 'Tất cả đã vào Kho!' : 'Everything is in your pantry!',
              style: context.text.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              isVi
                  ? 'Danh sách mua sắm tuần này đã hoàn tất gọn gàng.'
                  : 'Your shopping list is completely checked off.',
              textAlign: TextAlign.center,
              style: context.text.bodySmall?.copyWith(
                color: sweep.textSecondary,
              ),
            ),
            Gap.gapMd,
            FilledButton.tonalIcon(
              onPressed: onOpenPantry,
              icon: const Icon(AppIcons.pantry, size: 17),
              label: Text(context.l10n.cartOpenPantry),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoSearchMatch extends StatelessWidget {
  const _NoSearchMatch({required this.query});

  final String query;

  @override
  Widget build(BuildContext context) {
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    return Padding(
      padding: const EdgeInsets.only(top: Gap.xl),
      child: EmptyState(
        icon: AppIcons.search,
        title: isVi
            ? 'Không tìm thấy “${query.trim()}”'
            : 'No matches for “${query.trim()}”',
        message: isVi
            ? 'Thử tìm ở thẻ khác hoặc bấm dấu + góc phải để thêm mới.'
            : 'Try another tab or tap + to add a new item.',
      ),
    );
  }
}

class _CartSection extends ConsumerWidget {
  const _CartSection({
    required this.title,
    required this.groups,
    this.actionLabel,
    this.onAction,
    this.onToggle,
    this.onRemove,
  });

  final String title;
  final List<ShoppingGroup> groups;
  final String? actionLabel;
  final VoidCallback? onAction;
  final void Function(ShoppingGroup)? onToggle;
  final void Function(ShoppingGroup)? onRemove;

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
                    '$title (${groups.length})',
                    style: context.text.titleSmall?.copyWith(
                      color: sweep.textSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              if (actionLabel != null && onAction != null)
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 32),
                    padding: const EdgeInsets.symmetric(horizontal: Gap.xs),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: onAction,
                  child: Text(
                    actionLabel!,
                    style: context.text.labelMedium?.copyWith(
                      color: cs.primary,
                      fontWeight: FontWeight.w700,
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
