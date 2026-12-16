import 'package:drift/drift.dart';

import '../../../core/clock/clock.dart';
import '../../../core/db/app_database.dart';
import '../../../core/ids.dart';
import '../../inventory/domain/inventory_models.dart';
import '../domain/pillbox_models.dart';
import '../domain/pillbox_repository.dart';

class DriftPillboxRepository implements PillboxRepository {
  DriftPillboxRepository(this._db, this._clock);

  final AppDatabase _db;
  final Clock _clock;

  @override
  Stream<List<FamilyMember>> watchMembers() {
    final query = _db.select(_db.familyMembers)
      ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]);
    return query.watch().map(
          (rows) => rows
              .map((row) => FamilyMember(
                    id: row.id,
                    name: row.name,
                    colorValue: row.colorValue,
                    createdAt: row.createdAt,
                    accountUid: row.accountUid,
                  ))
              .toList(),
        );
  }

  @override
  Stream<List<IntakeSchedule>> watchSchedules() {
    final query = _db.select(_db.intakeSchedules)
      ..orderBy([(t) => OrderingTerm.asc(t.timeMinutes)]);
    return query.watch().map(
          (rows) => rows.map(_mapSchedule).toList(),
        );
  }

  IntakeSchedule _mapSchedule(IntakeScheduleRow row) {
    return IntakeSchedule(
      id: row.id,
      memberId: row.memberId,
      medicineId: row.medicineId,
      slot: IntakeSlot.fromStorage(row.slot),
      timeMinutes: row.timeMinutes,
      daysOfWeek: row.daysOfWeek,
      doseLabel: row.doseLabel,
      active: row.active,
      createdAt: row.createdAt,
      endDate: row.endDate,
    );
  }

  @override
  Stream<List<IntakeLog>> watchLogsForDate(DateTime date) {
    final key = isoDate(date);
    final query = _db.select(_db.intakeLogs)
      ..where((t) => t.date.equals(key));
    return query.watch().map((rows) => rows.map(_mapLog).toList());
  }

  @override
  Stream<List<DoseOccurrence>> watchOccurrences(DateTime date) {
    final key = isoDate(date);
    final query = _db.select(_db.intakeSchedules).join([
      innerJoin(
        _db.medicines,
        _db.medicines.id.equalsExp(_db.intakeSchedules.medicineId),
      ),
      innerJoin(
        _db.familyMembers,
        _db.familyMembers.id.equalsExp(_db.intakeSchedules.memberId),
      ),
      leftOuterJoin(
        _db.categories,
        _db.categories.id.equalsExp(_db.medicines.categoryId),
      ),
      leftOuterJoin(
        _db.intakeLogs,
        _db.intakeLogs.scheduleId.equalsExp(_db.intakeSchedules.id) &
            _db.intakeLogs.date.equals(key),
      ),
    ])
      ..where(_db.intakeSchedules.active.equals(true));
    return query.watch().map((rows) {
      final occurrences = rows.map((row) {
        final scheduleRow = row.readTable(_db.intakeSchedules);
        final medicineRow = row.readTable(_db.medicines);
        final memberRow = row.readTable(_db.familyMembers);
        final categoryRow = row.readTableOrNull(_db.categories);
        final logRow = row.readTableOrNull(_db.intakeLogs);

        final schedule = _mapSchedule(scheduleRow);
        final medicine = Medicine(
          id: medicineRow.id,
          name: medicineRow.name,
          categoryId: medicineRow.categoryId,
          categoryName: categoryRow?.name,
          quantity: medicineRow.quantity,
          expiryDate: medicineRow.expiryDate,
          lowStockThreshold: medicineRow.lowStockThreshold,
          createdAt: medicineRow.createdAt,
          updatedAt: medicineRow.updatedAt,
          photoPath: medicineRow.photoPath,
        );
        final member = FamilyMember(
          id: memberRow.id,
          name: memberRow.name,
          colorValue: memberRow.colorValue,
          createdAt: memberRow.createdAt,
          accountUid: memberRow.accountUid,
        );
        return DoseOccurrence(
          schedule: schedule,
          medicine: medicine,
          member: member,
          log: logRow == null ? null : _mapLog(logRow),
        );
      }).where((occurrence) => occurrence.schedule.runsOn(date)).toList()
        ..sort((a, b) => a.timeMinutes.compareTo(b.timeMinutes));
      return occurrences;
    });
  }

  @override
  Stream<List<IntakeLog>> watchRecentLogs({int limit = 100}) {
    final query = _db.select(_db.intakeLogs)
      ..orderBy([(t) => OrderingTerm.desc(t.takenAt)])
      ..limit(limit);
    return query.watch().map((rows) => rows.map(_mapLog).toList());
  }

  @override
  Future<int> addMember(String name, {int? colorValue, String? accountUid}) {
    return _db.into(_db.familyMembers).insert(
          FamilyMembersCompanion.insert(
            name: name.trim(),
            colorValue: Value(colorValue),
            remoteId: Value(newRemoteId()),
            accountUid: Value(accountUid),
          ),
        );
  }

  @override
  Future<void> updateMember(int id, {required String name, int? colorValue}) async {
    await (_db.update(_db.familyMembers)..where((t) => t.id.equals(id))).write(
      FamilyMembersCompanion(
        name: Value(name.trim()),
        colorValue: Value(colorValue),
      ),
    );
  }

  @override
  Future<void> deleteMember(int id) async {
    await (_db.delete(_db.familyMembers)..where((t) => t.id.equals(id))).go();
  }

  @override
  Future<int> addSchedule({
    required int memberId,
    required int medicineId,
    required IntakeSlot slot,
    required int timeMinutes,
    required int daysOfWeek,
    String? doseLabel,
    DateTime? endDate,
  }) {
    return _db.into(_db.intakeSchedules).insert(
          IntakeSchedulesCompanion.insert(
            memberId: memberId,
            medicineId: medicineId,
            slot: slot.storageKey,
            timeMinutes: timeMinutes.clamp(0, 1439),
            daysOfWeek: Value(daysOfWeek.clamp(0, Weekdays.everyDay)),
            doseLabel: Value(doseLabel?.trim().isEmpty ?? true ? null : doseLabel!.trim()),
            remoteId: Value(newRemoteId()),
            endDate: Value(endDate == null ? null : dateOnly(endDate)),
          ),
        );
  }

  @override
  Future<void> updateSchedule(IntakeSchedule schedule) async {
    await (_db.update(_db.intakeSchedules)
          ..where((t) => t.id.equals(schedule.id)))
        .write(
      IntakeSchedulesCompanion(
        memberId: Value(schedule.memberId),
        medicineId: Value(schedule.medicineId),
        slot: Value(schedule.slot.storageKey),
        timeMinutes: Value(schedule.timeMinutes.clamp(0, 1439)),
        daysOfWeek: Value(schedule.daysOfWeek.clamp(0, Weekdays.everyDay)),
        doseLabel: Value(schedule.doseLabel),
        active: Value(schedule.active),
        endDate: Value(schedule.endDate),
      ),
    );
  }

  @override
  Future<void> deleteSchedule(int id) async {
    await (_db.delete(_db.intakeSchedules)..where((t) => t.id.equals(id))).go();
  }

  @override
  Future<void> takeDose({
    required int scheduleId,
    required int medicineId,
    required DateTime date,
    required DateTime takenAt,
    int quantityDelta = 1,
  }) {
    return _db.transaction(() async {
      final day = isoDate(date);
      final existing = await (_db.select(_db.intakeLogs)
            ..where((t) => t.scheduleId.equals(scheduleId) & t.date.equals(day)))
          .getSingleOrNull();
      if (existing != null) return;

      final medicine = await (_db.select(_db.medicines)
            ..where((t) => t.id.equals(medicineId)))
          .getSingleOrNull();
      if (medicine == null) {
        throw StateError('Médicament introuvable (id $medicineId)');
      }

      final requested = quantityDelta < 0 ? 0 : quantityDelta;
      final actualDelta = requested > medicine.quantity ? medicine.quantity : requested;
      final nextQuantity = (medicine.quantity - actualDelta).clamp(0, 9999);

      await _db.into(_db.intakeLogs).insert(
            IntakeLogsCompanion.insert(
              scheduleId: scheduleId,
              medicineId: medicineId,
              date: day,
              takenAt: takenAt,
              quantityDelta: Value(actualDelta),
              remoteId: Value(newRemoteId()),
            ),
          );
      await (_db.update(_db.medicines)
            ..where((t) => t.id.equals(medicineId)))
          .write(
        MedicinesCompanion(
          quantity: Value(nextQuantity),
          updatedAt: Value(_clock.now()),
        ),
      );
    });
  }

  @override
  Future<void> undoDose(int logId) {
    return _db.transaction(() async {
      final log = await (_db.select(_db.intakeLogs)
            ..where((t) => t.id.equals(logId)))
          .getSingleOrNull();
      if (log == null) return;

      await (_db.delete(_db.intakeLogs)..where((t) => t.id.equals(logId))).go();

      final medicine = await (_db.select(_db.medicines)
            ..where((t) => t.id.equals(log.medicineId)))
          .getSingleOrNull();
      if (medicine == null) return;
      final restored = (medicine.quantity + log.quantityDelta).clamp(0, 9999);
      await (_db.update(_db.medicines)
            ..where((t) => t.id.equals(log.medicineId)))
          .write(
        MedicinesCompanion(
          quantity: Value(restored),
          updatedAt: Value(_clock.now()),
        ),
      );
    });
  }

  @override
  Stream<List<Appointment>> watchAppointments() {
    final query = _db.select(_db.appointments)
      ..orderBy([(t) => OrderingTerm.asc(t.scheduledAt)]);
    return query.watch().map(
          (rows) => rows
              .map((row) => Appointment(
                    id: row.id,
                    memberId: row.memberId,
                    title: row.title,
                    location: row.location,
                    scheduledAt: row.scheduledAt,
                    notes: row.notes,
                  ))
              .toList(),
        );
  }

  @override
  Future<int> addAppointment({
    required int memberId,
    required String title,
    required DateTime scheduledAt,
    String? location,
    String? notes,
  }) {
    String? clean(String? value) =>
        value == null || value.trim().isEmpty ? null : value.trim();
    return _db.into(_db.appointments).insert(
          AppointmentsCompanion.insert(
            memberId: memberId,
            title: title.trim(),
            scheduledAt: scheduledAt,
            location: Value(clean(location)),
            notes: Value(clean(notes)),
            remoteId: Value(newRemoteId()),
          ),
        );
  }

  @override
  Future<void> updateAppointment({
    required int id,
    required int memberId,
    required String title,
    required DateTime scheduledAt,
    String? location,
    String? notes,
  }) async {
    String? clean(String? value) =>
        value == null || value.trim().isEmpty ? null : value.trim();
    await (_db.update(_db.appointments)..where((t) => t.id.equals(id))).write(
      AppointmentsCompanion(
        memberId: Value(memberId),
        title: Value(title.trim()),
        scheduledAt: Value(scheduledAt),
        location: Value(clean(location)),
        notes: Value(clean(notes)),
      ),
    );
  }

  @override
  Future<void> deleteAppointment(int id) async {
    await (_db.delete(_db.appointments)..where((t) => t.id.equals(id))).go();
  }

  IntakeLog _mapLog(IntakeLogRow row) {
    return IntakeLog(
      id: row.id,
      scheduleId: row.scheduleId,
      medicineId: row.medicineId,
      date: parseIsoDate(row.date),
      takenAt: row.takenAt,
      quantityDelta: row.quantityDelta,
    );
  }
}
