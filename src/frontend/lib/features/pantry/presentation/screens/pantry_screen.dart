import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/config/app_config_provider.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/widgets/app_bottom_sheet.dart';
import 'package:sweepfood/core/widgets/app_dialog.dart';
import 'package:sweepfood/core/widgets/app_page_header.dart';
import 'package:sweepfood/core/widgets/app_search_field.dart';
import 'package:sweepfood/core/widgets/app_snackbar.dart';
import 'package:sweepfood/core/widgets/async_value_widget.dart';
import 'package:sweepfood/core/widgets/empty_state.dart';
import 'package:sweepfood/features/ingest/presentation/screens/add_entry_chooser_sheet.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_health.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item_draft.dart';
import 'package:sweepfood/features/pantry/domain/repositories/pantry_repository.dart';
import 'package:sweepfood/features/pantry/presentation/controllers/pantry_list_controller.dart';
import 'package:sweepfood/features/pantry/presentation/widgets/adjust_quantity_sheet.dart';
import 'package:sweepfood/features/pantry/presentation/widgets/pantry_group_card.dart';
import 'package:sweepfood/features/pantry/presentation/widgets/pantry_item_tile.dart';
import 'package:sweepfood/features/pantry/presentation/widgets/tier_segmented_control.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_list_item.dart';
import 'package:sweepfood/features/shopping_list/presentation/controllers/shopping_list_controller.dart';

/// K-01 — Kho thực phẩm (Light Material 3 header, unified flat cards,
/// cross-unit lot grouping, discoverable multi-select, keyboard-safe search,
/// and M3 FAB).
class PantryScreen extends ConsumerStatefulWidget {
  const PantryScreen({this.healthFilter, super.key});
  final String? healthFilter;

  @override
  ConsumerState<PantryScreen> createState() => _PantryScreenState();
}

class _PantryScreenState extends ConsumerState<PantryScreen> {
  final Set<String> _selectedIds = {};
  bool _selectionMode = false;
  bool _showPromptInput = false;
  bool _deleting = false;
  late final TextEditingController _promptController;

  @override
  void initState() {
    super.initState();
    _promptController = TextEditingController();
  }

  @override
  void dispose() {
    _promptController.dispose();
    super.dispose();
  }

  void _unfocus() => FocusManager.instance.primaryFocus?.unfocus();

