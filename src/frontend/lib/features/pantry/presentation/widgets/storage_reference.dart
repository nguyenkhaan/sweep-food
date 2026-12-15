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
    // Long storage references use an earlier check reminder, not an expiry.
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
                guide[tier.backendWire] ?? l.storageGuideUnknown,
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
                children: [_GuideDetails(guide: guide, tier: tier)],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class FreshCheckEvidence extends StatelessWidget {
  const FreshCheckEvidence({
    required this.guide, required this.tier, required this.score,
    required this.hasExpiry, super.key,
  });

  final Map<String, String> guide;
  final StorageTier tier;
  final double? score;
  final bool hasExpiry;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Material(
      color: context.colors.surfaceContainerLow,
      borderRadius: Radii.brMd,
      child: ExpansionTile(
        title: Text(hasExpiry ? l.freshWhyDate : l.freshObservationDetails),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        childrenPadding: const EdgeInsets.all(Gap.sm),
        children: [
          if (score case final value?) Text(l.freshScore(value.toStringAsFixed(1))),
          if (guide.isNotEmpty) ...[
            Gap.gapXs,
            Text(l.freshGuideContext, style: context.text.titleSmall),
            _GuideDetails(guide: guide, tier: tier),
          ],
        ],
      ),
    );
  }
}

class _GuideDetails extends StatelessWidget {
  const _GuideDetails({required this.guide, required this.tier});
  final Map<String, String> guide;
  final StorageTier tier;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final modes = {
      StorageTier.fridge: l.storageGuideFridge,
      StorageTier.freezer: l.storageGuideFreezer,
      StorageTier.pantryShelf: l.storageGuideShelf,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (guide[tier.backendWire] case final reference?)
          Text('${modes[tier] ?? tier.label(l)}: $reference', style: context.text.titleSmall),
        if (guide['scope'] case final scope?) Text(scope, style: context.text.bodySmall),
        if (guide['prepared'] case final prepared?) Text(prepared, style: context.text.bodySmall),
        Gap.gapXs,
        Text(l.storageGuideNote, style: context.text.bodySmall),
        for (final entry in modes.entries)
          if (entry.key != tier)
            Text('${entry.value}: ${guide[entry.key.backendWire] ?? l.storageGuideUnknown}', style: context.text.bodySmall),
        if (guide['source'] case final source?) Text(source, style: context.text.labelSmall),
        if (guide['url'] case final url?) SelectableText(url, style: context.text.bodySmall),
      ],
    );
  }
}
