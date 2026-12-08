import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/shared/domain/storage_tier.dart';

/// A read-only comparison on existing batches. Only checkout can create a
/// purchase-anchored reminder, after the buyer confirms the source conditions.
class StorageReference extends StatelessWidget {
  const StorageReference({
    required this.guide,
    required this.tier,
    this.onReminder,
    super.key,
  });
  final Map<String, String> guide;
  final StorageTier tier;
  final ValueChanged<DateTime>? onReminder;

  static DateTime? _reminder(String? interval, DateTime start) {
    final match = RegExp(
      r'^P([1-9][0-9]*)([DWMY])$',
    ).firstMatch(interval ?? '');
    if (match == null) return null;
    final n = int.parse(match[1]!);
    final unit = match[2];
    // This is an earlier check reminder, not a replacement for the source.
    if ((unit == 'D' && n > 30) ||
        (unit == 'W' && n * 7 > 30) ||
        (unit == 'M' && n > 1) ||
        unit == 'Y') {
      return DateTime(start.year, start.month, start.day + 15, start.hour, start.minute);
    }
    if (unit == 'D' || unit == 'W') {
      return DateTime(
        start.year,
        start.month,
        start.day + n * (unit == 'W' ? 7 : 1),
        start.hour,
        start.minute,
      );
    }
    final month = DateTime(
      start.year,
      start.month + n * (unit == 'Y' ? 12 : 1),
    );
    return DateTime(
      month.year,
      month.month,
      math.min(start.day, DateUtils.getDaysInMonth(month.year, month.month)),
      start.hour,
      start.minute,
    );
  }

  /// Purchase-anchored reminder; null means the source cannot support one.
  static DateTime? recommendedDate(Map<String, String> guide, StorageTier tier) =>
      _reminder(guide['remind_${tier.backendWire}'], DateTime.now());

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final modes = {
      StorageTier.fridge: l.storageGuideFridge,
      StorageTier.freezer: l.storageGuideFreezer,
      StorageTier.pantryShelf: l.storageGuideShelf,
    };
    final date = onReminder == null
        ? null
        : _reminder(guide['remind_${tier.backendWire}'], DateTime.now());
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Gap.xs),
      child: Material(
        color: context.colors.surfaceContainerLow,
        borderRadius: Radii.brMd,
        child: Padding(
          padding: const EdgeInsets.all(Gap.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l.storageGuideReference, style: context.text.labelMedium),
              Gap.gapXxs,
              Text(
                date != null &&
                        DateUtils.isSameDay(date, DateTime.now().add(const Duration(days: 15)))
                    ? l.purchasePresetDays(15)
                    : guide[tier.backendWire] ?? l.storageGuideUnknown,
                style: context.text.titleSmall,
              ),
              if (date != null)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: Text(l.storageGuideReference),
                          content: SingleChildScrollView(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(l.storageGuideReminder(
                                  MaterialLocalizations.of(context).formatCompactDate(date),
                                )),
                                Gap.gapXs,
                                Text(guide['scope']!),
                                if (guide['prepared'] case final String prepared)
                                  Text(prepared),
                                Gap.gapXs,
                                Text(l.storageGuideNote),
                              ],
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context, false),
                              child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(context, true),
                              child: Text(MaterialLocalizations.of(context).okButtonLabel),
                            ),
                          ],
                        ),
                      );
                      if (confirmed == true && context.mounted) onReminder!(date);
                    },
                    icon: const Icon(AppIcons.calendar),
                    label: Text(l.storageGuideUseDate),
                  ),
                ),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: Gap.xs),
                title: Text(
                  l.storageGuideTitle,
                  style: context.text.labelLarge,
                ),
                expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(guide['scope']!, style: context.text.bodySmall),
                  if (guide['prepared'] case final String prepared) ...[
                    Gap.gapXxs,
                    Text(prepared, style: context.text.bodySmall),
                  ],
                  Gap.gapXxs,
                  Text(l.storageGuideNote, style: context.text.bodySmall),
                  Gap.gapXs,
                  if (guide[tier.backendWire] != null)
                    Text('${modes[tier]}: ${guide[tier.backendWire]}', style: context.text.bodySmall),
                  for (final entry in modes.entries)
                    if (entry.key != tier)
                      Padding(
                        padding: const EdgeInsets.only(bottom: Gap.xs),
                        child: Text(
                          '${entry.value}: ${guide[entry.key.backendWire] ?? l.storageGuideUnknown}',
                          style: context.text.bodySmall,
                        ),
                      ),
                  Text(guide['source']!, style: context.text.labelSmall),
                  SelectableText(
                    guide['url']!,
                    style: context.text.bodySmall?.copyWith(
                      color: context.colors.primary,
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
