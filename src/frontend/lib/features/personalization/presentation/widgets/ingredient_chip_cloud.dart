import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/features/catalog/presentation/controllers/ingredient_search_controller.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/food_3d_icon.dart';

class QuickIngredientSuggestion {
  const QuickIngredientSuggestion(
    this.label,
    this.foodIconKey, {
    required this.displayLabel,
  });

  /// Canonical value saved in the profile and matched against the catalog.
  final String label;
  final String foodIconKey;

  /// Localized text shown to the user; never persisted as the canonical value.
  final String displayLabel;
}

/// Ingredient picker with catalog autocomplete + Vietnamese quick-add chips.
class IngredientChipCloud extends ConsumerStatefulWidget {
  const IngredientChipCloud({
    required this.title,
    required this.subtitle,
    required this.hintText,
    required this.selectedItems,
    required this.quickSuggestions,
    required this.onAdd,
    required this.onRemove,
    this.leadingIcon = AppIcons.leaf,
    super.key,
  });

  final IconData leadingIcon;
  final String title;
  final String subtitle;
  final String hintText;
  final List<String> selectedItems;
  final List<QuickIngredientSuggestion> quickSuggestions;
  final ValueChanged<String> onAdd;
  final ValueChanged<String> onRemove;

  @override
  ConsumerState<IngredientChipCloud> createState() =>
      _IngredientChipCloudState();
}

