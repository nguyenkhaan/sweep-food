import 'package:sweepfood/core/utils/extensions/date_time_x.dart';
import 'package:sweepfood/l10n/app_localizations.dart';

/// Both parts describe the applied expiry, not the upper bound of a rubric window.
String freshCheckDeadline(AppL10n l, DateTime expiresAt) {
  final left = expiresAt.difference(DateTime.now());
  final String relative;
  if (left <= Duration.zero) {
    relative = l.freshDueNow;
  } else if (left < const Duration(hours: 1)) {
    relative = l.freshUnderHour;
  } else if (left < const Duration(days: 1)) {
    relative = l.freshHoursLeft((left.inMinutes / 60).round());
  } else {
    relative = l.freshDaysLeft((left.inMinutes / Duration.minutesPerDay).round());
  }
  return '${l.freshLotDate(expiresAt.toLocal().ddMMyyyy)} · $relative';
}
