// lib/features/ingest/presentation/widgets/parsed_item_row.dart
// One parsed-item row on the receipt / voice review lists (I-05 / I-07).

import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/widgets/ingredient_thumbnail.dart';
import 'package:sweepfood/features/ingest/domain/entities/parsed_item_draft.dart';

/// Editable summary row for one [ParsedItemDraft].
///
/// * [onToggle] non-null → a leading checkbox (receipt multi-select).
/// * [selected] dims the row when `false`.
/// * [onEdit] / [onDelete] add trailing actions.
/// * [unsupported] marks a food the smart parser did not recognize: red border
///   and a small "not supported" message under the row.
class ParsedItemRow extends StatelessWidget {
  const ParsedItemRow({
    required this.item,
    this.selected = true,
    this.onToggle,
    this.onEdit,
    this.onCrop,
    this.onDelete,
    this.unsupported = false,
    this.showMissingQuantity = false,
    super.key,
  });

  final ParsedItemDraft item;
  final bool selected;
  final VoidCallback? onToggle;
  final VoidCallback? onEdit;
  final VoidCallback? onCrop;
  final VoidCallback? onDelete;
  final bool unsupported;
  final bool showMissingQuantity;

  @override
  Widget build(BuildContext context) {
    final sweep = context.sweep;
    final qty = item.quantity == item.quantity.roundToDouble()
        ? item.quantity.round().toString()
        : item.quantity.toStringAsFixed(1);
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final isEstimatedPhotoQty =
        showMissingQuantity && item.quantity > 0 && item.photoConfidence != null;
    final quantityText = showMissingQuantity && item.quantity <= 0
        ? context.l10n.fridgeReviewMissingQuantity
        : isEstimatedPhotoQty
        ? '~$qty ${item.unit.label} (${isVi ? 'ước lượng' : 'est.'})'
        : '$qty ${item.unit.label}';
    final subtitle = [
      quantityText,
      item.storageTier.shortLabel(context.l10n),
      if (item.category.trim().isNotEmpty) item.category.trim(),
    ].join(' · ');

    final card = Material(
      color: context.colors.surfaceContainerLowest,
      borderRadius: Radii.brMd,
      child: InkWell(
        onTap: onToggle == null
            ? null
            : () {
                AppHaptics.selection();
                onToggle!();
              },
        borderRadius: Radii.brMd,
        child: Container(
          padding: const EdgeInsets.all(Gap.sm),
          decoration: BoxDecoration(
            borderRadius: Radii.brMd,
            border: Border.all(
              color: unsupported
                  ? context.colors.error
                  : selected
                  ? context.colors.primary
                  : sweep.hairline,
              width: unsupported || selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              if (onToggle != null) ...[
                _Checkbox(selected: selected, hairline: sweep.hairline),
                const SizedBox(width: Gap.sm),
              ],
              if (onCrop != null) ...[
                Tooltip(
                  message: '${context.l10n.fridgeCropTitle} · ${item.name}',
                  child: InkWell(
                    onTap: onCrop,
                    borderRadius: Radii.brMd,
                    child: SizedBox.square(
                      dimension: kMinTapTarget,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          IngredientThumbnail(
                            mediaUrl: item.mediaUrl,
                            fallback: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: Radii.brMd,
                                color: context.colors.primaryContainer,
                              ),
                              child: Icon(Icons.add_photo_alternate_outlined,
                                  color: context.colors.onPrimaryContainer),
                            ),
                          ),
                          if (item.mediaUrl != null)
                            Align(
                              alignment: Alignment.bottomRight,
                              child: CircleAvatar(
                                radius: 10,
                                backgroundColor: context.colors.surface,
                                child: Icon(Icons.crop, size: 14, color: context.colors.primary),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: Gap.xs),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name.isEmpty ? context.l10n.scanNoName : item.name,
                      style: context.text.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: selected
                            ? context.colors.onSurface
                            : sweep.textTertiary,
                      ),
                      maxLines: onCrop == null ? 1 : 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: context.text.bodySmall?.copyWith(
                        color: sweep.textTertiary,
                        fontSize: 11,
                      ),
                      maxLines: onCrop == null ? 1 : 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (item.photoConfidence == 'LOW')
                      Text(context.l10n.fridgeAiUnsure, style: context.text.labelSmall?.copyWith(color: sweep.soon.fg)),
                    if (item.photoNote?.isNotEmpty == true)
                      Text(item.photoNote!, style: context.text.bodySmall?.copyWith(color: sweep.textSecondary)),
                  ],
                ),
              ),
              if (item.isExpiryWarn) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: sweep.soon.bg,
                    borderRadius: BorderRadius.circular(Radii.pill),
                  ),
                  child: Text(
                    context.l10n.scanNeedsCheckShort,
                    style: context.text.labelSmall?.copyWith(
                      letterSpacing: 0,
                      color: sweep.soon.fg,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: Gap.xs),
              ],
              if (onEdit != null)
                IconButton(
                  tooltip: context.l10n.commonEdit,
                  constraints: const BoxConstraints(
                    minWidth: kMinTapTarget,
                    minHeight: kMinTapTarget,
                  ),
                  icon: Icon(
                    AppIcons.edit,
                    size: 18,
                    color: sweep.textTertiary,
                  ),
                  onPressed: onEdit,
                ),
              if (onDelete != null)
                IconButton(
                  tooltip: context.l10n.commonDelete,
                  constraints: const BoxConstraints(
                    minWidth: kMinTapTarget,
                    minHeight: kMinTapTarget,
                  ),
                  icon: Icon(
                    AppIcons.close,
                    size: 18,
                    color: sweep.textTertiary,
                  ),
                  onPressed: onDelete,
                ),
            ],
          ),
        ),
      ),
    );
    if (!unsupported) return card;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        card,
        Padding(
          padding: const EdgeInsets.fromLTRB(Gap.sm, 4, Gap.sm, 0),
          child: Text(
            context.l10n.ingredientUnsupportedRetry,
            style: context.text.bodySmall?.copyWith(
              color: context.colors.error,
            ),
          ),
        ),
      ],
    );
  }
}

class _Checkbox extends StatelessWidget {
  const _Checkbox({required this.selected, required this.hairline});

  final bool selected;
  final Color hairline;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: AppMotion.resolve(context, context.motion.fast),
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        color: selected
            ? context.colors.primary
            : context.colors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(6),
        border: selected ? null : Border.all(color: hairline, width: 1.5),
      ),
      child: selected
          ? Icon(AppIcons.check, size: 16, color: context.colors.onPrimary)
          : null,
    );
  }
}
