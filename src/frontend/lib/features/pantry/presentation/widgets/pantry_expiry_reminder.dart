import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/widgets/app_dialog.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/features/pantry/presentation/controllers/pantry_list_controller.dart';

final _userId = Provider<String?>(
  (ref) => ref.watch(
    sessionControllerProvider.select(
      (session) => session.asData?.value?.user.id,
    ),
  ),
);

// In memory for this app launch. Refreshing the pantry or remounting a tab
// must not replay the reminder; signing out resets it for the next account.
final _entryChecked = NotifierProvider<_EntryChecked, bool>(_EntryChecked.new);

class _EntryChecked extends Notifier<bool> {
  @override
  bool build() {
    ref.watch(_userId);
    return false;
  }

  void markChecked() => state = true;
}

class PantryExpiryReminder extends ConsumerStatefulWidget {
  const PantryExpiryReminder({
    required this.atTabRoot,
    required this.child,
    super.key,
  });

  final bool atTabRoot;
  final Widget child;

  @override
  ConsumerState<PantryExpiryReminder> createState() =>
      _PantryExpiryReminderState();
}

class _PantryExpiryReminderState extends ConsumerState<PantryExpiryReminder> {
  @override
  Widget build(BuildContext context) {
    final owner = ref.watch(_userId);
    if (owner != null &&
        widget.atTabRoot &&
        !ref.watch(_entryChecked) &&
        ModalRoute.isCurrentOf(context) == true) {
      final stock = ref.watch(pantryListControllerProvider);
      if (stock.hasValue && !stock.isLoading && !stock.hasError) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _check(owner));
      }
    }
    return widget.child;
  }

  Future<void> _check(String owner) async {
    if (!mounted ||
        !widget.atTabRoot ||
        ModalRoute.of(context)?.isCurrent != true ||
        ref.read(_userId) != owner ||
        ref.read(_entryChecked))
      return;
    final stock = ref.read(pantryListControllerProvider);
    if (stock.isLoading || stock.hasError || !stock.hasValue) return;
    ref.read(_entryChecked.notifier).markChecked();
    final count = stock.requireValue
        .where((item) => item.overdueInStock)
        .length;
    if (count == 0) return;

    final l10n = context.l10n;
    final review = await showAppConfirmDialog(
      context,
      icon: AppIcons.warning,
      tone: AppDialogTone.warm,
      title: l10n.overdueBatchReminderTitle(count),
      message: l10n.overdueBatchReminderBody,
      confirmLabel: l10n.reviewOverdueBatches,
      cancelLabel: l10n.keepBatchForLater,
    );
    if (review != true || !mounted || ref.read(_userId) != owner) return;
    ref.invalidate(pantryFilterControllerProvider);
    context.go(Routes.overduePantry);
  }
}
