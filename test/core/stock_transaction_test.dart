import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dwabox/core/clock/clock.dart';
import 'package:dwabox/core/db/app_database.dart';
import 'package:dwabox/features/pillbox/data/drift_pillbox_repository.dart';
import 'package:dwabox/features/pillbox/domain/pillbox_models.dart';

void main() {
  late AppDatabase db;
  late DriftPillboxRepository repository;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repository = DriftPillboxRepository(db, const SystemClock());
  });

  tearDown(() => db.close());

  test('take dose decrements stock, undo restores it exactly once', () async {
    final memberId = await db.into(db.familyMembers).insert(
          FamilyMembersCompanion.insert(name: 'Test membre'),
        );
    final medicineId = await db.into(db.medicines).insert(
          MedicinesCompanion.insert(
            name: 'Test médicament',
            quantity: const Value(2),
          ),
        );
    final scheduleId = await repository.addSchedule(
      memberId: memberId,
      medicineId: medicineId,
      slot: IntakeSlot.matin,
      timeMinutes: 480,
      daysOfWeek: 127,
    );

    final now = DateTime(2026, 12, 5, 8, 30);
    await repository.takeDose(
      scheduleId: scheduleId,
      medicineId: medicineId,
      date: now,
      takenAt: now,
    );

    var medicine = await (db.select(db.medicines)
          ..where((row) => row.id.equals(medicineId)))
        .getSingle();
    expect(medicine.quantity, 1);

    final log = await (db.select(db.intakeLogs)
          ..where((row) => row.scheduleId.equals(scheduleId)))
        .getSingle();

    await repository.undoDose(log.id);

    medicine = await (db.select(db.medicines)
          ..where((row) => row.id.equals(medicineId)))
        .getSingle();
    expect(medicine.quantity, 2);

    await repository.takeDose(
      scheduleId: scheduleId,
      medicineId: medicineId,
      date: now,
      takenAt: now,
    );
    await repository.takeDose(
      scheduleId: scheduleId,
      medicineId: medicineId,
      date: now,
      takenAt: now,
    );

    medicine = await (db.select(db.medicines)
          ..where((row) => row.id.equals(medicineId)))
        .getSingle();
    final sameDayLogs = await (db.select(db.intakeLogs)
          ..where((row) => row.scheduleId.equals(scheduleId)))
        .get();
    expect(medicine.quantity, 1);
    expect(sameDayLogs.length, 1);
  });
}
