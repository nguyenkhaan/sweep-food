import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/utils/extensions/date_time_x.dart';
import 'package:sweepfood/core/widgets/app_bottom_sheet.dart';
import 'package:sweepfood/features/pantry/domain/entities/freshness_estimate.dart';
import 'package:sweepfood/features/pantry/presentation/controllers/freshness_controller.dart';
import 'package:sweepfood/features/pantry/presentation/widgets/freshness_preview_sheet.dart';
import 'package:sweepfood/features/pantry/presentation/widgets/storage_reference.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_groups.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_purchase_draft.dart';
import 'package:sweepfood/shared/domain/storage_tier.dart';

typedef _Transfer =
    Map<String, ({ShoppingPurchaseDraft purchase, double quantity})>;

class PurchaseDetailSheet extends StatefulWidget {
  const PurchaseDetailSheet({required this.groups, super.key});
  final List<ShoppingGroup> groups;

  static Future<_Transfer?> show(
    BuildContext context,
    List<ShoppingGroup> groups,
  ) => showAppBottomSheet<_Transfer>(
    context,
    builder: (_) => PurchaseDetailSheet(groups: groups),
  );

  @override
  State<PurchaseDetailSheet> createState() => _PurchaseDetailSheetState();
}

DateTime _endOfDay(int offset, [DateTime? from]) {
  final d = from ?? DateTime.now();
  return DateTime(d.year, d.month, d.day + offset, 23, 59, 59);
}

int _daysLeft(DateTime d) {
  final now = DateTime.now();
  final local = d.toLocal();
  return DateTime.utc(
    local.year,
    local.month,
    local.day,
  ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
}

class _Draft {
  _Draft(this.group) {
    final mode = group.item.defaultStorageMode;
    tier = mode != null
        ? StorageTier.fromBackendWire(mode)
        : group.aisle == MarketAisle.dry
        ? StorageTier.pantryShelf
        : StorageTier.fridge;
    changeTier(tier);
  }
  final ShoppingGroup group;
  late final amount = TextEditingController(
    text: group.item.quantity.toString().replaceFirst(RegExp(r'\.0$'), ''),
  );
  late StorageTier tier;
  DateTime? expiry;
  int? price;
  FreshnessEstimate? fresh;
  String origin = 'estimate';

  double? get quantity {
    final n = double.tryParse(amount.text.trim().replaceAll(',', '.'));
    return n != null && n.isFinite && n > 0 ? n : null;
  }

  // A catalog rule for this storage mode always takes precedence.
  int? get suggestedDays {
    final days = tier == StorageTier.eatSoon
        ? 0
        : group.item.storageDays[tier.backendWire] ??
              switch ((group.item.name.toLowerCase(), tier)) {
                ('măng chua', StorageTier.fridge) => 14,
                ('rau mùi tàu' || 'rau ngổ', StorageTier.fridge) => 4,
                _ => null,
              };
    return days;
  }

  void changeTier(StorageTier value) {
    tier = value;
    origin = 'estimate';
    fresh = null;
    // Leave an unselected date to the inventory API, which knows the active KB.
    expiry = null;
  }
}

class _PurchaseDetailSheetState extends State<PurchaseDetailSheet> {
  late final drafts = [for (final group in widget.groups) _Draft(group)];
  late String? expanded =
      widget.groups.length == 1 ? widget.groups.first.item.id : null;

  @override
  void dispose() {
    for (final draft in drafts) {
      draft.amount.dispose();
    }
    super.dispose();
  }

  void save() {
    final result =
        <String, ({ShoppingPurchaseDraft purchase, double quantity})>{};
    for (final d in drafts) {
      final n = d.quantity;
      if (n == null) return;
      result[d.group.item.id] = (
        quantity: n,
        purchase: ShoppingPurchaseDraft(
          storageTier: d.tier,
          expiryDate: d.expiry,
          expiryOrigin: d.origin,
          priceVnd: d.price,
        ),
      );
    }
    Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return FractionallySizedBox(
      heightFactor: .85,
      child: SheetBody(
        expandChild: true,
        icon: AppIcons.shopping,
        title: l.cartStoreTitle(drafts.length),
        subtitle: l.shoppingPurchaseSubtitle,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView.separated(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                itemCount: drafts.length,
                separatorBuilder: (_, _) => Gap.gapXs,
                itemBuilder: (_, i) {
                  final d = drafts[i];
                  return _IngredientCard(
                    key: ValueKey(d.group.item.id),
                    draft: d,
                    expanded: expanded == d.group.item.id,
                    toggle: () => setState(
                      () => expanded = expanded == d.group.item.id
                          ? null
                          : d.group.item.id,
                    ),
                    changed: () => setState(() {}),
                    discard: () {
                      if (drafts.length == 1) {
                        Navigator.pop(context);
                      } else {
                        setState(() {
                          drafts.remove(d);
                          expanded = null;
                        });
                        d.amount.dispose();
                      }
                    },
                  );
                },
              ),
            ),
            Gap.gapSm,
            SheetWarmButton(
              onPressed:
                  drafts.isNotEmpty && drafts.every((d) => d.quantity != null)
                  ? save
                  : null,
              icon: AppIcons.check,
              label: l.cartStoreSave(drafts.length),
            ),
          ],
        ),
      ),
    );
  }
}

