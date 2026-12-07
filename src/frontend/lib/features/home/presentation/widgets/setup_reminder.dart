import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/shared/domain/nutrition_profile.dart';

final _dismissed = NotifierProvider<_Dismissal, bool>(_Dismissal.new);

class _Dismissal extends Notifier<bool> {
  @override
  bool build() {
    ref.watch(sessionControllerProvider.select((s) => s.value?.user.id));
    return false;
  }

  void dismiss() => state = true;
}

class SetupReminder extends ConsumerWidget {
  const SetupReminder({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionControllerProvider).asData?.value?.user;
    if (user == null || ref.watch(_dismissed)) return const SizedBox.shrink();
    final progress = FoodSetupProgress.fromPreferences(user.rawPreferences);
    if (progress == FoodSetupProgress.complete) return const SizedBox.shrink();
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.sm),
      child: Material(
        color: context.colors.surfaceContainerLow,
        borderRadius: Radii.brLg,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: Gap.xs),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(l10n.setupReminderTitle, style: context.text.titleSmall)),
              TextButton(onPressed: ref.read(_dismissed.notifier).dismiss, child: Text(l10n.setupLater)),
            ]),
            ActionChip(
              label: Text(progress == FoodSetupProgress.inProgress
                  ? l10n.foodSetupContinue : l10n.foodSetupStart),
              onPressed: () => context.push(Routes.settingsNutritionSetup),
            ),
          ]),
        ),
      ),
    );
  }
}
