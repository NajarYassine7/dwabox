import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dwabox/core/clock/clock.dart';
import 'package:dwabox/core/db/app_database.dart';
import 'package:dwabox/features/inventory/domain/expiry.dart';
import 'package:dwabox/features/inventory/domain/inventory_models.dart';
import 'package:dwabox/features/inventory/domain/stock_alerts.dart';
import 'package:dwabox/features/pillbox/data/drift_pillbox_repository.dart';
import 'package:dwabox/features/inventory/data/drift_inventory_repository.dart';
import 'package:dwabox/features/pillbox/domain/pillbox_models.dart';

class _FixedClock implements Clock {
  _FixedClock(this.value);
  DateTime value;
  @override
  DateTime now() => value;
}

Medicine _medicine({
  int id = 1,
  String name = 'Doliprane',
  int quantity = 10,
  int threshold = 3,
  DateTime? expiry,
}) {
  return Medicine(
    id: id,
    name: name,
    categoryId: null,
    categoryName: null,
    quantity: quantity,
    expiryDate: expiry,
    lowStockThreshold: threshold,
    createdAt: DateTime(2026, 1, 1),
    updatedAt: DateTime(2026, 1, 1),
  );
}

void main() {
  group('stock alerts', () {
    final today = DateTime(2026, 12, 15);
    const calculator = ExpiryCalculator(soonDays: 30);

    test('name the medicine that expires and when', () {
      final alerts = buildStockAlerts(
        [_medicine(expiry: DateTime(2026, 12, 20))],
        calculator,
        today,
      );
      expect(alerts, hasLength(1));
      expect(alerts.single.kind, StockAlertKind.expiringSoon);
      expect(alerts.single.message, contains('Doliprane'));
      expect(alerts.single.message, contains('dans 5 jours'));
    });

    test('report expired, empty and low stock medicines', () {
      final alerts = buildStockAlerts(
        [
          _medicine(id: 1, name: 'A', expiry: DateTime(2026, 12, 1)),
          _medicine(id: 2, name: 'B', quantity: 0),
          _medicine(id: 3, name: 'C', quantity: 2),
          _medicine(id: 4, name: 'D', quantity: 50),
        ],
        calculator,
        today,
      );
      expect(alerts.map((a) => a.kind), [
        StockAlertKind.expired,
        StockAlertKind.outOfStock,
        StockAlertKind.lowStock,
      ]);
      expect(alerts.last.message, contains('C'));
    });
  });

  group('treatment duration', () {
    IntakeSchedule schedule({DateTime? endDate}) => IntakeSchedule(
          id: 1,
          memberId: 1,
          medicineId: 1,
          slot: IntakeSlot.matin,
          timeMinutes: 480,
          daysOfWeek: Weekdays.everyDay,
          doseLabel: null,
          active: true,
          createdAt: DateTime(2026, 12, 10, 9),
          endDate: endDate,
        );

    test('stops after the last day', () {
      final s = schedule(endDate: DateTime(2026, 12, 16));
      expect(s.runsOn(DateTime(2026, 12, 16)), isTrue);
      expect(s.runsOn(DateTime(2026, 12, 17)), isFalse);
      expect(s.isFinishedOn(DateTime(2026, 12, 17)), isTrue);
      expect(s.treatmentProgress(DateTime(2026, 12, 12)),
          (day: 3, total: 7));
    });

    test('runs forever without an end date', () {
      final s = schedule();
      expect(s.runsOn(DateTime(2030, 1, 1)), isTrue);
      expect(s.treatmentProgress(DateTime(2026, 12, 12)), isNull);
    });

    test('default times spread doses over the day', () {
      expect(defaultDoseTimes(3), [480, 780, 1200]);
      expect(slotForMinutes(480), IntakeSlot.matin);
      expect(slotForMinutes(780), IntakeSlot.midi);
      expect(slotForMinutes(1200), IntakeSlot.soir);
    });
  });

  test('missed doses: full and partial days are reported', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final clock = _FixedClock(DateTime(2026, 12, 1, 8));
    final pillbox = DriftPillboxRepository(db, clock);
    final inventory = DriftInventoryRepository(db, clock);

    final memberId = await pillbox.addMember('Sara');
    final medicineId = await inventory.addMedicine(const MedicineDraft(
      name: 'Amoxicilline',
      categoryId: null,
      quantity: 20,
      expiryDate: null,
    ));
    final morning = await pillbox.addSchedule(
      memberId: memberId,
      medicineId: medicineId,
      slot: IntakeSlot.matin,
      timeMinutes: 480,
      daysOfWeek: Weekdays.everyDay,
    );
    await pillbox.addSchedule(
      memberId: memberId,
      medicineId: medicineId,
      slot: IntakeSlot.soir,
      timeMinutes: 1200,
      daysOfWeek: Weekdays.everyDay,
    );

    // Pretend the reminders were created long ago.
    await db.update(db.intakeSchedules).write(
          IntakeSchedulesCompanion(createdAt: Value(DateTime(2026, 1, 1))),
        );

    final day1 = DateTime.now().subtract(const Duration(days: 2));
    final day2 = DateTime.now().subtract(const Duration(days: 1));
    await pillbox.takeDose(
      scheduleId: morning,
      medicineId: medicineId,
      date: day1,
      takenAt: day1,
    );

    final byDay = {
      dateOnly(day1): await pillbox.watchOccurrences(dateOnly(day1)).first,
      dateOnly(day2): await pillbox.watchOccurrences(dateOnly(day2)).first,
    };
    final missed = summarizeMissedDoses(byDay);
    expect(missed, hasLength(2));
    expect(missed.first.date, dateOnly(day2));
    expect(missed.first.taken, 0);
    expect(missed.last.isPartial, isTrue);
    expect(missed.last.taken, 1);
    expect(missed.last.planned, 2);
  });

  test('appointments and account-linked members are stored', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final pillbox =
        DriftPillboxRepository(db, _FixedClock(DateTime(2026, 12, 15)));
    final memberId = await pillbox.addMember('Ilias', accountUid: 'uid-1');
    await pillbox.addAppointment(
      memberId: memberId,
      title: 'Dentiste',
      scheduledAt: DateTime(2026, 12, 20, 10),
      location: '  ',
    );
    final members = await pillbox.watchMembers().first;
    expect(members.single.accountUid, 'uid-1');
    final appointments = await pillbox.watchAppointments().first;
    expect(appointments.single.title, 'Dentiste');
    expect(appointments.single.location, isNull);
  });
}