class _IngredientCard extends ConsumerWidget {
  const _IngredientCard({
    required this.draft,
    required this.expanded,
    required this.toggle,
    required this.changed,
    required this.discard,
    super.key,
  });
  final _Draft draft;
  final bool expanded;
  final VoidCallback toggle, changed, discard;

  Future<void> _pickDate(BuildContext context) async {
    final now = DateTime.now();
    final expiry = draft.expiry;
    final date = await showDatePicker(
      context: context,
      firstDate: now,
      lastDate: DateTime(now.year + 10, 12, 31),
      initialDate: expiry == null || expiry.isBefore(now) ? now : expiry,
    );
    if (date == null || !context.mounted) return;
    draft.expiry = _endOfDay(0, date);
    draft.origin = 'custom';
    draft.fresh = null;
    changed();
  }

  Future<void> _freshCheck(BuildContext context, String id) async {
    final result = await FreshnessPreviewSheet.show(
      context,
      masterIngredientId: id,
      itemName: draft.group.item.name,
      storageTier: draft.tier,
      initialAnswers: draft.fresh?.answers,
      initialOtherAnswers: draft.fresh?.otherAnswers,
      onDiscard: discard,
    );
    if (result == null || result.blocked || !context.mounted) return;
    draft.fresh = result;
    draft.expiry = result.expiresAt;
    draft.origin = 'freshcheck_preview';
    changed();
  }

