import 'package:sweepfood/app/theme/app_colors.dart' show ExpiryLevel;
import 'package:sweepfood/core/utils/extensions/date_time_x.dart';

export 'package:sweepfood/app/theme/app_colors.dart' show ExpiryLevel;

/// Buckets days-until-expiry into the 4-level urgency scale used for badge
/// colours, sort order and the waste-reduction count.
///
/// Today is urgent, not necessarily expired. Use the batch timestamp for availability.
abstract final class Expiry {
  static ExpiryLevel levelFromDays(int? daysUntilExpiry) {
    if (daysUntilExpiry == null) return ExpiryLevel.ok;
    if (daysUntilExpiry < 0) return ExpiryLevel.expired;
    if (daysUntilExpiry <= 2) return ExpiryLevel.critical;
    if (daysUntilExpiry <= 5) return ExpiryLevel.soon;
    return ExpiryLevel.ok;
  }

  static bool isNearExpiry(int? daysUntilExpiry, {int threshold = 3}) =>
      daysUntilExpiry != null && daysUntilExpiry >= 0 && daysUntilExpiry <= threshold;

  /// Days between [now] (date-only) and [expiryDate] (date-only). Negative = past.
  static int? daysUntil(DateTime? expiryDate, {DateTime? now}) {
    if (expiryDate == null) return null;
    return (now ?? DateTime.now()).daysUntil(expiryDate);
  }
}
