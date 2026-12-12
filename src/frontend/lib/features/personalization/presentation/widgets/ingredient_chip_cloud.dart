import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/features/catalog/presentation/controllers/ingredient_search_controller.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/food_3d_icon.dart';

class QuickIngredientSuggestion {
  const QuickIngredientSuggestion(this.label, this.foodIconKey, {required this.displayLabel});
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
    super.key,
  });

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

  String _displayLabelFor(String item) {
    for (final quick in widget.quickSuggestions) {
      if (quick.label.toLowerCase() == item.toLowerCase()) return quick.displayLabel;
    }
    return item;
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final sweep = context.sweep;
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
          Text(
            widget.title,
            style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            widget.subtitle,
            style: context.text.bodySmall?.copyWith(color: sweep.textSecondary),
          ),
          const SizedBox(height: Gap.sm),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  textInputAction: TextInputAction.done,
                  onChanged: (v) => setState(() => _query = v.trim()),
                  onSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    hintText: widget.hintText,
                    prefixIcon: const Icon(AppIcons.search, size: 18),
                  ),
                ),
              ),
              const SizedBox(width: Gap.xs),
              SizedBox(
                height: 48,
                child: FilledButton.tonal(
                  onPressed: () => _submit(),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(52, 48),
                    padding: const EdgeInsets.symmetric(horizontal: Gap.sm),
                  ),
                  child: const Icon(AppIcons.add, size: 20),
                ),
              ),
            ],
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
                      title: Text(matches[i].name, style: context.text.bodyMedium),
                      onTap: () => _submit(matches[i].name),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: Gap.sm),
          Wrap(
            spacing: Gap.xs,
            runSpacing: Gap.xs,
            children: [
              for (final item in widget.selectedItems)
                InputChip(
                  label: Text(_displayLabelFor(item)),
                  selected: true,
                  onDeleted: () => widget.onRemove(item),
                ),
              for (final quick in widget.quickSuggestions)
                if (!widget.selectedItems.any(
                  (e) => e.toLowerCase() == quick.label.toLowerCase(),
                ))
                  ActionChip(
                    avatar: Food3dIcon(quick.foodIconKey, size: 18),
                    label: Text('${quick.displayLabel} +'),
                    onPressed: () => widget.onAdd(quick.label),
                  ),
            ],
          ),
        ],
      ),
    );
  }
}
