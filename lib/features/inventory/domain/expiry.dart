import '../../../core/clock/clock.dart';

/// Expiry bucket used for colours, icons and filters.
enum ExpiryStatus { valid, expiringSoon, expired, noExpiry }

/// Pure, timezone-independent (calendar-day based) expiry computation.
class ExpiryCalculator {
  const ExpiryCalculator({this.soonDays = 30});

  /// A medicine expires "soon" when its expiry date is today or within
  /// [soonDays] calendar days (inclusive).
  final int soonDays;

  ExpiryStatus statusFor(DateTime? expiryDate, {required DateTime today}) {
    if (expiryDate == null) return ExpiryStatus.noExpiry;

    final todayOnly = dateOnly(today);
    final expiryOnly = dateOnly(expiryDate);
    if (expiryOnly.isBefore(todayOnly)) return ExpiryStatus.expired;

    // Use DateTime normalization instead of Duration so DST transitions and
    // month/leap boundaries keep the boundary day at midnight.
    final limit = DateTime(
      todayOnly.year,
      todayOnly.month,
      todayOnly.day + soonDays,
    );
    if (!expiryOnly.isAfter(limit)) return ExpiryStatus.expiringSoon;
    return ExpiryStatus.valid;
  }

  int daysUntilExpiry(DateTime? expiryDate, {required DateTime today}) {
    if (expiryDate == null) return 0;
    return dateOnly(expiryDate).difference(dateOnly(today)).inDays;
  }
}
