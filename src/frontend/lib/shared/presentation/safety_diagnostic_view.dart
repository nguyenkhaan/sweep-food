import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/l10n/app_localizations.dart';
import 'package:sweepfood/shared/domain/dietary_preference.dart';
import 'package:sweepfood/shared/domain/nutrition_profile.dart';
import 'package:sweepfood/shared/domain/safety_diagnostic.dart';

/// Friendly empty state + collapsible grouped summary card explaining why
/// evaluated recipes were filtered out — never dumps raw backend logs or
/// multi-line cooking step paragraphs to the user.
class SafetyDiagnosticView extends StatefulWidget {
  const SafetyDiagnosticView({required this.diagnostic, super.key});

  final SafetyDiagnostic diagnostic;

  @override
  State<SafetyDiagnosticView> createState() => _SafetyDiagnosticViewState();
}

class _SafetyDiagnosticViewState extends State<SafetyDiagnosticView> {
  late bool _expanded;

  @override
  void initState() {
    super.initState();
    _expanded = _groupCount(widget.diagnostic) <= 2;
  }

  @override
  void didUpdateWidget(covariant SafetyDiagnosticView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.diagnostic.recipeId != widget.diagnostic.recipeId) {
      _expanded = _groupCount(widget.diagnostic) <= 2;
    }
  }

  static int _groupCount(SafetyDiagnostic diagnostic) {
    final keys = <String>{};
    for (final d in diagnostic.decisions) {
      if (d.status == 'SUPPORTED_IN_SCOPE') continue;
      keys.add('${d.restrictionType.toLowerCase()}|${d.restriction.toLowerCase()}');
    }
    return keys.length;
  }

  static String _localizedRestrictionLabel(
    RestrictionDecision decision,
    AppL10n l10n,
  ) {
    final type = decision.restrictionType.trim().toLowerCase();
    final key = decision.restriction.trim().toLowerCase();
    if (type == 'allergy') {
      final name = AllergyGroup.fromWire(key)?.label(l10n) ?? _capitalize(key);
      return l10n.safetyDiagnosticAllergyPrefix(name);
    }
    if (type == 'diet') {
      if (key == 'vegetarian' || key == 'an_chay' || key == 'chay') {
        return l10n.dietVegetarian;
      }
      return DietaryPreference.fromWire(key).label(l10n);
    }
    if (type == 'health_condition') {
      return HealthCondition.fromWire(key)?.label(l10n) ?? _capitalize(key);
    }
    return _capitalize(decision.restriction);
  }

  static String _capitalize(String raw) {
    final t = raw.trim();
    if (t.isEmpty) return t;
    return t[0].toUpperCase() + t.substring(1);
  }

  /// Extracts a clean, short ingredient pill label. Never returns a long
  /// cooking-step paragraph (`ingredientField == 'instructions'` or > 48 chars).
  static String? _cleanIngredientPill(RestrictionDecision decision) {
    final field = (decision.ingredientField ?? '').trim().toLowerCase();
    final raw = (decision.ingredientText ?? '').trim();
    if (raw.isEmpty || field == 'instructions') return null;
    // Strip trailing quantity suffixes like "Nạm bò Úc : 300g" -> "Nạm bò Úc"
    var cleaned = raw.split(RegExp(r'\s*[:–—]\s*')).first.trim();
    cleaned = cleaned.replaceAll(RegExp(r'\s+\d+[\d.,/\s]*(?:g|gr|gram|kg|ml|l|lít|muỗng|thìa|củ|quả|trái|lá|cây|tép)?$', caseSensitive: false), '').trim();
    if (cleaned.isEmpty || cleaned.length > 44) return null;
    return _capitalize(cleaned);
  }

  static List<_RestrictionGroup> _buildGroups(
    SafetyDiagnostic diagnostic,
    AppL10n l10n,
  ) {
    final map = <String, _RestrictionGroup>{};
    for (final d in diagnostic.decisions) {
      if (d.status == 'SUPPORTED_IN_SCOPE') continue;
      final groupKey =
          '${d.restrictionType.trim().toLowerCase()}|${d.restriction.trim().toLowerCase()}';
      final group = map.putIfAbsent(
        groupKey,
        () => _RestrictionGroup(
          label: _localizedRestrictionLabel(d, l10n),
          isConflict: d.status == 'CONFLICT',
          pills: <String>[],
        ),
      );
      if (d.status == 'CONFLICT') group.isConflict = true;
      final pill = _cleanIngredientPill(d);
      if (pill != null) {
        if (!group.pills.any((p) => p.toLowerCase() == pill.toLowerCase())) {
          group.pills.add(pill);
        }
      } else if ((d.ingredientField ?? '').trim().toLowerCase() ==
          'instructions') {
        group.mentionedInSteps = true;
      }
    }
    for (final group in map.values) {
      if (group.pills.isEmpty && group.mentionedInSteps) {
        group.pills.add(l10n.safetyDiagnosticInSteps);
      }
    }
    return map.values.toList();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cs = context.colors;
    final sweep = context.sweep;
    final text = context.text;
    final groups = _buildGroups(widget.diagnostic, l10n);
    final animDuration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 200);

    return Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Clear, friendly Empty State header
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Gap.sm,
              vertical: Gap.md,
            ),
            child: Column(
              children: [
                ExcludeSemantics(
                  child: Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: cs.primaryContainer.withValues(alpha: 0.45),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.restaurant_menu_rounded,
                      size: 26,
                      color: cs.primary,
                    ),
                  ),
                ),
                Gap.gapSm,
                Text(
                  l10n.safetyDiagnosticIntro,
                  textAlign: TextAlign.center,
                  style: text.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: cs.onSurface,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  l10n.safetyEmptySubtitle,
                  textAlign: TextAlign.center,
                  style: text.bodySmall?.copyWith(
                    color: sweep.textSecondary,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),

          // Collapsible grouped summary card
          if (groups.isNotEmpty)
            Container(
              decoration: BoxDecoration(
                color: cs.surfaceContainerLow,
                borderRadius: Radii.brXl,
                border: Border.all(color: sweep.hairline),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    button: true,
                    expanded: _expanded,
                    label:
                        '${l10n.safetyDiagnosticSummaryTitle}, ${l10n.safetyDiagnosticCount(groups.length)}',
                    child: InkWell(
                      borderRadius: Radii.brXl,
                      onTap: () => setState(() => _expanded = !_expanded),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          Gap.md,
                          Gap.sm + 2,
                          Gap.sm + 4,
                          Gap.sm + 2,
                        ),
                        child: Row(
                          children: [
                            ExcludeSemantics(
                              child: Icon(
                                Icons.filter_list_rounded,
                                size: 18,
                                color: cs.primary,
                              ),
                            ),
                            Gap.gapXs,
                            Expanded(
                              child: Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: Gap.xs,
                                runSpacing: 4,
                                children: [
                                  Text(
                                    l10n.safetyDiagnosticSummaryTitle,
                                    style: text.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: cs.primaryContainer.withValues(
                                        alpha: 0.45,
                                      ),
                                      borderRadius: BorderRadius.circular(
                                        Radii.pill,
                                      ),
                                    ),
                                    child: Text(
                                      l10n.safetyDiagnosticCount(groups.length),
                                      style: text.labelSmall?.copyWith(
                                        color: cs.primary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Gap.gapXs,
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _expanded
                                      ? l10n.adaptationCardCollapse
                                      : l10n.adaptationCardExpand,
                                  style: text.labelSmall?.copyWith(
                                    color: sweep.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                ExcludeSemantics(
                                  child: AnimatedRotation(
                                    turns: _expanded ? 0.5 : 0.0,
                                    duration: animDuration,
                                    child: Icon(
                                      Icons.keyboard_arrow_down_rounded,
                                      size: 18,
                                      color: sweep.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  AnimatedSize(
                    duration: animDuration,
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: _expanded
                        ? Padding(
                            padding: const EdgeInsets.fromLTRB(
                              Gap.md,
                              0,
                              Gap.md,
                              Gap.sm,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                for (final (idx, group) in groups.indexed) ...[
                                  if (idx > 0)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: Gap.xs + 2,
                                      ),
                                      child: Divider(
                                        height: 1,
                                        color: sweep.hairline.withValues(
                                          alpha: 0.45,
                                        ),
                                      ),
                                    ),
                                  Text(
                                    group.label,
                                    style: text.labelLarge?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: cs.onSurface,
                                    ),
                                  ),
                                  if (group.pills.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: Gap.xs,
                                      runSpacing: Gap.xs,
                                      children: [
                                        for (final pill in group.pills)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: cs.surfaceContainerLowest,
                                              borderRadius:
                                                  BorderRadius.circular(
                                                    Radii.pill,
                                                  ),
                                              border: Border.all(
                                                color: sweep.hairline,
                                              ),
                                            ),
                                            child: Text(
                                              pill,
                                              style: text.labelMedium?.copyWith(
                                                color: cs.onSurface,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ] else ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      group.isConflict
                                          ? l10n.safetyDiagnosticConflict
                                          : l10n.safetyDiagnosticUnknown,
                                      style: text.bodySmall?.copyWith(
                                        color: sweep.textSecondary,
                                      ),
                                    ),
                                  ],
                                ],
                              ],
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                  Divider(
                    height: 1,
                    color: sweep.hairline.withValues(alpha: 0.6),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      Gap.md,
                      Gap.xs + 2,
                      Gap.md,
                      Gap.sm,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 1),
                          child: ExcludeSemantics(
                            child: Icon(
                              Icons.info_outline_rounded,
                              size: 13,
                              color: sweep.textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            l10n.safetyDiagnosticFooterNote,
                            style: text.labelSmall?.copyWith(
                              fontSize: 11.5,
                              height: 1.35,
                              color: sweep.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _RestrictionGroup {
  _RestrictionGroup({
    required this.label,
    required this.isConflict,
    required this.pills,
  });

  final String label;
  bool isConflict;
  final List<String> pills;
  bool mentionedInSteps = false;
}
