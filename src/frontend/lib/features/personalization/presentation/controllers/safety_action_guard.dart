import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/safety_sync_controller.dart';

/// Only a resolved, authenticated and confirmed profile permits safety-sensitive actions.
final safetyActionsAllowedProvider = Provider<bool>((ref) {
  final safety = ref.watch(safetySyncControllerProvider);
  final session = ref.watch(sessionControllerProvider);
  return !safety.isLoading && !safety.hasError &&
      safety.asData?.value == SafetySyncStatus.clear &&
      !session.isLoading && !session.hasError && session.asData?.value != null;
});
