import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/app/theme/app_typography.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/utils/extensions/date_time_x.dart';
import 'package:sweepfood/core/widgets/app_dialog.dart';
import 'package:sweepfood/core/widgets/app_page_header.dart';
import 'package:sweepfood/core/widgets/app_snackbar.dart';
import 'package:sweepfood/core/widgets/empty_state.dart';
import 'package:sweepfood/core/widgets/ingredient_thumbnail.dart';
import 'package:sweepfood/core/widgets/secondary_button.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item.dart';
import 'package:sweepfood/features/pantry/presentation/controllers/pantry_item_controller.dart';
import 'package:sweepfood/features/pantry/presentation/controllers/pantry_list_controller.dart';
import 'package:sweepfood/features/pantry/presentation/widgets/adjust_quantity_sheet.dart';
import 'package:sweepfood/features/pantry/presentation/widgets/fresh_check_sheet.dart';
import 'package:sweepfood/features/suggestions/presentation/controllers/suggestion_list_controller.dart';
import 'package:sweepfood/shared/domain/expiry_status.dart';

/// K-02 — Chi tiết nguyên liệu: light M3 header (Delete safely inside overflow
/// menu), accurate freshness gauge card, storage info, and quick actions.
class PantryItemDetailScreen extends ConsumerStatefulWidget {
  const PantryItemDetailScreen({required this.itemId, super.key});

  final String itemId;

  @override
  ConsumerState<PantryItemDetailScreen> createState() =>
      _PantryItemDetailScreenState();
}

