import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/utils/extensions/date_time_x.dart';
import 'package:sweepfood/features/pantry/domain/entities/freshness_estimate.dart';
import 'package:sweepfood/features/pantry/presentation/controllers/freshness_controller.dart';
import 'package:sweepfood/features/pantry/presentation/widgets/freshness_preview_sheet.dart';
import 'package:sweepfood/shared/domain/storage_tier.dart';

/// The three ways an item gets an expiry date, in one place:
///
/// 1. a date read by OCR / ASR (shown, editable),
/// 2. a date typed by the user ("Nhập hạn"),
/// 3. a FreshCheck estimate ("Kiểm tra hạn nhanh") — offered only when the item
///    is matched to a catalog ingredient that FreshCheck supports.
///
/// There is no automatic guess: without any of the three the item stays
/// without an expiry. A manual date and a FreshCheck estimate are mutually
/// exclusive; [onChanged] always receives the resulting pair.
class ExpiryFreshnessRow extends ConsumerWidget {
  const ExpiryFreshnessRow({
    required this.itemName,
    required this.storageTier,
    required this.expiryDate,
    required this.freshness,
    required this.onChanged,
    this.masterIngredientId,
    this.onDiscard,
    this.onStorageTierChanged,
    this.allowFreshness = true,
    this.needsReview = false,
    super.key,
  });

  final String itemName;
  final VoidCallback? onDiscard;
  final ValueChanged<StorageTier>? onStorageTierChanged;
  final StorageTier storageTier;
  final DateTime? expiryDate;
  final FreshnessEstimate? freshness;

  /// Catalog id from the smart parser; `null` hides FreshCheck.
  final String? masterIngredientId;

  /// `false` for editing an already-saved item (assessments run on new items).
  final bool allowFreshness;

  /// The OCR read this date with low confidence.
  final bool needsReview;

  final void Function(DateTime? expiry, FreshnessEstimate? freshness) onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = masterIngredientId;
    final hasAnyExpiry = expiryDate != null || freshness != null;
    // Keep watching the same provider after an unsupported ingredient returns
    // 422. Conditionally dropping the watch on error disposed the autoDispose
    // provider, then the next rebuild recreated it and retried forever.
    final questions = id == null
        ? null
        : ref.watch(freshnessQuestionsProvider(id));
    final freshCheckSupported =
        allowFreshness &&
        id != null &&
        (hasAnyExpiry || questions?.hasValue == true);

    final Widget actionsWidget;
    if (expiryDate != null) {
      actionsWidget = Wrap(
        spacing: Gap.xs,
        runSpacing: Gap.xxs,
        children: [
          InputChip(
            avatar: const Icon(AppIcons.calendar, size: 16),
            label: Text(
              'Hạn: ${expiryDate!.toLocal().ddMMyyyy}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            onPressed: () => _pickDate(context),
            onDeleted: () => onChanged(null, null),
          ),
        ],
      );
    } else if (freshness != null) {
      actionsWidget = Wrap(
        spacing: Gap.xs,
        runSpacing: Gap.xxs,
        children: [
          InputChip(
            avatar: const Icon(AppIcons.shield, size: 16),
            label: Text(
              freshness!.expiresAt.toLocal().ddMMyyyy,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            onPressed: () => _openFreshCheck(context),
            onDeleted: () => onChanged(null, null),
          ),
        ],
      );
    } else if (freshCheckSupported) {
      final largeText = MediaQuery.textScalerOf(context).scale(13) > 17;
      final manualBtn = _ExpiryActionButton(
        icon: AppIcons.calendar,
        label: 'Nhập hạn',
        highlighted: false,
        onTap: () => _pickDate(context),
      );
      final freshCheckBtn = _ExpiryActionButton(
        icon: AppIcons.shield,
        label: 'Kiểm tra hạn nhanh',
        highlighted: true,
        onTap: () => _openFreshCheck(context),
      );
      actionsWidget = largeText
          ? Wrap(
              spacing: Gap.xs,
              runSpacing: Gap.xs,
              children: [manualBtn, freshCheckBtn],
            )
          : Row(
              children: [
                Expanded(flex: 40, child: manualBtn),
                const SizedBox(width: Gap.xs),
                Expanded(flex: 60, child: freshCheckBtn),
              ],
            );
    } else {
      actionsWidget = Align(
        alignment: AlignmentDirectional.centerStart,
        child: _ExpiryActionButton(
          icon: AppIcons.calendar,
          label: 'Nhập hạn',
          highlighted: false,
          onTap: () => _pickDate(context),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('HẠN SỬ DỤNG', style: context.text.labelSmall),
        const SizedBox(height: Gap.xs),
        actionsWidget,
        if (!hasAnyExpiry) ...[
          const SizedBox(height: Gap.xxs),
          Text(
            'Khi nhập kho, ứng dụng ước tính hạn theo thực phẩm và nơi bảo quản. Nếu không có mốc riêng, hạn ước tính là 3 ngày.',
            style: context.text.bodySmall?.copyWith(
              color: context.sweep.textSecondary,
            ),
          ),
        ] else if (needsReview && expiryDate != null) ...[
          const SizedBox(height: Gap.xxs),
          Text(
            'Hạn đọc từ ảnh có thể chưa chính xác — hãy kiểm tra lại.',
            style: context.text.bodySmall?.copyWith(
              color: context.sweep.soon.fg,
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _pickDate(BuildContext context) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: expiryDate ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 10),
    );
    if (picked != null) onChanged(picked.endOfDay, null);
  }

  Future<void> _openFreshCheck(BuildContext context) async {
    final estimate = await FreshnessPreviewSheet.show(
      context,
      masterIngredientId: masterIngredientId!,
      itemName: itemName,
      storageTier: storageTier,
      initialAnswers: freshness?.answers,
      initialOtherAnswers: freshness?.otherAnswers,
      onDiscard: onDiscard,
      onStorageTierChanged: onStorageTierChanged,
    );
    if (estimate != null) onChanged(null, estimate);
  }
}

class _ExpiryActionButton extends StatelessWidget {
  const _ExpiryActionButton({
    required this.icon,
    required this.label,
    required this.highlighted,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool highlighted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final sweep = context.sweep;
    final fg = highlighted ? cs.onPrimaryContainer : cs.onSurface;
    final iconColor = highlighted ? cs.primary : cs.primary;
    final bg = highlighted ? cs.primaryContainer : cs.surfaceContainerLowest;
    final borderColor = highlighted
        ? cs.primary.withValues(alpha: 0.35)
        : sweep.hairline;

    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: Radii.brMd,
        side: BorderSide(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 15, color: iconColor),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.labelMedium?.copyWith(
                      letterSpacing: 0,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: fg,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
