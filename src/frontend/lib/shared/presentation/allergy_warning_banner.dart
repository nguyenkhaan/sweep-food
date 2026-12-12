import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/widgets/app_bottom_sheet.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';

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

    final colors = context.colors;
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.sm, vertical: Gap.xs),
      child: Semantics(
        liveRegion: requiresCheck,
        hint: l10n.allergyNoticeDetails,
        child: Material(
          color: colors.errorContainer,
          shape: RoundedRectangleBorder(
            borderRadius: Radii.brSm,
            side: BorderSide(color: colors.error.withValues(alpha: .22)),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _showDetails(context),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: Gap.xl * 2),
              child: Padding(
                padding: const EdgeInsets.all(Gap.sm),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    ExcludeSemantics(
                      child: Icon(
                        AppIcons.warning,
                        size: Gap.lg,
                        color: colors.onErrorContainer,
                      ),
                    ),
                    Gap.gapSm,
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
                              color: colors.onErrorContainer,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (requiresCheck) ...[
                            Gap.gapXxs,
                            Text(
                              l10n.allergyBannerSummary,
                              style: context.text.bodySmall?.copyWith(
                                color: colors.onErrorContainer,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Gap.gapXs,
                    ExcludeSemantics(
                      child: Icon(
                        AppIcons.chevronRight,
                        size: Gap.md,
                        color: colors.onErrorContainer,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
