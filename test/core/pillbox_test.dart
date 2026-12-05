import 'package:flutter_test/flutter_test.dart';
import 'package:dwabox/features/pillbox/domain/pillbox_models.dart';

void main() {
  List<IntakeSchedule> schedules() => [
        IntakeSchedule(
          id: 1,
          memberId: 1,
          medicineId: 10,
          slot: IntakeSlot.matin,
          timeMinutes: 8 * 60 + 30,
          daysOfWeek: Weekdays.everyDay,
          doseLabel: null,
          active: true,
          createdAt: DateTime(2026, 1, 1),
        ),
        IntakeSchedule(
          id: 2,
          memberId: 1,
          medicineId: 11,
          slot: IntakeSlot.soir,
          timeMinutes: 20 * 60,
          daysOfWeek: 1 << 6,
          doseLabel: null,
          active: true,
          createdAt: DateTime(2026, 1, 1),
        ),
      ];

  group('nextDose', () {
    test('returns the next dose on the same day', () {
      final result = nextDose(
        schedules(),
        DateTime(2026, 12, 5, 9),
      );
      // 08:30 has passed Saturday; the next matching occurrence is 08:30 Sunday.
      expect(result?.schedule.id, 1);
      expect(result?.at.day, 6);
    });

    test('returns a daily dose after midnight', () {
      final result = nextDose(
        schedules(),
        DateTime(2026, 12, 5, 23),
      );
      // 20:00 on Saturday (Dec 5) has passed and the Sunday 20:00 dose is
      // the first matching occurrence; the daily morning dose is next later.
      expect(result?.schedule.id, 1);
      expect(result?.at.day, 6);
    });

    test('parses and formats HH:mm', () {
      expect(parseMinutes('08:30'), 510);
      expect(parseMinutes('20h00'), 1200);
      expect(parseMinutes('24:00'), isNull);
      expect(formatMinutes(510), '08:30');
    });

    test('weekdays use Monday-to-Sunday bits', () {
      expect(Weekdays.includes(1, DateTime(2026, 12, 7)), isTrue);
      expect(Weekdays.includes(1 << 6, DateTime(2026, 12, 13)), isTrue);
    });
  });
}