class _IngredientChipCloudState extends ConsumerState<IngredientChipCloud> {
  final _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit([String? raw]) {
    final text = (raw ?? _controller.text).trim();
    if (text.isEmpty) return;
    var value = text;
    if (raw == null) {
      for (final quick in widget.quickSuggestions) {
        if (quick.displayLabel.toLowerCase() == text.toLowerCase()) {
          value = quick.label;
          break;
        }
      }
    }
    widget.onAdd(value);
    _controller.clear();
    setState(() => _query = '');
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final sweep = context.sweep;
    final selectedByName = {
      for (final item in widget.selectedItems) item.toLowerCase(): item,
    };
    final quickNames = widget.quickSuggestions
        .map((q) => q.label.toLowerCase())
        .toSet();
    final suggestionsAsync = _query.length >= 2
        ? ref.watch(ingredientSearchProvider(_query))
        : null;
    final matches =
        suggestionsAsync?.asData?.value
            .where(
              (ing) => !widget.selectedItems.any(
                (e) => e.toLowerCase() == ing.name.toLowerCase(),
              ),
            )
            .take(5)
            .toList() ??
        const [];

    return Container(
      padding: const EdgeInsets.all(Gap.md),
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
              ExcludeSemantics(
                child: Icon(
                  widget.leadingIcon,
                  size: Gap.lg,
                  color: cs.primary,
                ),
              ),
              Gap.gapXs,
              Expanded(
                child: Text(
                  widget.title,
                  style: context.text.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            widget.subtitle,
            style: context.text.bodySmall?.copyWith(color: sweep.textSecondary),
          ),
          const SizedBox(height: Gap.sm),
          TextField(
            controller: _controller,
            textInputAction: TextInputAction.done,
            onChanged: (v) => setState(() => _query = v.trim()),
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              hintText: widget.hintText,
              prefixIcon: const Icon(AppIcons.search, size: Gap.lg),
              suffixIcon: IconButton(
                tooltip: context.l10n.pantryAddIngredient,
                onPressed: _query.isEmpty ? null : () => _submit(),
                icon: const Icon(AppIcons.add, size: Gap.lg),
              ),
            ),
          ),
          if (suggestionsAsync?.isLoading ?? false)
            const Padding(
              padding: EdgeInsets.only(top: Gap.xs),
              child: LinearProgressIndicator(),
            ),
          if (suggestionsAsync?.hasError ?? false)
            Padding(
              padding: const EdgeInsets.only(top: Gap.xs),
              child: Text(
                context.l10n.persIngredientSearchUnavailable,
                style: context.text.bodySmall?.copyWith(
                  color: sweep.textSecondary,
                ),
              ),
            ),
          if (matches.isNotEmpty) ...[
            const SizedBox(height: Gap.xs),
            Container(
              decoration: BoxDecoration(
                color: cs.surface,
                borderRadius: Radii.brMd,
                border: Border.all(color: sweep.hairline),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < matches.length; i++) ...[
                    if (i > 0) Divider(height: 1, color: sweep.hairline),
                    ListTile(
                      dense: true,
                      visualDensity: VisualDensity.compact,
                      leading: Icon(AppIcons.add, size: 18, color: cs.primary),
                      title: Text(
                        matches[i].name,
                        style: context.text.bodyMedium,
                      ),
                      onTap: () => _submit(matches[i].name),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: Gap.sm),
          if (widget.selectedItems.any(
            (item) => !quickNames.contains(item.toLowerCase()),
          )) ...[
            Wrap(
              spacing: Gap.xs,
              runSpacing: Gap.xxs,
              children: [
                for (final item in widget.selectedItems)
                  if (!quickNames.contains(item.toLowerCase()))
                    InputChip(
                      label: Text(item),
                      onDeleted: () => widget.onRemove(item),
                      deleteButtonTooltipMessage: context.l10n.reviewRemoveItem,
                    ),
              ],
            ),
            Gap.gapXs,
          ],
          LayoutBuilder(
            builder: (context, constraints) {
              final columns =
                  constraints.maxWidth < 260 ||
                      MediaQuery.textScalerOf(context).scale(13) > 18
                  ? 1
                  : 2;
              final width =
                  (constraints.maxWidth - (columns - 1) * Gap.xs) / columns;
              final suggestions = widget.quickSuggestions;
              return Column(
                children: [
                  for (
                    var start = 0;
                    start < suggestions.length;
                    start += columns
                  ) ...[
                    if (start > 0) Gap.gapXs,
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (
                            var i = start;
                            i < start + columns && i < suggestions.length;
                            i++
                          ) ...[
                            if (i > start) Gap.gapXs,
                            SizedBox(
                              width: width,
                              child: _QuickIngredientTile(
                                key: ValueKey(suggestions[i].label),
                                suggestion: suggestions[i],
                                selected: selectedByName.containsKey(
                                  suggestions[i].label.toLowerCase(),
                                ),
                                onSelected: (select) {
                                  AppHaptics.selection();
                                  if (select) {
                                    widget.onAdd(suggestions[i].label);
                                  } else {
                                    widget.onRemove(
                                      selectedByName[suggestions[i].label
                                          .toLowerCase()]!,
                                    );
                                  }
                                },
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _QuickIngredientTile extends StatelessWidget {
  const _QuickIngredientTile({
    required this.suggestion,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final QuickIngredientSuggestion suggestion;
  final bool selected;
  final ValueChanged<bool> onSelected;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    return Semantics(
      selected: selected,
      child: OutlinedButton(
        onPressed: () => onSelected(!selected),
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.all(Gap.xs),
          minimumSize: const Size(48, 64),
          backgroundColor: selected
              ? cs.primaryContainer
              : cs.surfaceContainerLowest,
          foregroundColor: selected ? cs.onPrimaryContainer : cs.onSurface,
          side: BorderSide(
            color: selected ? cs.primary : context.sweep.hairline,
          ),
          shape: const RoundedRectangleBorder(borderRadius: Radii.brMd),
          animationDuration: AppMotion.resolve(context, AppMotion.stateSnap),
        ),
        child: Row(
          children: [
            Food3dIcon(suggestion.foodIconKey, size: Gap.xl),
            Gap.gapXs,
            Expanded(
              child: Text(
                suggestion.displayLabel,
                style: context.text.labelMedium,
                softWrap: true,
              ),
            ),
            Gap.gapXxs,
            Icon(selected ? AppIcons.check : AppIcons.add, size: Gap.md),
          ],
        ),
      ),
    );
  }
}
