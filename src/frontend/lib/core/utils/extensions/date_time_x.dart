import 'package:intl/intl.dart';

final _dmy = DateFormat('dd/MM/yyyy');
final _dm = DateFormat('dd/MM');

extension DateTimeX on DateTime {
  DateTime get dateOnly => DateTime(year, month, day);

  /// Local end-of-day (`23:59:59`) for a calendar date.
  DateTime get endOfDay => DateTime(year, month, day, 23, 59, 59);

  /// Normalizes a date-only expiry timestamp (`00:00:00`) to local end-of-day
  /// (`23:59:59`), while preserving explicit non-midnight timestamps (e.g.
  /// FreshCheck estimates with a specific hour/minute).
  DateTime get normalizedExpiryDeadline {
    if (hour == 0 &&
        minute == 0 &&
        second == 0 &&
        millisecond == 0 &&
        microsecond == 0) {
      return DateTime(year, month, day, 23, 59, 59);
    }
    return this;
  }

  bool isSameDay(DateTime other) =>
      year == other.year && month == other.month && day == other.day;

  /// Whole days from `this` (date-only) to [other] (date-only). Negative = past.
  int daysUntil(DateTime other) => other.dateOnly.difference(dateOnly).inDays;

  String get ddMMyyyy => _dmy.format(this);
  String get ddMM => _dm.format(this);
}

extension NullableDateTimeX on DateTime? {
  String get ddMMyyyyOrDash => this == null ? '—' : _dmy.format(this!);
}
