import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/shared/domain/storage_tier.dart';

/// Aligned 2x2 Material 3 storage tier selector (shared across Manual Add,
/// Label Review, and Parsed Item Edit Sheet).
class StorageTierGrid extends StatelessWidget {
  const StorageTierGrid({
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final StorageTier selected;
  final ValueChanged<StorageTier> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cs = context.colors;
    final sweep = context.sweep;
    const tiers = StorageTier.values;

    Widget buildTile(StorageTier tier) {
      final active = tier == selected;
      return Expanded(
        child: Material(
          color: active ? cs.primaryContainer : cs.surface,
          shape: RoundedRectangleBorder(
            borderRadius: Radii.brMd,
            side: BorderSide(color: active ? cs.primary : sweep.hairline),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              AppHaptics.selection();
              onSelected(tier);
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: kMinTapTarget),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: Gap.sm,
                  vertical: Gap.xs,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      active ? AppIcons.check : AppIcons.forTier(tier),
                      size: 16,
                      color: active ? cs.primary : sweep.textSecondary,
                    ),
                    const SizedBox(width: Gap.xs),
                    Flexible(
                      child: Text(
                        tier.shortLabel(l10n),
                        textAlign: TextAlign.center,
                        style: context.text.labelMedium?.copyWith(
                          color: active ? cs.primary : cs.onSurface,
                          fontWeight: active
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        Row(
          children: [
            buildTile(tiers[0]),
            const SizedBox(width: Gap.xs),
            buildTile(tiers[1]),
          ],
        ),
        const SizedBox(height: Gap.xs),
        Row(
          children: [
            buildTile(tiers[2]),
            const SizedBox(width: Gap.xs),
            buildTile(tiers[3]),
          ],
        ),
      ],
    );
  }
}