class _PantryItemDetailScreenState
    extends ConsumerState<PantryItemDetailScreen> {
  bool _busy = false;

  Future<void> _consumeAll(PantryItem item) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final consumedMsg = context.l10n.pantryConsumedAll(item.name);
    final failedMsg = context.l10n.pantryUpdateFailed;
    setState(() => _busy = true);
    try {
      await ref
          .read(pantryListControllerProvider.notifier)
          .consume(item.id, quantityUsed: item.quantity);
      if (!mounted) return;
      context.pop();
      messenger?.showSnackBar(SnackBar(content: Text(consumedMsg)));
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      AppSnack.show(context, failedMsg);
    }
  }

  Future<void> _discard(PantryItem item) async {
    if (_busy) return;
    final l10n = context.l10n;
    final confirmed = await showAppConfirmDialog(
      context,
      title: l10n.discardBatch,
      message: l10n.discardBatchBody(item.displayQuantity(l10n), item.name),
      confirmLabel: l10n.discardBatch,
      cancelLabel: l10n.commonCancel,
      destructive: true,
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(pantryListControllerProvider.notifier).discard(item.id);
      if (!mounted) return;
      AppSnack.show(context, l10n.batchDiscarded);
      context.pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      AppSnack.show(context, l10n.pantryUpdateFailed);
    }
  }

  Future<void> _delete(PantryItem item) async {
    final l10n = context.l10n;
    final confirmed = await showAppConfirmDialog(
      context,
      title: l10n.pantryDeleteTitle,
      message: l10n.pantryDeleteBody(item.name),
      confirmLabel: l10n.commonDelete,
      cancelLabel: l10n.commonCancel,
      destructive: true,
    );
    if (confirmed != true || !mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final deletedMsg = l10n.pantryDeleted(item.name);
    final failedMsg = l10n.pantryDeleteFailed;
    setState(() => _busy = true);
    try {
      await ref.read(pantryListControllerProvider.notifier).delete(item.id);
      if (!mounted) return;
      context.pop();
      messenger?.showSnackBar(SnackBar(content: Text(deletedMsg)));
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      AppSnack.show(context, failedMsg);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cs = context.colors;
    final item = ref.watch(pantryItemByIdProvider(widget.itemId));

    if (item == null) {
      return SurfaceSystemOverlay(
        child: Scaffold(
          backgroundColor: cs.surface,
          body: Column(
            children: [
              AppPageHeader(showBack: true, title: l10n.pantryTitle),
              Expanded(
                child: EmptyState(
                  illustrationAsset: 'assets/illustrations/empty_search.svg',
                  title: l10n.pantryNotFoundTitle,
                  message: l10n.pantryNotFoundBody,
                  icon: AppIcons.archive,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return SurfaceSystemOverlay(
      child: Scaffold(
        backgroundColor: cs.surface,
        body: Column(
          children: [
            AppPageHeader(
              showBack: true,
              title: l10n.pantryTitle,
              actions: [
                AppHeaderIconButton(
                  icon: AppIcons.edit,
                  tooltip: l10n.commonEdit,
                  onTap: _busy || item.freshCheckSpoiled
                      ? null
                      : () => context.push(
                          '${Routes.pantry}/add',
                          extra: item.id,
                        ),
                ),
                PopupMenuButton<String>(
                  tooltip: l10n.pantryDeleteMenu,
                  enabled: !_busy,
                  icon: Icon(AppIcons.moreVertical, color: cs.onSurface),
                  onSelected: (v) {
                    if (v == 'delete') {
                      if (item.usable) { _delete(item); } else { _discard(item); }
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(AppIcons.trash, size: 18, color: cs.error),
                          const SizedBox(width: Gap.sm),
                          Text(
                            item.usable ? l10n.pantryDeleteMenu : l10n.discardBatch,
                            style: TextStyle(color: cs.error),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  Gap.lg,
                  Gap.xs,
                  Gap.lg,
                  Gap.xxl,
                ),
                children: [
                  _FreshnessSummaryCard(
                    item: item,
                    onFreshCheck: () async {
                      final discard = await FreshCheckSheet.show(context, item);
                      if (discard == true && mounted) await _discard(item);
                    },
                  ),
                  Gap.gapLg,
                  _StorageInfoGroup(item: item),
                  Gap.gapLg,
                  _QuickActionsGroup(
                    onFindDishes:
                        item.source == PantrySource.cooked || !item.usable
                        ? null
                        : () {
                            AppHaptics.selection();
                            ref
                                .read(
                                  suggestionFilterControllerProvider.notifier,
                                )
                                .setPrompt(
                                  item.name,
                                  ingredientId: item.ingredientId,
                                );
                            context.go(Routes.suggestions);
                          },
                    onHistory: () {
                      AppHaptics.selection();
                      context.push(
                        '${Routes.inventoryLedger}?batchId=${item.id}',
                        extra: item.name,
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: !item.usable
            ? SafeArea(
                minimum: const EdgeInsets.all(Gap.md),
                child: FilledButton.icon(
                  icon: const Icon(AppIcons.trash),
                  onPressed: _busy ? null : () => _discard(item),
                  label: Text(l10n.discardBatch),
                ),
              )
            : _ActionBar(
          busy: _busy,
          onAdjust: () => AdjustQuantitySheet.show(context, item),
          onConsumeAll: () => _consumeAll(item),
        ),
      ),
    );
  }
}

class _FreshnessSummaryCard extends StatelessWidget {
  const _FreshnessSummaryCard({required this.item, required this.onFreshCheck});

  final PantryItem item;
  final VoidCallback onFreshCheck;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sweep = context.sweep;
    final cs = context.colors;

    final days = item.daysUntilExpiry;
    final isExpired = item.pastDeadline || item.freshCheckSpoiled;
    final level = item.expiryLevel;
    final colors = sweep.expiry(level);
    final progress = isExpired ? 0.0 : _freshnessFraction(days, item.referenceShelfLifeDays);

    final statusLabel = item.freshCheckSpoiled ? l10n.spoiledBatch
        : item.pastDeadline && days == 0 ? l10n.pastExpiry : switch (days) {
      null => 'Chưa có hạn dùng',
      final d when d < 0 => 'Quá hạn ${-d} ngày',
      0 => 'Hết hạn hôm nay',
      final d => 'Còn $d ngày',
    };

    final metaParts = <String>[
      item.displayQuantity(l10n),
      item.storageTier.shortLabel(l10n),
      if (item.expiryDate != null) 'HSD ${item.expiryDate!.ddMM}',
    ];

    return Material(
      color: cs.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: Radii.brLg,
        side: BorderSide(color: sweep.hairline),
      ),
      child: Padding(
        padding: const EdgeInsets.all(Gap.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: 80,
              height: 80,
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: progress),
                duration: AppMotion.resolve(
                  context,
                  const Duration(milliseconds: 500),
                ),
                curve: AppMotion.resolveCurve(context, Curves.easeOutCubic),
                builder: (context, animatedProgress, child) => CustomPaint(
                  painter: _FreshnessRingPainter(
                    progress: animatedProgress,
                    trackColor: sweep.subtleFill,
                    arcColor: colors.fg,
                  ),
                  child: child,
                ),
                child: Center(
                  child: isExpired
                      ? Icon(AppIcons.warning, size: 28, color: colors.fg)
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              days == null ? '—' : '$days',
                              style: AppTypography.tabular(
                                context.text.titleLarge?.copyWith(
                                  color: colors.fg,
                                  fontWeight: FontWeight.w800,
                                  height: 1.0,
                                ),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              days == null
                                  ? 'HSD'
                                  : (days == 0 ? 'Hôm nay' : 'ngày'),
                              style: context.text.labelSmall?.copyWith(
                                color: sweep.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
            const SizedBox(width: Gap.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (item.mediaUrl != null)
                    IngredientThumbnail(
                      mediaUrl: item.mediaUrl,
                      size: 64,
                      fallback: const SizedBox.shrink(),
                    ),
                  if (item.mediaUrl != null) Gap.gapXs,
                  Text(
                    item.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    metaParts.join(' · '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodySmall?.copyWith(
                      color: sweep.textSecondary,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: Gap.xs),
                  Wrap(
                    spacing: Gap.xs,
                    runSpacing: Gap.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: colors.bg,
                          borderRadius: BorderRadius.circular(Radii.pill),
                        ),
                        child: Text(
                          statusLabel,
                          style: context.text.labelSmall?.copyWith(
                            color: colors.fg,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0,
                          ),
                        ),
                      ),
                      if (item.freshCheckSpoiled)
                        Text(l10n.spoiledBatchReason, style: context.text.bodySmall),
                      if (!item.freshCheckSpoiled && item.source != PantrySource.cooked)
                        ActionChip(
                          avatar: Icon(
                            AppIcons.shield,
                            size: 15,
                            color: cs.primary,
                          ),
                          label: const Text('Kiểm tra độ tươi'),
                          onPressed: () {
                            AppHaptics.selection();
                            onFreshCheck();
                          },
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static double _freshnessFraction(int? days, int? refDays) {
    if (days == null) return 0.0;
    if (days < 0) return 1.0;
    if (days == 0) return 0.12;
    final maxDays = (refDays != null && refDays > 0) ? refDays : 14;
    return (days / maxDays).clamp(0.14, 1.0);
  }
}

class _FreshnessRingPainter extends CustomPainter {
  const _FreshnessRingPainter({
    required this.progress,
    required this.trackColor,
    required this.arcColor,
  });

  final double progress;
  final Color trackColor;
  final Color arcColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - 7) / 2;
    const stroke = 6.0;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );

    if (progress <= 0) return;

    final sweepAngle = 2 * math.pi * progress.clamp(0.05, 1.0);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      sweepAngle,
      false,
      Paint()
        ..color = arcColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _FreshnessRingPainter old) =>
      old.progress != progress ||
      old.trackColor != trackColor ||
      old.arcColor != arcColor;
}

class _StorageInfoGroup extends StatelessWidget {
  const _StorageInfoGroup({required this.item});

  final PantryItem item;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sweep = context.sweep;
    final cs = context.colors;
    final level = item.expiryLevel;
    final expiryColor = switch (level) {
      ExpiryLevel.expired => sweep.expired.fg,
      ExpiryLevel.critical => sweep.ctaWarm,
      ExpiryLevel.soon => sweep.soon.fg,
      ExpiryLevel.ok => cs.onSurface,
    };

    final rows = <(IconData, String, String, Color?)>[
      (
        AppIcons.scale,
        l10n.pantryStatQuantity,
        item.displayQuantity(l10n),
        null,
      ),
      (
        AppIcons.calendar,
        l10n.pantryStatExpiry,
        item.expiryDate?.ddMMyyyy ?? '—',
        expiryColor,
      ),
      (
        AppIcons.forTier(item.storageTier),
        l10n.pantryDetailLocation,
        item.storageTier.label(l10n),
        null,
      ),
      if (item.category.trim().isNotEmpty)
        (
          AppIcons.forCategory(item.category, fallbackName: item.name),
          'Phân loại',
          item.category.trim(),
          null,
        ),
      (AppIcons.clock, l10n.pantryDetailAdded, item.addedAt.ddMMyyyy, null),
      if (item.packedDate != null)
        (
          AppIcons.calendar,
          l10n.pantryDetailPacked,
          item.packedDate!.ddMMyyyy,
          null,
        ),
      (AppIcons.info, l10n.pantryDetailSource, item.source.label(l10n), null),
      if (item.referenceShelfLifeDays != null)
        (
          AppIcons.timer,
          l10n.pantryDetailShelfRef,
          l10n.daysCount(item.referenceShelfLifeDays!),
          null,
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: Gap.xs + 2),
          child: Text(
            l10n.pantryDetailCardTitle,
            style: context.text.titleSmall?.copyWith(
              color: sweep.textSecondary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Material(
          color: cs.surfaceContainerLowest,
          shape: RoundedRectangleBorder(
            borderRadius: Radii.brLg,
            side: BorderSide(color: sweep.hairline),
          ),
          child: Column(
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0) Divider(height: 1, color: sweep.hairline),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: Gap.md,
                    vertical: 13,
                  ),
                  child: Row(
                    children: [
                      ExcludeSemantics(
                        child: Icon(
                          rows[i].$1,
                          size: 16,
                          color: sweep.textTertiary,
                        ),
                      ),
                      const SizedBox(width: Gap.sm),
                      Expanded(
                        flex: 5,
                        child: Text(
                          rows[i].$2,
                          style: context.text.bodyMedium?.copyWith(
                            color: sweep.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: Gap.sm),
                      Expanded(
                        flex: 4,
                        child: Text(
                          rows[i].$3,
                          textAlign: TextAlign.right,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.tabular(
                            context.text.bodyMedium?.copyWith(
                              color: rows[i].$4 ?? cs.onSurface,
                              fontWeight: FontWeight.w700,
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
      ],
    );
  }
}

class _QuickActionsGroup extends StatelessWidget {
  const _QuickActionsGroup({
    required this.onFindDishes,
    required this.onHistory,
  });

  final VoidCallback? onFindDishes;
  final VoidCallback onHistory;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sweep = context.sweep;
    final cs = context.colors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: Gap.xs + 2),
          child: Text(
            'Hành động nhanh',
            style: context.text.titleSmall?.copyWith(
              color: sweep.textSecondary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Material(
          color: cs.surfaceContainerLowest,
          shape: RoundedRectangleBorder(
            borderRadius: Radii.brLg,
            side: BorderSide(color: sweep.hairline),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              if (onFindDishes != null) ...[
                _ActionGroupRow(
                  icon: AppIcons.cook,
                  label: l10n.pantryFindDishes,
                  onTap: onFindDishes!,
                ),
                Divider(height: 1, color: sweep.hairline),
              ],
              _ActionGroupRow(
                icon: AppIcons.history,
                label: 'Lịch sử biến động kho',
                onTap: onHistory,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ActionGroupRow extends StatelessWidget {
  const _ActionGroupRow({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final sweep = context.sweep;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: kMinTapTarget),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Gap.sm + 4,
            vertical: 12,
          ),
          child: Row(
            children: [
              ExcludeSemantics(
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: cs.primaryContainer,
                    borderRadius: Radii.brSm,
                  ),
                  child: Icon(icon, size: 17, color: cs.primary),
                ),
              ),
              const SizedBox(width: Gap.sm),
              Expanded(
                child: Text(
                  label,
                  style: context.text.bodyMedium?.copyWith(
                    color: cs.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: Gap.xs),
              ExcludeSemantics(
                child: Icon(
                  AppIcons.chevronRight,
                  size: 17,
                  color: sweep.textTertiary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionBar extends StatelessWidget {
  const _ActionBar({
    required this.busy,
    required this.onAdjust,
    required this.onConsumeAll,
  });

  final bool busy;
  final VoidCallback onAdjust;
  final VoidCallback onConsumeAll;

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
        minimum: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.sm),
        child: Row(
          children: [
            Expanded(
              child: SecondaryButton(
                label: l10n.pantryAdjust,
                icon: AppIcons.filter,
                onPressed: busy ? null : onAdjust,
              ),
            ),
            const SizedBox(width: Gap.sm),
            Expanded(
              child: SizedBox(
                height: kMinTapTarget,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: sweep.ctaWarm,
                    foregroundColor: sweep.onCtaWarm,
                    elevation: 0,
                    shadowColor: Colors.transparent,
                    shape: const RoundedRectangleBorder(
                      borderRadius: Radii.brLg,
                    ),
                  ),
                  onPressed: busy
                      ? null
                      : () {
                          AppHaptics.medium();
                          onConsumeAll();
                        },
                  icon: busy
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: sweep.onCtaWarm,
                          ),
                        )
                      : const Icon(AppIcons.check, size: 18),
                  label: Text(
                    l10n.pantryConsumeAll,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
