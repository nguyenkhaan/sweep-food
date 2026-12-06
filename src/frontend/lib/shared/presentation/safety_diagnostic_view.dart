import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/shared/domain/nutrition_profile.dart';
import 'package:sweepfood/shared/domain/safety_diagnostic.dart';

/// Explains the evaluated candidate only; it does not certify other recipes.
class SafetyDiagnosticView extends StatelessWidget {
  const SafetyDiagnosticView({required this.diagnostic, super.key});

  final SafetyDiagnostic diagnostic;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final decisions = diagnostic.decisions.where((d) => d.status != 'SUPPORTED_IN_SCOPE');
    return Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.safetyDiagnosticIntro),
          for (final decision in decisions) ...[
            const SizedBox(height: Gap.sm),
            Text('${l10n.safetyDiagnosticConstraint}: ${decision.restrictionType == 'allergy' ? AllergyGroup.fromWire(decision.restriction)?.label(l10n) ?? decision.restriction : HealthCondition.fromWire(decision.restriction)?.label(l10n) ?? decision.restriction}'),
            Text(decision.status == 'CONFLICT' ? l10n.safetyDiagnosticConflict : l10n.safetyDiagnosticUnknown),
            if (decision.ingredientText != null && decision.ingredientText!.trim().isNotEmpty)
              Text('${l10n.safetyDiagnosticIngredient}: ${decision.ingredientText}'),
          ],
        ],
      ),
    );
  }
}