  void _toggleSelect(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
        if (_selectedIds.isEmpty) {
          _selectionMode = false;
          _showPromptInput = false;
        }
      } else {
        _selectedIds.add(id);
        _selectionMode = true;
      }
    });
  }

  void _clearSelection() {
    setState(() {
      _selectedIds.clear();
      _selectionMode = false;
      _showPromptInput = false;
    });
  }

  Future<void> _deleteSelected(List<PantryItem> selectedItems) async {
    if (_deleting || selectedItems.isEmpty) return;
    _unfocus();
    final l10n = context.l10n;
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final count = selectedItems.length;
    final previewNames = selectedItems.take(3).map((i) => i.name).join(', ');
    final preview = count > 3
        ? (isVi
              ? '$previewNames và ${count - 3} mục khác'
              : '$previewNames and ${count - 3} more')
        : previewNames;

    final confirmed = await showAppConfirmDialog(
      context,
      title: isVi ? 'Xóa $count nguyên liệu?' : 'Delete $count ingredients?',
      message: isVi
          ? 'Bạn có chắc muốn xóa $count nguyên liệu đã chọn ($preview) khỏi kho không? Hành động này không thể hoàn tác.'
          : 'Are you sure you want to delete $count selected items ($preview) from your pantry? This cannot be undone.',
      confirmLabel: l10n.commonDelete,
      cancelLabel: l10n.commonCancel,
      destructive: true,
    );
    if (confirmed != true || !mounted) return;

    setState(() => _deleting = true);
    try {
      final result = await ref
          .read(pantryListControllerProvider.notifier)
          .deleteMany(selectedItems.map((i) => i.id));
      if (!mounted) return;
      if (result.failedCount == 0) {
        _clearSelection();
        AppHaptics.success();
        AppSnack.show(
          context,
          isVi
              ? 'Đã xóa ${result.deletedCount} nguyên liệu khỏi kho'
              : 'Deleted ${result.deletedCount} ingredients from pantry',
        );
      } else if (result.deletedCount > 0) {
        final liveIds =
            (ref.read(pantryListControllerProvider).asData?.value ?? const [])
                .map((i) => i.id)
                .toSet();
        setState(() {
          _selectedIds.removeWhere((id) => !liveIds.contains(id));
          if (_selectedIds.isEmpty) {
            _selectionMode = false;
            _showPromptInput = false;
          }
        });
        AppSnack.show(
          context,
          isVi
              ? 'Đã xóa ${result.deletedCount} mục, ${result.failedCount} mục lỗi'
              : 'Deleted ${result.deletedCount} items, ${result.failedCount} failed',
        );
      } else {
        AppSnack.show(context, l10n.pantryDeleteFailed);
      }
    } finally {
      if (mounted) {
        setState(() => _deleting = false);
      }
    }
  }

  Future<void> _showSortSheet(PantrySort currentSort) async {
    _unfocus();
    final l10n = context.l10n;
    final selected = await showAppBottomSheet<PantrySort>(
      context,
      builder: (sheetCtx) {
        final isVi = Localizations.localeOf(sheetCtx).languageCode == 'vi';
        final cs = sheetCtx.colors;
        final sweep = sheetCtx.sweep;

        IconData iconFor(PantrySort sort) => switch (sort) {
          PantrySort.priority => AppIcons.clock,
          PantrySort.name => AppIcons.sort,
          PantrySort.recent => AppIcons.sparkles,
        };

        String subtitleFor(PantrySort sort) => switch (sort) {
          PantrySort.priority =>
            isVi
                ? 'Ưu tiên thực phẩm sắp hết hạn lên đầu'
                : 'Show items expiring soonest first',
          PantrySort.name =>
            isVi
                ? 'Xếp theo thứ tự bảng chữ cái A–Z'
                : 'Sort alphabetically from A to Z',
          PantrySort.recent =>
            isVi
                ? 'Hiển thị nguyên liệu vừa thêm gần đây nhất'
                : 'Show most recently added items first',
        };

        return SheetBody(
          icon: AppIcons.sort,
          title: isVi ? 'Sắp xếp kho' : 'Sort pantry',
          subtitle: isVi
              ? 'Chọn cách ưu tiên hiển thị danh sách nguyên liệu'
              : 'Choose how pantry items are ordered',
          child: Material(
            color: cs.surfaceContainerLowest,
            shape: RoundedRectangleBorder(
              borderRadius: Radii.brLg,
              side: BorderSide(color: sweep.hairline),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < PantrySort.values.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: sweep.hairline),
                  Builder(
                    builder: (rowCtx) {
                      final sort = PantrySort.values[i];
                      final isSelected = sort == currentSort;
                      return Material(
                        color: isSelected
                            ? cs.primaryContainer.withValues(alpha: 0.45)
                            : Colors.transparent,
                        child: InkWell(
                          onTap: () {
                            AppHaptics.selection();
                            Navigator.of(sheetCtx).pop(sort);
                          },
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 64),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: Gap.md,
                                vertical: Gap.sm + 2,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? cs.primaryContainer
                                          : sweep.subtleFill,
                                      borderRadius: Radii.brMd,
                                    ),
                                    child: Icon(
                                      iconFor(sort),
                                      size: 18,
                                      color: isSelected
                                          ? cs.primary
                                          : sweep.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(width: Gap.sm + 2),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          sort.label(l10n),
                                          style: rowCtx.text.titleSmall
                                              ?.copyWith(
                                                fontWeight: isSelected
                                                    ? FontWeight.w700
                                                    : FontWeight.w600,
                                                color: isSelected
                                                    ? cs.primary
                                                    : cs.onSurface,
                                              ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          subtitleFor(sort),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: rowCtx.text.bodySmall
                                              ?.copyWith(
                                                color: sweep.textSecondary,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: Gap.sm),
                                  Container(
                                    width: 22,
                                    height: 22,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: isSelected
                                          ? cs.primary
                                          : Colors.transparent,
                                      border: Border.all(
                                        color: isSelected
                                            ? cs.primary
                                            : sweep.hairline,
                                        width: 1.6,
                                      ),
                                    ),
                                    child: isSelected
                                        ? Icon(
                                            AppIcons.check,
                                            size: 14,
                                            color: cs.onPrimary,
                                          )
                                        : null,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
    if (selected != null && mounted) {
      ref.read(pantryFilterControllerProvider.notifier).setSort(selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sweep = context.sweep;
    final cs = context.colors;
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final listAsync = ref.watch(pantryListControllerProvider);
    final filter = ref.watch(pantryFilterControllerProvider);
    final counts = ref.watch(pantryTierCountsProvider);
    final totalCount = counts[null] ?? 0;
    final threshold = ref.watch(appConfigProvider).nearExpiryDays;
    final allItems = listAsync.asData?.value ?? const <PantryItem>[];
    if (_selectedIds.isNotEmpty) {
      final liveIds = allItems.map((i) => i.id).toSet();
      _selectedIds.removeWhere((id) => !liveIds.contains(id));
      if (_selectedIds.isEmpty) {
        _selectionMode = false;
        _showPromptInput = false;
      }
    }
    final nearCount = allItems
        .where((i) => isRescueBatch(i, threshold: threshold))
        .map(pantryIdentity)
        .toSet()
        .length;
    final types = pantryHealthGroups(allItems, threshold: threshold).length;
    final expiredCount = allItems.where((i) => i.overdueInStock).length;
    final subtitleText = [
      '$types ${l10n.pantryKinds} · $totalCount ${l10n.pantryLots}',
      if (expiredCount > 0)
        '$expiredCount ${l10n.pantryExpiredCount.toLowerCase()}',
      if (nearCount > 0) '$nearCount ${l10n.homeSoon}',
    ].join(' · ');

    final selectedItems = allItems
        .where((i) => _selectedIds.contains(i.id))
        .toList();
    final cookableSelected = selectedItems
        .where(
          (i) =>
              i.source != PantrySource.cooked &&
              (i.daysUntilExpiry ?? 0) >= 0,
        )
        .toList();
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final showMultiBar = _selectedIds.isNotEmpty;
    final showAddFab = !showMultiBar && !keyboardOpen;

    return Scaffold(
      backgroundColor: cs.surface,
      floatingActionButton: showAddFab
          ? FloatingActionButton.extended(
              heroTag: 'pantry_fab',
              backgroundColor: sweep.ctaWarm,
              foregroundColor: sweep.onCtaWarm,
              elevation: 2,
              highlightElevation: 3,
              shape: const StadiumBorder(),
              onPressed: () {
                _unfocus();
                AppHaptics.light();
                showAddEntryChooser(context);
              },
              icon: const Icon(AppIcons.add, size: 20),
              label: Text(
                l10n.pantryAddIngredient,
                style: context.text.labelLarge?.copyWith(
                  color: sweep.onCtaWarm,
                  fontWeight: FontWeight.w700,
                ),
              ),
            )
          : null,
      bottomNavigationBar: showMultiBar
          ? _MultiSelectBottomBar(
              selectedCount: _selectedIds.length,
              deleting: _deleting,
              showPromptInput: _showPromptInput,
              promptController: _promptController,
              onTogglePrompt: () =>
                  setState(() => _showPromptInput = !_showPromptInput),
              onPromptChanged: () => setState(() {}),
              onClearSelection: _clearSelection,
              onDeleteSelected: () => _deleteSelected(selectedItems),
              onFindRecipes: cookableSelected.isEmpty
                  ? null
                  : () {
                      _unfocus();
                      final prompt = _promptController.text.trim();
                      context.push(
                        '${Routes.pantry}/${Routes.cookableRecipes}',
                        extra: (items: cookableSelected, prompt: prompt),
                      );
                    },
            )
          : null,
      body: Column(
        children: [
          AppPageHeader(
            title: l10n.pantryTitle,
            subtitle: totalCount > 0 ? subtitleText : null,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppHeaderIconButton(
                  icon: AppIcons.check,
                  selected: _selectionMode || _selectedIds.isNotEmpty,
                  tooltip: isVi ? 'Chọn nhiều' : 'Select multiple',
                  onTap: () {
                    _unfocus();
                    setState(() {
                      if (_selectionMode || _selectedIds.isNotEmpty) {
                        _selectedIds.clear();
                        _selectionMode = false;
                        _showPromptInput = false;
                      } else {
                        _selectionMode = true;
                      }
                    });
                  },
                ),
                const SizedBox(width: Gap.xs),
                AppHeaderIconButton(
                  icon: AppIcons.history,
                  tooltip: isVi ? 'Lịch sử biến động kho' : 'Inventory history',
                  onTap: () {
                    _unfocus();
                    context.push(Routes.inventoryLedger);
                  },
                ),
                const SizedBox(width: Gap.xs),
                AppHeaderIconButton(
                  icon: AppIcons.sort,
                  selected: filter.sort != PantrySort.priority,
                  tooltip: isVi ? 'Sắp xếp' : 'Sort',
                  onTap: () => _showSortSheet(filter.sort),
                ),
              ],
            ),
            bottom: AppSearchField(
              hintText: l10n.pantrySearchHint,
              onChanged: (q) => ref
                  .read(pantryFilterControllerProvider.notifier)
                  .setQuery(q),
            ),
          ),
          if (widget.healthFilter != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.xs),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: InputChip(
                  label: Text(
                    widget.healthFilter == Routes.overdueFilter
                        ? l10n.reviewOverdueBatches
                        : widget.healthFilter == PantryHealth.expired.name
                        ? l10n.homeCheckExpired
                        : widget.healthFilter == PantryHealth.soon.name
                        ? l10n.pantrySectionNear
                        : PantryHealth.values
                                  .where((b) => b.name == widget.healthFilter)
                                  .firstOrNull
                                  ?.label ??
                              'Tất cả',
                  ),
                  onDeleted: () => context.go(Routes.pantry),
                ),
              ),
            ),
          TierSegmentedControl(
            selected: filter.tier,
            cookedOnly: filter.cookedOnly,
            cookedCount:
                allItems.where((i) => i.source == PantrySource.cooked).length,
            onCooked: () {
              ref.read(pantryFilterControllerProvider.notifier).showCooked();
              if (widget.healthFilter != null) context.go(Routes.pantry);
            },
            counts: counts,
            onSelected: (t) {
              ref.read(pantryFilterControllerProvider.notifier).setTier(t);
              if (widget.healthFilter != null) context.go(Routes.pantry);
            },
          ),
          if (_selectionMode && _selectedIds.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.xs, Gap.lg, 0),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: Gap.md,
                  vertical: Gap.xs,
                ),
                decoration: BoxDecoration(
                  color: cs.primaryContainer.withValues(alpha: 0.6),
                  borderRadius: Radii.brMd,
                  border: Border.all(
                    color: cs.primary.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(AppIcons.check, size: 15, color: cs.primary),
                    const SizedBox(width: Gap.xs),
                    Expanded(
                      child: Text(
                        isVi
                            ? 'Chạm nguyên liệu để chọn nấu hoặc xóa'
                            : 'Tap ingredients to cook with or delete',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodySmall?.copyWith(
                          color: cs.onPrimaryContainer,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 32),
                        padding: const EdgeInsets.symmetric(horizontal: Gap.xs),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: _clearSelection,
                      child: Text(
                        l10n.commonCancel,
                        style: context.text.labelMedium?.copyWith(
                          color: cs.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Gap.gapXs,
          Expanded(
            child: RefreshIndicator(
              color: cs.primary,
              onRefresh: () async {
                try {
                  await ref
                      .read(pantryListControllerProvider.notifier)
                      .refresh();
                } catch (_) {
                  // AsyncValueWidget owns the error and retry UI.
                }
              },
              child: AsyncValueWidget<List<PantryItem>>(
                value: listAsync,
                onRetry: () => ref.invalidate(pantryListControllerProvider),
                data: (_) => _PantryList(
                  healthFilter: widget.healthFilter,
                  selectedIds: _selectedIds,
                  selectionMode: _selectionMode,
                  onToggleSelect: _toggleSelect,
                  onBeforeNavigate: _unfocus,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MultiSelectBottomBar extends StatelessWidget {
  const _MultiSelectBottomBar({
    required this.selectedCount,
    required this.deleting,
    required this.showPromptInput,
    required this.promptController,
    required this.onTogglePrompt,
    required this.onPromptChanged,
    required this.onClearSelection,
    required this.onDeleteSelected,
    required this.onFindRecipes,
  });

  final int selectedCount;
  final bool deleting;
  final bool showPromptInput;
  final TextEditingController promptController;
  final VoidCallback onTogglePrompt;
  final VoidCallback onPromptChanged;
  final VoidCallback onClearSelection;
  final VoidCallback onDeleteSelected;
  final VoidCallback? onFindRecipes;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final sweep = context.sweep;
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final hasPrompt = showPromptInput || promptController.text.isNotEmpty;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: cs.surfaceContainerLowest,
        border: Border(top: BorderSide(color: sweep.hairline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Gap.md, Gap.xs, Gap.md, Gap.sm),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showPromptInput) ...[
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: promptController,
                        style: context.text.bodyMedium,
                        decoration: InputDecoration(
                          hintText: 'Yêu cầu món (VD: ít dầu mỡ, món canh...)',
                          prefixIcon: Icon(
                            AppIcons.suggestions,
                            size: 18,
                            color: cs.primary,
                          ),
                          suffixIcon: promptController.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(AppIcons.close, size: 16),
                                  onPressed: () {
                                    promptController.clear();
                                    onPromptChanged();
                                  },
                                )
                              : null,
                          isDense: true,
                        ),
                        onChanged: (_) => onPromptChanged(),
                      ),
                    ),
                    const SizedBox(width: Gap.xs),
                    IconButton(
                      icon: const Icon(AppIcons.close, size: 18),
                      tooltip: 'Đóng',
                      onPressed: onTogglePrompt,
                    ),
                  ],
                ),
                const SizedBox(height: Gap.xs),
              ],
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: Gap.xs,
                      children: [
                        Text(
                          'Đã chọn $selectedCount',
                          style: context.text.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        TextButton(
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: Gap.xs,
                            ),
                          ),
                          onPressed: deleting ? null : onClearSelection,
                          child: const Text('Bỏ chọn'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: Gap.xs),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(
                        horizontal: Gap.sm,
                        vertical: Gap.xs,
                      ),
                      side: BorderSide(
                        color: hasPrompt ? cs.primary : sweep.hairline,
                      ),
                      backgroundColor: hasPrompt
                          ? cs.primaryContainer.withValues(alpha: 0.4)
                          : null,
                    ),
                    onPressed: deleting ? null : onTogglePrompt,
                    icon: Icon(
                      AppIcons.suggestions,
                      size: 16,
                      color: cs.primary,
                    ),
                    label: Text(
                      'Yêu cầu AI',
                      style: context.text.labelMedium?.copyWith(
                        color: cs.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Gap.xs),
              Row(
                children: [
                  Expanded(
                    flex: 4,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: cs.error,
                        side: BorderSide(
                          color: cs.error.withValues(alpha: 0.4),
                        ),
                        minimumSize: const Size(0, kMinTapTarget),
                        padding: const EdgeInsets.symmetric(horizontal: Gap.sm),
                        shape: const RoundedRectangleBorder(
                          borderRadius: Radii.brMd,
                        ),
                      ),
                      onPressed: deleting ? null : onDeleteSelected,
                      icon: deleting
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: cs.error,
                              ),
                            )
                          : const Icon(AppIcons.trash, size: 17),
                      label: Text(
                        isVi ? 'Xóa ($selectedCount)' : 'Delete ($selectedCount)',
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(width: Gap.sm),
                  Expanded(
                    flex: 6,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, kMinTapTarget),
                        padding: const EdgeInsets.symmetric(horizontal: Gap.sm),
                        backgroundColor: sweep.ctaWarm,
                        foregroundColor: sweep.onCtaWarm,
                        shape: const RoundedRectangleBorder(
                          borderRadius: Radii.brMd,
                        ),
                      ),
                      onPressed: deleting ? null : onFindRecipes,
                      icon: const Icon(AppIcons.cook, size: 18),
                      label: const Text(
                        'Xem công thức',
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
      ),
    );
  }
}

class _PantryList extends ConsumerWidget {
  const _PantryList({
    required this.selectedIds,
    required this.selectionMode,
    required this.onToggleSelect,
    required this.onBeforeNavigate,
    this.healthFilter,
  });

  final String? healthFilter;
  final Set<String> selectedIds;
  final bool selectionMode;
  final ValueChanged<String> onToggleSelect;
  final VoidCallback onBeforeNavigate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final sorted = ref.watch(pantryListViewProvider);
    final bucket = PantryHealth.values
        .where((b) => b.name == healthFilter)
        .firstOrNull;
    // A health filter selects batches, not all siblings of a matching ingredient.
    final threshold = ref.watch(appConfigProvider).nearExpiryDays;
    final items = healthFilter == Routes.overdueFilter
        ? sorted.where((item) => item.overdueInStock).toList()
        : bucket == null
            ? sorted
            : sorted.where((i) => PantryHealth.of(i, threshold: threshold) == bucket).toList();

    if (items.isEmpty) {
      final filtering = ref.watch(pantryFilterControllerProvider);
      final anyItems =
          (ref.watch(pantryListControllerProvider).asData?.value ?? [])
              .isNotEmpty;
      return EmptyState(
        illustrationAsset: anyItems
            ? 'assets/illustrations/empty_search.svg'
            : 'assets/illustrations/empty_pantry.svg',
        title: anyItems ? l10n.pantryNoResults : l10n.pantryEmptyTitle,
        message: anyItems ? l10n.pantryNoResultsBody : l10n.pantryEmptyBody,
        icon: anyItems ? AppIcons.search : AppIcons.leaf,
        actionLabel:
            !filtering.cookedOnly &&
                filtering.tier == null &&
                filtering.query.isEmpty
            ? l10n.pantryAddIngredient
            : null,
        onAction: () {
          onBeforeNavigate();
          showAddEntryChooser(context);
        },
      );
    }

    // Never add an expired quantity into a usable balance, and group all
    // lots of the same ingredient together regardless of unit (e.g. g + kg).
    final lots = <(String, bool), List<PantryItem>>{};
    final spoiled = <List<PantryItem>>[];
    for (final item in items) {
      if (item.freshCheckSpoiled) {
        spoiled.add([item]);
        continue;
      }
      final expired = item.pastDeadline;
      (lots[(pantryIdentity(item), expired)] ??= []).add(item);
    }
    final expired = <List<PantryItem>>[];
    final near = <List<PantryItem>>[];
    final rest = <List<PantryItem>>[];
    for (final entry in lots.entries) {
      final group = entry.value;
      if (entry.key.$2) {
        expired.add(group);
      } else if (group.any((i) => isRescueBatch(i, threshold: threshold))) {
        near.add(group);
      } else {
        rest.add(group);
      }
    }
    final rows = <({String? heading, int count, List<PantryItem>? group})>[];
    void section(String title, List<List<PantryItem>> batches) {
      if (batches.isEmpty) return;
      rows.add((heading: title, count: batches.length, group: null));
      for (final group in batches) {
        rows.add((heading: null, count: 0, group: group));
      }
    }

    section(l10n.spoiledBatch, spoiled);
    section(l10n.pastExpiry, expired);
    section(l10n.pantrySectionNear, near);
    section(
      spoiled.isEmpty && expired.isEmpty && near.isEmpty
          ? l10n.pantrySectionAll
          : l10n.pantrySectionRest,
      rest,
    );
    return ListView.builder(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, 104),
      itemCount: rows.length,
      itemBuilder: (context, index) {
        final row = rows[index];
        if (row.group != null) return _group(context, ref, row.group!);
        return Padding(
          padding: const EdgeInsets.fromLTRB(2, Gap.sm, 2, Gap.xs),
          child: _PantrySectionBar(title: row.heading!, count: row.count),
        );
      },
    );
  }

  Widget _group(BuildContext context, WidgetRef ref, List<PantryItem> lots) {
    if (lots.length == 1) return _row(context, ref, lots.single);
    final first = lots.first;
    return PantryGroupCard(
      key: PageStorageKey((pantryIdentity(first), first.pastDeadline)),
      lots: lots,
      initiallyExpanded: lots.any((i) => selectedIds.contains(i.id)),
      lotBuilder: (lot) => _row(context, ref, lot),
    );
  }

  Widget _row(BuildContext context, WidgetRef ref, PantryItem item) {
    final l10n = context.l10n;
    final sweep = context.sweep;
    if (!item.usable) {
      return ListTile(
        leading: Icon(AppIcons.warning, color: sweep.expired.fg),
        title: Text(item.name),
        subtitle: Text('${item.displayQuantity(l10n)} · ${item.storageTier.shortLabel(l10n)} · ${item.freshCheckSpoiled ? l10n.spoiledBatch : l10n.pastExpiry}'),
        trailing: const Icon(AppIcons.chevronRight),
        onTap: () => context.push('${Routes.pantry}/item/${item.id}'),
      );
    }
    final isSelected = selectedIds.contains(item.id);
    final multiSelectActive = selectionMode || selectedIds.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.xs),
      child: Dismissible(
        key: ValueKey('pantry-row-${item.id}'),
        direction: multiSelectActive
            ? DismissDirection.none
            : DismissDirection.horizontal,
        background: Container(
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: Gap.md),
          decoration: BoxDecoration(
            color: context.colors.primaryContainer,
            borderRadius: Radii.brLg,
          ),
          child: Row(
            children: [
              Icon(
                AppIcons.filter,
                size: 18,
                color: context.colors.onPrimaryContainer,
              ),
              const SizedBox(width: Gap.xs),
              Text(
                l10n.pantrySwipeAdjust,
                style: context.text.labelMedium?.copyWith(
                  color: context.colors.onPrimaryContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        secondaryBackground: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.symmetric(horizontal: Gap.md),
          decoration: BoxDecoration(
            color: sweep.successBg,
            borderRadius: Radii.brLg,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(
                l10n.pantrySwipeConsume,
                style: context.text.labelMedium?.copyWith(
                  color: sweep.successFg,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: Gap.xs),
              Icon(AppIcons.check, size: 18, color: sweep.successFg),
            ],
          ),
        ),
        confirmDismiss: (direction) async {
          if (direction == DismissDirection.startToEnd) {
            AppHaptics.selection();
            if (context.mounted) {
              await AdjustQuantitySheet.show(context, item);
            }
            return false;
          }
          AppHaptics.medium();
          try {
            final notifier = ref.read(pantryListControllerProvider.notifier);
            await notifier.consume(item.id, quantityUsed: item.quantity);
            AppHaptics.success();
            if (context.mounted) {
              final messenger = ScaffoldMessenger.of(context);
              final isVi = Localizations.localeOf(context).languageCode == 'vi';
              final shoppingNotifier = ref.read(
                shoppingListControllerProvider.notifier,
              );
              messenger
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(
                    behavior: SnackBarBehavior.floating,
                    duration: const Duration(seconds: 5),
                    content: Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.pantryConsumedAll(item.name),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        TextButton(
                          style: TextButton.styleFrom(
                            foregroundColor: context.colors.inversePrimary,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: const Size(0, 36),
                          ),
                          onPressed: () {
                            AppHaptics.selection();
                            messenger.hideCurrentSnackBar();
                            shoppingNotifier.addManualItem(
                              ShoppingListItemDraft(
                                name: item.name,
                                quantity: item.quantity,
                                unit: item.unit,
                              ),
                            );
                            if (context.mounted) {
                              AppSnack.show(
                                context,
                                isVi
                                    ? 'Đã thêm "${item.name}" vào giỏ mua sắm'
                                    : 'Added "${item.name}" to shopping list',
                              );
                            }
                          },
                          child: Text(isVi ? 'Mua lại' : 'Buy again'),
                        ),
                        TextButton(
                          style: TextButton.styleFrom(
                            foregroundColor: context.colors.inversePrimary,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: const Size(0, 36),
                          ),
                          onPressed: () {
                            messenger.hideCurrentSnackBar();
                            notifier.add(
                              PantryItemDraft(
                                name: item.name,
                                category: item.category,
                                quantity: item.quantity,
                                unit: item.unit,
                                storageTier: item.storageTier,
                                source: item.source,
                                ingredientId: item.ingredientId,
                                packedDate: item.packedDate,
                                expiryDate: item.expiryDate,
                                referenceShelfLifeDays:
                                    item.referenceShelfLifeDays,
                                priceVnd: item.priceVnd,
                              ),
                            );
                          },
                          child: Text(l10n.commonUndo),
                        ),
                      ],
                    ),
                  ),
                );
            }
            return true;
          } catch (_) {
            if (context.mounted) {
              AppSnack.show(context, l10n.pantryUpdateFailed);
            }
            return false;
          }
        },
        child: PantryItemTile(
          item: item,
          selected: isSelected,
          selectionMode: selectionMode,
          onSelectedChanged: (_) => onToggleSelect(item.id),
          onTap: multiSelectActive
              ? () => onToggleSelect(item.id)
              : () {
                  onBeforeNavigate();
                  context.push('${Routes.pantry}/item/${item.id}');
                },
        ),
      ),
    );
  }
}

class _PantrySectionBar extends StatelessWidget {
  const _PantrySectionBar({required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    final sweep = context.sweep;
    return Row(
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
          '$count',
          style: context.text.labelMedium?.copyWith(
            color: sweep.textTertiary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
