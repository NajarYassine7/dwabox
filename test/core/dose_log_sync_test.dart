import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseException;
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dwabox/core/clock/clock.dart';
import 'package:dwabox/core/db/app_database.dart';
import 'package:dwabox/features/auth/domain/auth_models.dart';
import 'package:dwabox/features/pillbox/data/drift_pillbox_repository.dart';
import 'package:dwabox/features/pillbox/domain/pillbox_models.dart';
import 'package:dwabox/features/sync/data/cloud_sync_service.dart';
import 'package:dwabox/features/sync/data/synced_repositories.dart';

const _profile = UserProfile(
  uid: 'admin-uid',
  email: 'admin@example.test',
  displayName: 'Admin',
  householdId: 'household-1',
  householdName: 'Foyer de test',
  joinCode: 'ABC123',
  role: UserRole.admin,
);

final _doseDate = DateTime(2026, 12, 17, 8, 30);

class _FakeDoseLogRemote implements DoseLogRemote {
  final Map<String, Map<String, dynamic>> docs = {};
  final List<String> existsCalls = [];
  final List<String> createCalls = [];
  final List<String> deleteCalls = [];
  FirebaseException? nextCreateFailure;
  void Function(String remoteId)? beforeCreate;

  @override
  Future<bool> exists(String remoteId) async {
    existsCalls.add(remoteId);
    return docs.containsKey(remoteId);
  }

  @override
  Future<void> create(String remoteId, Map<String, dynamic> data) async {
    createCalls.add(remoteId);
    final hook = beforeCreate;
    if (hook != null) {
      beforeCreate = null;
      hook(remoteId);
    }
    if (docs.containsKey(remoteId)) {
      // Mirrors the Firestore rules: dose logs are immutable once created.
      throw FirebaseException(
        plugin: 'cloud_firestore',
        code: 'permission-denied',
        message: 'Missing or insufficient permissions.',
      );
    }
    final failure = nextCreateFailure;
    if (failure != null) {
      nextCreateFailure = null;
      throw failure;
    }
    docs[remoteId] = Map<String, dynamic>.of(data);
  }

  @override
  Future<void> delete(String remoteId) async {
    deleteCalls.add(remoteId);
    docs.remove(remoteId);
  }
}

class _TestCloudSyncService extends CloudSyncService {
  _TestCloudSyncService(
    super.db,
    super.profile,
    super.doseLogs,
  ) : super.forTesting();

  final List<int> pushedMedicineIds = [];

  @override
  Future<void> pushMedicineQuantity(int id) async {
    pushedMedicineIds.add(id);
  }
}