  Future<void> _showReference(BuildContext context, Map<String, String> guide) async {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.cartReferenceReminders),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(guide['scope'] ?? ''),
              if (guide['prepared'] case final String prepared) ...[Gap.gapXs, Text(prepared)],
              Gap.gapXs,
              Text(context.l10n.storageGuideNote),
              for (final mode in [StorageTier.fridge, StorageTier.freezer, StorageTier.pantryShelf]) ...[
                Gap.gapXs,
                Builder(builder: (context) {
                  final date = StorageReference.recommendedDate(guide, mode);
                  final value = date == null
                      ? context.l10n.storageGuideUnknown
                      : context.l10n.purchasePresetDays(_daysLeft(date));
                  return Text('${mode.shortLabel(context.l10n)}: $value');
                }),
              ],
              Gap.gapXs,
              Text(guide['source'] ?? '', style: context.text.labelSmall),
              SelectableText(guide['url'] ?? '', style: context.text.bodySmall),
            ],
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(MaterialLocalizations.of(context).closeButtonLabel))],
      ),
    );
  }

  Future<void> _selectReference(BuildContext context, Map<String, String> guide, DateTime date) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.storageGuideReminder(MaterialLocalizations.of(context).formatCompactDate(date))),
        content: Text('${guide['scope'] ?? ''}${guide['prepared'] == null ? '' : '\n\n${guide['prepared']}'}\n\n${context.l10n.storageGuideNote}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(MaterialLocalizations.of(context).cancelButtonLabel)),
          TextButton(onPressed: () => Navigator.pop(context, true), child: Text(MaterialLocalizations.of(context).okButtonLabel)),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    draft.expiry = date;
    draft.origin = 'estimate';
    draft.fresh = null;
    changed();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = draft, item = d.group.item, l = context.l10n, s = context.sweep;
    final id = item.ingredientId;
    final kb = id == null
        ? null
        : ref.watch(freshnessQuestionsProvider(id)).asData?.value;
    final supportsCheck =
        kb != null &&
        kb.questions.isNotEmpty &&
        kb.freshcheckIngredientId.isNotEmpty &&
        kb.freshcheckIngredientId != 'fc_mock';
    final days = d.expiry == null ? null : _daysLeft(d.expiry!);
    final dateText = days == null
        ? l.shoppingPurchaseExpiryPick
        : '${d.expiry!.toLocal().ddMM} · ${days == 0 ? l.cartToday : l.purchasePresetDays(days)}';
    final guide = kb?.storageGuide;
    final referenceDate = guide == null ? null : StorageReference.recommendedDate(guide, d.tier);
    final referenceDays = referenceDate == null ? null : _daysLeft(referenceDate);
    final recommended = d.suggestedDays;
    final presets = <int>{
      if (referenceDays != null) referenceDays,
      if (recommended != null) recommended,
      ...d.tier == StorageTier.freezer ? [15, 30] : [2, 4, 7],
    }.toList()..sort();
    return Material(
      color: context.colors.surfaceContainerLowest,
      borderRadius: Radii.brLg,
      child: Padding(
        padding: const EdgeInsets.all(Gap.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: toggle,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.name, style: context.text.titleSmall),
                        Text(l.cartRecipeAmount(item.quantityLabel), style: context.text.bodySmall?.copyWith(color: s.textSecondary)),
                      ],
                    ),
                  ),
                ),
                Gap.gapXs,
                SizedBox(
                  width: 96,
                  child: Semantics(
                    label: '${l.cartActualAmount}: ${item.name}',
                    child: TextFormField(
                      controller: d.amount,
                      textAlign: TextAlign.end,
                      selectAllOnFocus: true,
                      style: context.text.titleSmall?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        filled: true,
                        suffixText: item.unit.label,
                        fillColor: context.colors.surfaceContainerLow,
                        border: const OutlineInputBorder(
                          borderRadius: Radii.brMd,
                          borderSide: BorderSide.none,
                        ),
                      ),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => changed(),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: toggle,
                  tooltip: expanded ? l.cartCollapse : l.cartExpand,
                  icon: AnimatedRotation(
                    turns: expanded ? .5 : 0,
                    duration: AppMotion.resolve(context, context.motion.fast),
                    child: const Icon(AppIcons.chevronDown),
                  ),
                ),
              ],
            ),
            if (d.quantity == null)
              Text(
                l.cartQuantityError,
                style: context.text.bodySmall?.copyWith(
                  color: context.colors.error,
                ),
              ),
            InkWell(
              onTap: toggle,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: Gap.xs),
                child: Row(
                  children: [
                    Icon(AppIcons.forTier(d.tier), size: 16, color: s.textSecondary),
                    Gap.gapXs,
                    Expanded(child: Text('${d.tier.shortLabel(l)} · $dateText', style: context.text.bodySmall?.copyWith(color: s.textSecondary))),
                  ],
                ),
              ),
            ),
            AnimatedSize(
              duration: AppMotion.resolve(context, context.motion.fast),
              alignment: Alignment.topCenter,
              child: !expanded
                  ? const SizedBox.shrink()
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Divider(),
                        Gap.gapXs,
                        Text(
                          l.cartStorageLabel.toUpperCase(),
                          style: context.text.labelSmall?.copyWith(
                            letterSpacing: 0.6,
                            color: s.textTertiary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: Gap.xs + 2),
                        Wrap(
                          spacing: Gap.xs,
                          runSpacing: Gap.xs,
                          children: [
                            for (final tier in StorageTier.values)
                              ChoiceChip(
                                avatar: Icon(AppIcons.forTier(tier), size: 14),
                                label: Text(tier.shortLabel(l)),
                                selected: tier == d.tier,
                                selectedColor: s.heroSurface,
                                labelStyle: context.text.labelMedium?.copyWith(
                                  color: tier == d.tier
                                      ? s.onHeroSurface
                                      : s.textSecondary,
                                  fontWeight: FontWeight.w700,
                                ),
                                onSelected: (_) {
                                  if (tier != d.tier) {
                                    AppHaptics.selection();
                                    d.changeTier(tier);
                                    changed();
                                  }
                                },
                              ),
                          ],
                        ),
                        Gap.gapSm,
                        Row(
                          children: [
                            Expanded(child: Text(l.cartExpiryLabel, style: context.text.labelMedium)),
                            if (guide != null && guide.isNotEmpty)
                              TextButton.icon(
                                onPressed: () => _showReference(context, guide),
                                icon: const Icon(AppIcons.info),
                                label: Text(l.cartReference),
                              ),
                          ],
                        ),
                        if (d.tier == StorageTier.eatSoon)
                          Text(l.cartToday)
                        else ...[
                          Material(
                            color: context.colors.surfaceContainerLowest,
                            shape: RoundedRectangleBorder(
                              borderRadius: Radii.brLg,
                              side: BorderSide(color: s.hairline),
                            ),
                            child: InkWell(
                              borderRadius: Radii.brLg,
                              onTap: () => _pickDate(context),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: Gap.md,
                                  vertical: 12,
                                ),
                                child: Row(
                                  children: [
                                    Icon(AppIcons.calendar, size: 18, color: context.colors.primary),
                                    const SizedBox(width: Gap.sm),
                                    Expanded(
                                      child: Text(
                                        d.expiry?.toLocal().ddMMyyyy ??
                                            l.shoppingPurchaseExpiryPick,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: Gap.xs + 2),
                          Wrap(
                            spacing: Gap.xs,
                            children: [
                              for (final n in presets)
                                ChoiceChip(
                                  label: Text(n == referenceDays ? l.cartSuggestedDays(n) : l.purchasePresetDays(n)),
                                  selected: days == n,
                                  onSelected: (_) {
                                    if (n == referenceDays && guide != null && referenceDate != null) {
                                      _selectReference(context, guide, referenceDate);
                                    } else {
                                      d.expiry = _endOfDay(n);
                                      d.fresh = null;
                                      d.origin = 'estimate';
                                      changed();
                                    }
                                  },
                                ),
                            ],
                          ),
                        ],
                        if (supportsCheck && d.tier != StorageTier.eatSoon) ...[
                          Gap.gapSm,
                          Material(
                            color: context.colors.primaryContainer,
                            borderRadius: Radii.brMd,
                            child: ListTile(
                              leading: const Icon(AppIcons.shield),
                              title: Text(l.cartFreshCheck),
                              subtitle: Text(l.cartFreshCheckDescription),
                              trailing: const Icon(AppIcons.chevronRight),
                              onTap: () => _freshCheck(context, id!),
                            ),
                          ),
                        ],
                        if (d.group.ids.length == 1)
                          TextFormField(
                            initialValue: d.price?.toString(),
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: l.shoppingPurchasePriceLabel,
                            ),
                            onChanged: (v) => d.price = int.tryParse(v),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
