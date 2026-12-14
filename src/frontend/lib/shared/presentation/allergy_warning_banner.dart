import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/widgets/app_bottom_sheet.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/shared/domain/nutrition_profile.dart';

/// A text match cannot establish product contents or cross-contact risks.
class AllergyWarningBanner extends ConsumerWidget {
  const AllergyWarningBanner({this.warnings = const [], super.key});

  final List<String> warnings;

  Future<void> _showDetails(BuildContext context) => showAppBottomSheet<void>(
    context,
    sheetAnimationStyle: AnimationStyle(
      duration: AppMotion.resolve(context, AppMotion.of(context).medium),
      reverseDuration: AppMotion.resolve(context, AppMotion.of(context).fast),
    ),
    builder: (sheetContext) => SheetBody(
      title: context.l10n.allergyNoticeTitle,
      icon: AppIcons.warning,
      iconFg: context.colors.error,
      iconBg: context.colors.errorContainer,
      showCloseButton: false,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              context.l10n.allergyUnverifiedWarning,
              style: context.text.bodyMedium,
            ),
            Gap.gapLg,
            TextButton(
              style: TextButton.styleFrom(
                minimumSize: const Size.fromHeight(Gap.xl * 2),
                foregroundColor: context.colors.onSurface,
              ),
              onPressed: () => Navigator.of(sheetContext).pop(),
              child: Text(context.l10n.commonClose),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasAllergies = ref.watch(
      sessionControllerProvider.select(
        (session) =>
            session.asData?.value?.user.nutritionProfile.allergies.isNotEmpty ==
            true,
      ),
    );
    final requiresCheck = warnings.contains('ALLERGEN_CHECK_REQUIRED');
    if (!hasAllergies && !requiresCheck) return const SizedBox.shrink();

    final l10n = context.l10n;
    final sweep = context.sweep;
    final fg = sweep.soon.fg;
    final bg = sweep.soon.bg;
    return Semantics(
      hint: l10n.allergyNoticeDetails,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Gap.md, Gap.md, Gap.md, Gap.xs),
        child: SizedBox(
          width: double.infinity,
          child: TextButton(
            onPressed: () => _showDetails(context),
            style: TextButton.styleFrom(
              foregroundColor: fg,
              backgroundColor: bg,
              minimumSize: const Size(double.infinity, kMinTapTarget),
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(
                horizontal: Gap.md,
                vertical: Gap.sm,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: Radii.brMd,
                side: BorderSide(color: fg.withValues(alpha: 0.3)),
              ),
            ),
            child: Row(
              children: [
                ExcludeSemantics(
                  child: Icon(AppIcons.warning, size: 18, color: fg),
                ),
                const SizedBox(width: Gap.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        requiresCheck
                            ? l10n.allergyCheckRequiredTitle
                            : l10n.allergyNoticeTitle,
                        style: context.text.labelLarge?.copyWith(
                          color: fg,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (requiresCheck)
                        Text(
                          l10n.allergyBannerSummary,
                          style: context.text.bodySmall?.copyWith(color: fg),
                        )
                      else
                        Text(
                          l10n.allergyNoticeDetails,
                          style: context.text.bodySmall?.copyWith(
                            color: fg.withValues(alpha: 0.9),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: Gap.xs),
                ExcludeSemantics(
                  child: Icon(AppIcons.chevronRight, size: 16, color: fg),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Optional attention cue only. Never infer a safety decision from a name.
/// Keep the authoritative exclusions and safety diagnostics on the server.
class IngredientCues extends InheritedWidget {
  const IngredientCues({required this.groups, required super.child, super.key});
  final List<AllergyGroup> groups;

  static Widget wrap(WidgetRef ref, Widget child) {
    final groups = ref.watch(
      sessionControllerProvider.select(
        (state) =>
            state.asData?.value?.user.nutritionProfile.allergies ??
            const <AllergyGroup>[],
      ),
    );
    return IngredientCues(groups: groups, child: child);
  }

  static Widget forName(BuildContext context, String name) {
    final groups = context
        .dependOnInheritedWidgetOfExactType<IngredientCues>()
        ?.groups;
    if (groups == null || groups.isEmpty) return const SizedBox.shrink();
    final l10n = context.l10n;
    final key = name.toLowerCase().trim();
    final matches = groups.any(
      (g) => [
        g.label(l10n),
        ...g.examples(l10n).split(','),
      ].any((term) => term.toLowerCase().trim() == key),
    );
    if (!matches) return const SizedBox.shrink();
    return Text(
      l10n.allergyIngredientHint,
      style: context.text.bodySmall?.copyWith(color: context.sweep.soon.fg),
    );
  }

  @override
  bool updateShouldNotify(IngredientCues oldWidget) =>
      groups != oldWidget.groups;
}
