import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';

/// A text match cannot establish the contents of the products used or cross-contact.
class AllergyWarningBanner extends ConsumerWidget {
  const AllergyWarningBanner({this.warnings = const [], super.key});

  final List<String> warnings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasAllergies = ref.watch(sessionControllerProvider.select(
      (session) => session.asData?.value?.user.nutritionProfile.allergies.isNotEmpty == true,
    ));
    if (!hasAllergies && !warnings.contains('ALLERGEN_CHECK_REQUIRED')) {
      return const SizedBox.shrink();
    }
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.all(Gap.sm),
      child: Container(
        padding: const EdgeInsets.all(Gap.md),
        decoration: BoxDecoration(
          color: colors.errorContainer,
          borderRadius: Radii.brMd,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(child: Icon(AppIcons.warning, color: colors.onErrorContainer)),
            const SizedBox(width: Gap.sm),
            Expanded(
              child: Text(
                context.l10n.allergyUnverifiedWarning,
                style: context.text.bodyMedium?.copyWith(color: colors.onErrorContainer),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
