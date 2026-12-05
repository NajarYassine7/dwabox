import 'package:flutter_test/flutter_test.dart';
import 'package:dwabox/features/inventory/domain/expiry.dart';

void main() {
  group('ExpiryCalculator', () {
    const calculator = ExpiryCalculator(soonDays: 30);

    test('null expiry date has no expiry status', () {
      expect(
        calculator.statusFor(null, today: DateTime(2026, 2, 28)),
        ExpiryStatus.noExpiry,
      );
    });

    test('today is expiring soon, not valid', () {
      expect(
        calculator.statusFor(
          DateTime(2026, 2, 28, 23, 59),
          today: DateTime(2026, 2, 28, 1),
        ),
        ExpiryStatus.expiringSoon,
      );
    });

    test('one day before today is expired', () {
      expect(
        calculator.statusFor(
          DateTime(2026, 2, 27),
          today: DateTime(2026, 2, 28),
        ),
        ExpiryStatus.expired,
      );
    });

    test('30-day boundary is inclusive', () {
      expect(
        calculator.statusFor(
          DateTime(2026, 3, 30),
          today: DateTime(2026, 2, 28),
        ),
        ExpiryStatus.expiringSoon,
      );
      expect(
        calculator.statusFor(
          DateTime(2026, 3, 31),
          today: DateTime(2026, 2, 28),
        ),
        ExpiryStatus.valid,
      );
    });

    test('month and year boundaries work', () {
      expect(
        calculator.statusFor(DateTime(2027, 1, 1), today: DateTime(2026, 12, 15)),
        ExpiryStatus.expiringSoon,
      );
      expect(
        calculator.statusFor(DateTime(2027, 1, 1), today: DateTime(2026, 11, 1)),
        ExpiryStatus.valid,
      );
    });

    test('leap day boundary is calendar-based', () {
      expect(
        calculator.statusFor(DateTime(2028, 2, 29), today: DateTime(2028, 1, 30)),
        ExpiryStatus.expiringSoon,
      );
    });
  });
}