void main() {
  late AppDatabase db;
  late DriftPillboxRepository local;
  late int scheduleId;
  late int medicineId;
  late String scheduleRemoteId;
  late String expectedRemoteId;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    local = DriftPillboxRepository(db, const SystemClock());
    final memberId = await local.addMember('Yassine');
    medicineId = await db.into(db.medicines).insert(
          MedicinesCompanion.insert(
            name: 'Doliprane',
            quantity: const Value(5),
            remoteId: const Value('med-remote'),
          ),
        );
    scheduleId = await local.addSchedule(
      memberId: memberId,
      medicineId: medicineId,
      slot: IntakeSlot.matin,
      timeMinutes: 480,
      daysOfWeek: Weekdays.everyDay,
    );
    final schedule = await (db.select(db.intakeSchedules)
          ..where((row) => row.id.equals(scheduleId)))
        .getSingle();
    scheduleRemoteId = schedule.remoteId!;
    expectedRemoteId = '$scheduleRemoteId-${isoDate(_doseDate)}';
  });

  tearDown(() => db.close());

  Future<IntakeLogRow> recordDoseLocally() async {
    await local.takeDose(
      scheduleId: scheduleId,
      medicineId: medicineId,
      date: _doseDate,
      takenAt: _doseDate,
    );
    return (db.select(db.intakeLogs)
          ..where((row) => row.scheduleId.equals(scheduleId)))
        .getSingle();
  }

  Future<IntakeLogRow> readLog(int logId) {
    return (db.select(db.intakeLogs)..where((row) => row.id.equals(logId)))
        .getSingle();
  }

  test('first synchronization creates the remote dose log', () async {
    final log = await recordDoseLocally();
    // The local log already has a generated remoteId before any sync.
    expect(log.remoteId, isNotNull);
    expect(log.remoteId, isNot(expectedRemoteId));

    final remote = _FakeDoseLogRemote();
    final cloud = CloudSyncService.forTesting(db, _profile, remote);
    await cloud.pushDoseLog(log.id);

    expect(remote.existsCalls, [expectedRemoteId]);
    expect(remote.createCalls, [expectedRemoteId]);
    expect(remote.deleteCalls, isEmpty);
    expect(remote.docs.keys, [expectedRemoteId]);
    final data = remote.docs[expectedRemoteId]!;
    expect(data['scheduleRemoteId'], scheduleRemoteId);
    expect(data['medicineRemoteId'], 'med-remote');
    expect(data['date'], isoDate(_doseDate));
    expect(data['takenBy'], _profile.uid);
    expect(data['quantityDelta'], 1);
    expect(data['takenAt'], isNotNull);

    final stored = await readLog(log.id);
    expect(stored.remoteId, expectedRemoteId);
  });

  test('second synchronization does not attempt to update the dose log',
      () async {
    final log = await recordDoseLocally();
    final remote = _FakeDoseLogRemote();
    final cloud = CloudSyncService.forTesting(db, _profile, remote);

    await cloud.pushDoseLog(log.id);
    await cloud.pushDoseLog(log.id);

    expect(remote.existsCalls, [expectedRemoteId, expectedRemoteId]);
    expect(remote.createCalls, [expectedRemoteId]);
    expect(remote.docs, hasLength(1));
  });

  test('existing remote dose log is recognized as synchronized', () async {
    final log = await recordDoseLocally();
    final remote = _FakeDoseLogRemote();
    remote.docs[expectedRemoteId] = {'takenBy': 'another-device'};

    final cloud = CloudSyncService.forTesting(db, _profile, remote);
    await cloud.pushDoseLog(log.id);

    expect(remote.existsCalls, [expectedRemoteId]);
    expect(remote.createCalls, isEmpty);
    expect(remote.docs[expectedRemoteId], {'takenBy': 'another-device'});

    final stored = await readLog(log.id);
    expect(stored.remoteId, expectedRemoteId);
  });

  test('failed first write is retried on the next sync', () async {
    final log = await recordDoseLocally();
    final remote = _FakeDoseLogRemote()
      ..nextCreateFailure = FirebaseException(
        plugin: 'cloud_firestore',
        code: 'unavailable',
        message: 'Temporarily unavailable',
      );
    final cloud = CloudSyncService.forTesting(db, _profile, remote);

    await expectLater(
      cloud.pushDoseLog(log.id),
      throwsA(isA<FirebaseException>()),
    );
    expect(remote.docs, isEmpty);
    expect(remote.createCalls, [expectedRemoteId]);

    // The local remoteId is already deterministic even though the write failed.
    final afterFailure = await readLog(log.id);
    expect(afterFailure.remoteId, expectedRemoteId);

    await cloud.pushDoseLog(log.id);

    expect(remote.existsCalls, [expectedRemoteId, expectedRemoteId]);
    expect(remote.createCalls, [expectedRemoteId, expectedRemoteId]);
    expect(remote.docs.keys, [expectedRemoteId]);
  });

  test('genuine permission-denied on first write is not swallowed', () async {
    final log = await recordDoseLocally();
    final remote = _FakeDoseLogRemote()
      ..nextCreateFailure = FirebaseException(
        plugin: 'cloud_firestore',
        code: 'permission-denied',
        message: 'Missing or insufficient permissions.',
      );
    final cloud = CloudSyncService.forTesting(db, _profile, remote);

    await expectLater(
      cloud.pushDoseLog(log.id),
      throwsA(
        isA<FirebaseException>().having(
          (error) => error.code,
          'code',
          'permission-denied',
        ),
      ),
    );
    expect(remote.docs, isEmpty);
    expect(remote.existsCalls, [expectedRemoteId, expectedRemoteId]);
  });

  test('concurrent creation race is treated as synchronized', () async {
    final log = await recordDoseLocally();
    final remote = _FakeDoseLogRemote();
    remote.beforeCreate = (remoteId) {
      // Simulate another device creating the same immutable document between
      // our existence check and our write attempt.
      remote.docs[remoteId] = {'takenBy': 'other-device'};
    };
    final cloud = CloudSyncService.forTesting(db, _profile, remote);

    await cloud.pushDoseLog(log.id);

    expect(remote.existsCalls, [expectedRemoteId, expectedRemoteId]);
    expect(remote.createCalls, [expectedRemoteId]);
    expect(remote.docs[expectedRemoteId], {'takenBy': 'other-device'});
  });

  test('undo deletes the remote log and restores local stock', () async {
    final remote = _FakeDoseLogRemote();
    final cloud = _TestCloudSyncService(db, _profile, remote);
    final synced = SyncedPillboxRepository(local, cloud);

    await synced.takeDose(
      scheduleId: scheduleId,
      medicineId: medicineId,
      date: _doseDate,
      takenAt: _doseDate,
    );

    expect(remote.docs.keys, [expectedRemoteId]);
    var medicine = await (db.select(db.medicines)
          ..where((row) => row.id.equals(medicineId)))
        .getSingle();
    expect(medicine.quantity, 4);
    final log = await (db.select(db.intakeLogs)
          ..where((row) => row.scheduleId.equals(scheduleId)))
        .getSingle();
    expect(log.remoteId, expectedRemoteId);

    await synced.undoDose(log.id);

    expect(remote.deleteCalls, [expectedRemoteId]);
    expect(remote.docs, isEmpty);
    expect(cloud.pushedMedicineIds, [medicineId, medicineId]);
    medicine = await (db.select(db.medicines)
          ..where((row) => row.id.equals(medicineId)))
        .getSingle();
    expect(medicine.quantity, 5);
    final logsAfterUndo = await (db.select(db.intakeLogs)
          ..where((row) => row.scheduleId.equals(scheduleId)))
        .get();
    expect(logsAfterUndo, isEmpty);

    // A later dose on the same schedule and day can be created again.
    await synced.takeDose(
      scheduleId: scheduleId,
      medicineId: medicineId,
      date: _doseDate,
      takenAt: _doseDate,
    );
    expect(remote.createCalls, [expectedRemoteId, expectedRemoteId]);
    expect(remote.docs.keys, [expectedRemoteId]);
  });
}
