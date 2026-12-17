import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:path_provider/path_provider.dart';

import '../../../core/db/app_database.dart';
import '../../../core/ids.dart';
import '../../auth/domain/auth_models.dart';
import '../../settings/domain/app_settings.dart';

/// Thrown before a local mutation when the signed-in role is not allowed to
/// perform it. The UI mirrors the same matrix, and Firestore rules enforce it
/// server-side as the last line of defence.
class SyncFailure implements Exception {
  const SyncFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Mirrors the local Drift cache to the household document tree in Cloud
/// Firestore and pulls remote changes back into SQLite.
///
/// Design notes:
/// * Writes are queued by the Firestore SDK when offline and replayed later.
/// * Local integer ids stay stable; each row also carries a [remoteId] used as
///   the Firestore document id.
/// * Pull is additive: remote documents are upserted locally but local rows
///   missing remotely are never deleted, which avoids data loss on a device
///   that still holds unsynchronised offline data.
/// Remote storage contract for immutable dose logs.
///
/// The Firestore rules allow creating and deleting dose-log documents but
/// forbid updating them, so the sync service checks existence before writing.
abstract class DoseLogRemote {
  Future<bool> exists(String remoteId);
  Future<void> create(String remoteId, Map<String, dynamic> data);
  Future<void> delete(String remoteId);
}

class _FirestoreDoseLogRemote implements DoseLogRemote {
  _FirestoreDoseLogRemote(this._collection);

  final CollectionReference<Map<String, dynamic>> _collection;

  @override
  Future<bool> exists(String remoteId) async =>
      (await _collection.doc(remoteId).get()).exists;

  @override
  Future<void> create(String remoteId, Map<String, dynamic> data) async {
    // No merge: an existing document must never be updated.
    await _collection.doc(remoteId).set(data);
  }

  @override
  Future<void> delete(String remoteId) => _collection.doc(remoteId).delete();
}

class CloudSyncService {
  CloudSyncService(
    FirebaseFirestore firestore,
    this._db,
    this._profile,
  ) : _firestore = firestore,
      _doseLogOverride = null;

  @visibleForTesting
  CloudSyncService.forTesting(
    this._db,
    this._profile,
    DoseLogRemote doseLogs,
  ) : _firestore = null,
      _doseLogOverride = doseLogs;

  final FirebaseFirestore? _firestore;
  final AppDatabase _db;
  final UserProfile _profile;
  final DoseLogRemote? _doseLogOverride;
  late final DoseLogRemote _doseLogs =
      _doseLogOverride ?? _FirestoreDoseLogRemote(_collection('doseLogs'));

  static const expirySoonDaysKey = 'expiry_soon_days';
  static const notificationsEnabledKey = 'notifications_enabled';
  static const doseRemindersEnabledKey = 'dose_reminders_enabled';
  static const expiryCheckHourKey = 'expiry_check_hour';
  static const _syncedHouseholdKey = 'synced_household_id';
  static const guardMarksKey = 'guard_marks';

  bool get canManage => _profile.canManageHousehold;
  bool get canLog => _profile.canLogDoses;

  DocumentReference<Map<String, dynamic>> get _household =>
      _firestore!.collection('households').doc(_profile.householdId);

  CollectionReference<Map<String, dynamic>> _collection(String name) =>
      _household.collection(name);

  void requireManage() {
    if (!canManage) {
      throw const SyncFailure(
        'Action réservée à l’administrateur du foyer.',
      );
    }
  }

  void requireLogDose() {
    if (!canLog) {
      throw const SyncFailure(
        'Votre rôle de lecteur ne permet pas d’enregistrer une prise.',
      );
    }
  }

  // -------------------------------------------------------------------------
  // Full synchronisation
  // -------------------------------------------------------------------------

  /// Pulls every household collection into the local database.
  Future<void> pullAll() async {
    await _ensureHouseholdScope();
    await _pullMembers();
    await _pullMedicines();
    await _pullSchedules();
    await _pullLogs();
    await _pullSettings();
    await _pullGuardMarks();
    await _optionalCollection(_pullAppointments);
  }

  /// Collections added after the first release are skipped, instead of
  /// failing the whole sync, while the household's Firestore rules have not
  /// been redeployed yet.
  Future<void> _optionalCollection(Future<void> Function() action) async {
    try {
      await action();
    } on FirebaseException catch (error) {
      if (error.code != 'permission-denied') rethrow;
    }
  }

  /// Prevents data from two households leaking into the same SQLite cache when
  /// several accounts use the same device. The first account keeps the data
  /// that was created offline before Firebase was configured; switching to a
  /// different household clears the shared tables before the pull.
  Future<void> _ensureHouseholdScope() async {
    final rows = await _db.select(_db.appSettingsTable).get();
    final map = {for (final row in rows) row.key: row.value};
    final previous = map[_syncedHouseholdKey];
    if (previous == _profile.householdId) return;

    if (previous != null) {
      await _db.transaction(() async {
        await _db.delete(_db.intakeLogs).go();
        await _db.delete(_db.appointments).go();
        await _db.delete(_db.intakeSchedules).go();
        await _db.delete(_db.familyMembers).go();
        await _db.delete(_db.medicines).go();
        for (final key in [
          expirySoonDaysKey,
          notificationsEnabledKey,
          doseRemindersEnabledKey,
          expiryCheckHourKey,
          guardMarksKey,
        ]) {
          await (_db.delete(_db.appSettingsTable)
                ..where((row) => row.key.equals(key)))
              .go();
        }
      });
    }

    await _putSetting(_syncedHouseholdKey, _profile.householdId);
  }

  /// Uploads local rows to the household. Administrator only, because it can
  /// overwrite shared documents with this device's snapshot.
  Future<void> pushAll() async {
    requireManage();
    await _pushMembers();
    await _pushMedicines();
    await _pushSchedules();
    await _pushLogs();
    await pushSettingsFromLocal();
    await _optionalCollection(_pushAppointments);
  }

  // -------------------------------------------------------------------------
  // Medicines
  // -------------------------------------------------------------------------

  Future<void> pushMedicine(int id) async {
    requireManage();
    final row = await (_db.select(_db.medicines)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    if (row == null) return;
    final remoteId = await _ensureMedicineRemoteId(row);
    final categoryName = await _categoryName(row.categoryId);

    await _collection('medicines').doc(remoteId).set({
      'name': row.name,
      'categoryName': categoryName,
      'quantity': row.quantity,
      'expiryDate':
          row.expiryDate == null ? null : Timestamp.fromDate(row.expiryDate!),
      'lowStockThreshold': row.lowStockThreshold,
      'createdAt': Timestamp.fromDate(row.createdAt),
      'updatedAt': Timestamp.fromDate(row.updatedAt),
      'updatedBy': _profile.uid,
    }, SetOptions(merge: true));
  }

  /// Members may only decrement/restore stock, so the write is narrowed to the
  /// fields the security rules accept for the `member` role.
  Future<void> pushMedicineQuantity(int id) async {
    requireLogDose();
    final row = await (_db.select(_db.medicines)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    if (row == null) return;
    final remoteId = await _ensureMedicineRemoteId(row);
    await _collection('medicines').doc(remoteId).set({
      'quantity': row.quantity,
      'updatedAt': Timestamp.fromDate(row.updatedAt),
      'updatedBy': _profile.uid,
    }, SetOptions(merge: true));
  }

  Future<void> deleteMedicine(String remoteId) async {
    requireManage();
    await _collection('medicines').doc(remoteId).delete();
    await _collection('medicines').doc(_photoDocId(remoteId)).delete();
  }

  // -------------------------------------------------------------------------
  // Medicine photos
  //
  // Firebase Storage needs a paid plan, so a compressed copy of the photo is
  // kept in a side document `medicines/{remoteId}__photo` (base64). The
  // deployed rules already allow it, and older app versions skip it because
  // it has no name.
  // -------------------------------------------------------------------------

  static const maxPhotoBytes = 700 * 1024;

  String _photoDocId(String medicineRemoteId) => '${medicineRemoteId}__photo';

  Future<String?> photoPathForMedicine(int id) async {
    final row = await (_db.select(_db.medicines)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    return row?.photoPath;
  }

  Future<void> pushMedicinePhoto(int id) async {
    requireManage();
    if (kIsWeb) return;
    final row = await (_db.select(_db.medicines)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    if (row == null) return;
    final remoteId = await _ensureMedicineRemoteId(row);
    final doc = _collection('medicines').doc(_photoDocId(remoteId));
    final path = row.photoPath;
    if (path == null || !File(path).existsSync()) {
      await doc.delete();
      return;
    }
    final bytes = await File(path).readAsBytes();
    if (bytes.length > maxPhotoBytes) {
      throw const SyncFailure(
        'Photo trop lourde pour être partagée (700 Ko max). Reprenez-la.',
      );
    }
    await doc.set({
      'photoOf': remoteId,
      'data': base64Encode(bytes),
      'updatedAt': Timestamp.now(),
      'updatedBy': _profile.uid,
    });
  }

  Future<void> _pullPhotos(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) async {
    if (kIsWeb) return;
    Directory? folder;
    for (final doc in docs) {
      final data = doc.data();
      final photoOf = data['photoOf'] as String?;
      final encoded = data['data'] as String?;
      if (photoOf == null || encoded == null) continue;
      final medicine = await (_db.select(_db.medicines)
            ..where((t) => t.remoteId.equals(photoOf)))
          .getSingleOrNull();
      if (medicine == null) continue;
      final stamp = _asDate(data['updatedAt'])?.millisecondsSinceEpoch ?? 0;
      final fileName = '${photoOf}_$stamp.jpg';
      final current = medicine.photoPath;
      if (current != null &&
          current.endsWith(fileName) &&
          File(current).existsSync()) {
        continue;
      }
      folder ??= Directory(
        '${(await getApplicationDocumentsDirectory()).path}/medicine_photos',
      );
      if (!folder.existsSync()) folder.createSync(recursive: true);
      final file = File('${folder.path}/$fileName');
      await file.writeAsBytes(base64Decode(encoded));
      await (_db.update(_db.medicines)
            ..where((t) => t.id.equals(medicine.id)))
          .write(MedicinesCompanion(photoPath: Value(file.path)));
    }
  }

  // -------------------------------------------------------------------------
  // Family members
  // -------------------------------------------------------------------------

  Future<void> pushMember(int id) async {
    requireManage();
    final row = await (_db.select(_db.familyMembers)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    if (row == null) return;
    final remoteId = await _ensureMemberRemoteId(row);
    await _collection('familyMembers').doc(remoteId).set({
      'name': row.name,
      'colorValue': row.colorValue,
      'accountUid': row.accountUid,
      'createdAt': Timestamp.fromDate(row.createdAt),
      'updatedBy': _profile.uid,
    }, SetOptions(merge: true));
  }

  Future<void> deleteMember(String remoteId) async {
    requireManage();
    await _collection('familyMembers').doc(remoteId).delete();
  }

  // -------------------------------------------------------------------------
  // Schedules
  // -------------------------------------------------------------------------

  Future<void> pushSchedule(int id) async {
    requireManage();
    final row = await (_db.select(_db.intakeSchedules)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    if (row == null) return;
    final memberRemoteId = await _memberRemoteId(row.memberId);
    final medicineRemoteId = await _medicineRemoteId(row.medicineId);
    if (memberRemoteId == null || medicineRemoteId == null) return;

    final remoteId = await _ensureScheduleRemoteId(row);
    await _collection('schedules').doc(remoteId).set({
      'memberRemoteId': memberRemoteId,
      'medicineRemoteId': medicineRemoteId,
      'slot': row.slot,
      'timeMinutes': row.timeMinutes,
      'daysOfWeek': row.daysOfWeek,
      'doseLabel': row.doseLabel,
      'active': row.active,
      'endDate':
          row.endDate == null ? null : Timestamp.fromDate(row.endDate!),
      'createdAt': Timestamp.fromDate(row.createdAt),
      'updatedBy': _profile.uid,
    }, SetOptions(merge: true));
  }

  Future<void> deleteSchedule(String remoteId) async {
    requireManage();
    await _collection('schedules').doc(remoteId).delete();
  }

  // -------------------------------------------------------------------------
  // Appointments
  //
  // Stored in the `schedules` collection with `kind: appointment`, which the
  // deployed security rules already allow for administrators. Older app
  // versions skip these documents because they have no medicine.
  // -------------------------------------------------------------------------

  static const appointmentKind = 'appointment';

  Future<void> pushAppointment(int id) async {
    requireManage();
    final row = await (_db.select(_db.appointments)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    if (row == null) return;
    final memberRemoteId = await _memberRemoteId(row.memberId);
    if (memberRemoteId == null) return;
    var remoteId = row.remoteId;
    if (remoteId == null || remoteId.isEmpty) {
      remoteId = newRemoteId();
      await (_db.update(_db.appointments)..where((t) => t.id.equals(row.id)))
          .write(AppointmentsCompanion(remoteId: Value(remoteId)));
    }
    await _collection('schedules').doc(remoteId).set({
      'kind': appointmentKind,
      'memberRemoteId': memberRemoteId,
      'title': row.title,
      'location': row.location,
      'scheduledAt': Timestamp.fromDate(row.scheduledAt),
      'notes': row.notes,
      'createdAt': Timestamp.fromDate(row.createdAt),
      'updatedBy': _profile.uid,
    }, SetOptions(merge: true));
  }

  Future<void> deleteAppointment(String remoteId) async {
    requireManage();
    await _collection('schedules').doc(remoteId).delete();
  }

  Future<String?> remoteIdForAppointment(int localId) async {
    final row = await (_db.select(_db.appointments)
          ..where((t) => t.id.equals(localId)))
        .getSingleOrNull();
    return row?.remoteId;
  }

  // -------------------------------------------------------------------------
  // Dose logs
  // -------------------------------------------------------------------------

  Future<void> pushDoseLog(int logId) async {
    requireLogDose();
    final row = await (_db.select(_db.intakeLogs)..where((t) => t.id.equals(logId)))
        .getSingleOrNull();
    if (row == null) return;
    final scheduleRemoteId = await _scheduleRemoteId(row.scheduleId);
    final medicineRemoteId = await _medicineRemoteId(row.medicineId);
    if (scheduleRemoteId == null || medicineRemoteId == null) return;

    // Deterministic document id: one intake per schedule and calendar day,
    // even when two devices log the same dose concurrently.
    final remoteId = _doseLogDocId(scheduleRemoteId, row.date);
    if (row.remoteId != remoteId) {
      await (_db.update(_db.intakeLogs)..where((t) => t.id.equals(row.id)))
          .write(IntakeLogsCompanion(remoteId: Value(remoteId)));
    }

    // Dose logs are immutable in Firestore: an existing document is already
    // synchronized and must not be updated. The local remoteId may have been
    // assigned before an earlier write failed, so existence is checked against
    // the remote store rather than relying on the local value.
    if (await _doseLogs.exists(remoteId)) return;

    try {
      await _doseLogs.create(remoteId, {
        'scheduleRemoteId': scheduleRemoteId,
        'medicineRemoteId': medicineRemoteId,
        'date': row.date,
        'takenAt': Timestamp.fromDate(row.takenAt),
        'quantityDelta': row.quantityDelta,
        'takenBy': _profile.uid,
      });
    } on FirebaseException catch (error) {
      if (error.code == 'permission-denied') {
        // Another device may have created the same deterministic document
        // between our existence check and this write. A concurrent creation is
        // a success; a genuine denial is rethrown below.
        try {
          if (await _doseLogs.exists(remoteId)) return;
        } on FirebaseException {
          // Fall through and surface the original write failure.
        }
      }
      rethrow;
    }
  }

  String _doseLogDocId(String scheduleRemoteId, String day) =>
      '$scheduleRemoteId-$day';

  Future<void> deleteDoseLog(String remoteId) async {
    requireLogDose();
    await _doseLogs.delete(remoteId);
  }

  /// Pushes the log created for [scheduleId] on the ISO day [day].
  Future<void> pushDoseForScheduleDay({
    required int scheduleId,
    required String day,
  }) async {
    final row = await (_db.select(_db.intakeLogs)
          ..where(
            (t) => t.scheduleId.equals(scheduleId) & t.date.equals(day),
          ))
        .getSingleOrNull();
    if (row == null) return;
    await pushDoseLog(row.id);
  }

  /// Medicine affected by a log, used after an undo to restore the quantity.
  Future<int?> medicineIdForLog(int logId) async {
    final row = await (_db.select(_db.intakeLogs)..where((t) => t.id.equals(logId)))
        .getSingleOrNull();
    return row?.medicineId;
  }

  // -------------------------------------------------------------------------
  // Settings
  // -------------------------------------------------------------------------

  Future<void> pushSettings(AppSettings settings) async {
    requireManage();
    await _household.collection('settings').doc('app').set({
      'expirySoonDays': settings.expirySoonDays,
      'notificationsEnabled': settings.notificationsEnabled,
      'doseRemindersEnabled': settings.doseRemindersEnabled,
      'expiryCheckHour': settings.expiryCheckHour,
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': _profile.uid,
    }, SetOptions(merge: true));
  }

  /// On-call pharmacies marked by the administrator, shared as a JSON list
  /// in `settings/guards` (the deployed rules allow any settings document).
  Future<void> pushGuardMarks(String json) async {
    requireManage();
    await _household.collection('settings').doc('guards').set({
      'marks': json,
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': _profile.uid,
    });
  }

  Future<void> _pullGuardMarks() async {
    final doc = await _household.collection('settings').doc('guards').get();
    final marks = doc.data()?['marks'];
    if (marks is String) await _putSetting(guardMarksKey, marks);
  }

  Future<void> pushSettingsFromLocal() async {
    final rows = await _db.select(_db.appSettingsTable).get();
    final map = {for (final row in rows) row.key: row.value};
    final settings = AppSettings(
      expirySoonDays:
          int.tryParse(map[expirySoonDaysKey] ?? '')?.clamp(0, 365) ?? 30,
      notificationsEnabled: map[notificationsEnabledKey] != 'false',
      doseRemindersEnabled: map[doseRemindersEnabledKey] != 'false',
      expiryCheckHour:
          int.tryParse(map[expiryCheckHourKey] ?? '')?.clamp(0, 23) ?? 8,
      onboarded: map['onboarded'] == 'true',
    );
    await pushSettings(settings);
  }

  // -------------------------------------------------------------------------
  // Local id helpers
  // -------------------------------------------------------------------------

  Future<String?> _categoryName(int? categoryId) async {
    if (categoryId == null) return null;
    final category = await (_db.select(_db.categories)
          ..where((t) => t.id.equals(categoryId)))
        .getSingleOrNull();
    return category?.name;
  }

  Future<int?> _categoryIdForName(String? name) async {
    final trimmed = name?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    final existing = await (_db.select(_db.categories)
          ..where((t) => t.name.equals(trimmed)))
        .getSingleOrNull();
    if (existing != null) return existing.id;
    return _db.into(_db.categories).insert(
          CategoriesCompanion.insert(name: trimmed, sortOrder: const Value(99)),
        );
  }

  Future<String> _ensureMedicineRemoteId(MedicineRow row) async {
    if (row.remoteId != null && row.remoteId!.isNotEmpty) return row.remoteId!;
    final id = newRemoteId();
    await (_db.update(_db.medicines)..where((t) => t.id.equals(row.id)))
        .write(MedicinesCompanion(remoteId: Value(id)));
    return id;
  }

  Future<String> _ensureMemberRemoteId(FamilyMemberRow row) async {
    if (row.remoteId != null && row.remoteId!.isNotEmpty) return row.remoteId!;
    final id = newRemoteId();
    await (_db.update(_db.familyMembers)..where((t) => t.id.equals(row.id)))
        .write(FamilyMembersCompanion(remoteId: Value(id)));
    return id;
  }

  Future<String> _ensureScheduleRemoteId(IntakeScheduleRow row) async {
    if (row.remoteId != null && row.remoteId!.isNotEmpty) return row.remoteId!;
    final id = newRemoteId();
    await (_db.update(_db.intakeSchedules)..where((t) => t.id.equals(row.id)))
        .write(IntakeSchedulesCompanion(remoteId: Value(id)));
    return id;
  }

  Future<String?> _memberRemoteId(int localId) async {
    final row = await (_db.select(_db.familyMembers)
          ..where((t) => t.id.equals(localId)))
        .getSingleOrNull();
    if (row == null) return null;
    return _ensureMemberRemoteId(row);
  }

  Future<String?> _medicineRemoteId(int localId) async {
    final row = await (_db.select(_db.medicines)..where((t) => t.id.equals(localId)))
        .getSingleOrNull();
    if (row == null) return null;
    return _ensureMedicineRemoteId(row);
  }

  Future<String?> _scheduleRemoteId(int localId) async {
    final row = await (_db.select(_db.intakeSchedules)
          ..where((t) => t.id.equals(localId)))
        .getSingleOrNull();
    if (row == null) return null;
    return _ensureScheduleRemoteId(row);
  }

  /// Remote ids used by the wrap-around repositories before deleting a row.
  Future<String?> remoteIdForMedicine(int localId) async {
    final row = await (_db.select(_db.medicines)..where((t) => t.id.equals(localId)))
        .getSingleOrNull();
    return row?.remoteId;
  }

  Future<String?> remoteIdForMember(int localId) async {
    final row = await (_db.select(_db.familyMembers)
          ..where((t) => t.id.equals(localId)))
        .getSingleOrNull();
    return row?.remoteId;
  }

  Future<String?> remoteIdForSchedule(int localId) async {
    final row = await (_db.select(_db.intakeSchedules)
          ..where((t) => t.id.equals(localId)))
        .getSingleOrNull();
    return row?.remoteId;
  }

  Future<String?> remoteIdForLog(int localId) async {
    final row = await (_db.select(_db.intakeLogs)..where((t) => t.id.equals(localId)))
        .getSingleOrNull();
    return row?.remoteId;
  }

  // -------------------------------------------------------------------------
  // Push helpers
  // -------------------------------------------------------------------------

  Future<void> _pushMembers() async {
    final rows = await _db.select(_db.familyMembers).get();
    for (final row in rows) {
      await pushMember(row.id);
    }
  }

  Future<void> _pushMedicines() async {
    final rows = await _db.select(_db.medicines).get();
    for (final row in rows) {
      await pushMedicine(row.id);
    }
  }

  Future<void> _pushSchedules() async {
    final rows = await _db.select(_db.intakeSchedules).get();
    for (final row in rows) {
      await pushSchedule(row.id);
    }
  }

  Future<void> _pushAppointments() async {
    final rows = await _db.select(_db.appointments).get();
    for (final row in rows) {
      await pushAppointment(row.id);
    }
  }

  Future<void> _pushLogs() async {
    final rows = await _db.select(_db.intakeLogs).get();
    for (final row in rows) {
      await pushDoseLog(row.id);
    }
  }

  // -------------------------------------------------------------------------
  // Pull helpers
  // -------------------------------------------------------------------------

  Future<void> _pullMembers() async {
    final snapshot = await _collection('familyMembers').get();
    for (final doc in snapshot.docs) {
      final data = doc.data();
      final existing = await (_db.select(_db.familyMembers)
            ..where((t) => t.remoteId.equals(doc.id)))
          .getSingleOrNull();
      final name = (data['name'] as String?)?.trim();
      if (name == null || name.isEmpty) continue;
      final colorValue = data['colorValue'] as int?;
      final accountUid = data['accountUid'] as String?;
      final createdAt = _asDate(data['createdAt']) ?? DateTime.now();
      if (existing == null) {
        await _db.into(_db.familyMembers).insert(
              FamilyMembersCompanion.insert(
                name: name,
                colorValue: Value(colorValue),
                createdAt: Value(createdAt),
                remoteId: Value(doc.id),
                accountUid: Value(accountUid),
              ),
            );
      } else {
        await (_db.update(_db.familyMembers)
              ..where((t) => t.id.equals(existing.id)))
            .write(
          FamilyMembersCompanion(
            name: Value(name),
            colorValue: Value(colorValue),
            accountUid: Value(accountUid),
          ),
        );
      }
    }
  }

  Future<void> _pullMedicines() async {
    final snapshot = await _collection('medicines').get();
    final photoDocs = <QueryDocumentSnapshot<Map<String, dynamic>>>[];
    for (final doc in snapshot.docs) {
      final data = doc.data();
      if (data['photoOf'] != null) {
        photoDocs.add(doc);
        continue;
      }
      final name = (data['name'] as String?)?.trim();
      if (name == null || name.isEmpty) continue;
      final categoryId = await _categoryIdForName(
        data['categoryName'] as String?,
      );
      final quantity = _asInt(data['quantity'], fallback: 0);
      final threshold = _asInt(data['lowStockThreshold'], fallback: 3);
      final expiry = _asDate(data['expiryDate']);
      final createdAt = _asDate(data['createdAt']) ?? DateTime.now();
      final updatedAt = _asDate(data['updatedAt']) ?? createdAt;

      final existing = await (_db.select(_db.medicines)
            ..where((t) => t.remoteId.equals(doc.id)))
          .getSingleOrNull();
      if (existing == null) {
        await _db.into(_db.medicines).insert(
              MedicinesCompanion.insert(
                name: name,
                categoryId: Value(categoryId),
                quantity: Value(quantity),
                expiryDate: Value(expiry),
                lowStockThreshold: Value(threshold),
                createdAt: Value(createdAt),
                updatedAt: Value(updatedAt),
                remoteId: Value(doc.id),
              ),
            );
      } else {
        await (_db.update(_db.medicines)
              ..where((t) => t.id.equals(existing.id)))
            .write(
          MedicinesCompanion(
            name: Value(name),
            categoryId: Value(categoryId),
            quantity: Value(quantity),
            expiryDate: Value(expiry),
            lowStockThreshold: Value(threshold),
            updatedAt: Value(updatedAt),
          ),
        );
      }
    }
    await _pullPhotos(photoDocs);
  }

  Future<void> _pullSchedules() async {
    final snapshot = await _collection('schedules').get();
    for (final doc in snapshot.docs) {
      final data = doc.data();
      if (data['kind'] == appointmentKind) continue;
      final memberRemoteId = data['memberRemoteId'] as String?;
      final medicineRemoteId = data['medicineRemoteId'] as String?;
      if (memberRemoteId == null || medicineRemoteId == null) continue;

      final member = await (_db.select(_db.familyMembers)
            ..where((t) => t.remoteId.equals(memberRemoteId)))
          .getSingleOrNull();
      final medicine = await (_db.select(_db.medicines)
            ..where((t) => t.remoteId.equals(medicineRemoteId)))
          .getSingleOrNull();
      if (member == null || medicine == null) continue;

      final timeMinutes = _asInt(data['timeMinutes'], fallback: 480);
      final daysOfWeek = _asInt(data['daysOfWeek'], fallback: 127);
      final existing = await (_db.select(_db.intakeSchedules)
            ..where((t) => t.remoteId.equals(doc.id)))
          .getSingleOrNull();
      if (existing == null) {
        await _db.into(_db.intakeSchedules).insert(
              IntakeSchedulesCompanion.insert(
                memberId: member.id,
                medicineId: medicine.id,
                slot: (data['slot'] as String?) ?? 'matin',
                timeMinutes: timeMinutes.clamp(0, 1439),
                daysOfWeek: Value(daysOfWeek.clamp(0, 127)),
                doseLabel: Value(data['doseLabel'] as String?),
                active: Value(data['active'] as bool? ?? true),
                createdAt: Value(_asDate(data['createdAt']) ?? DateTime.now()),
                remoteId: Value(doc.id),
                endDate: Value(_asDate(data['endDate'])),
              ),
            );
      } else {
        await (_db.update(_db.intakeSchedules)
              ..where((t) => t.id.equals(existing.id)))
            .write(
          IntakeSchedulesCompanion(
            memberId: Value(member.id),
            medicineId: Value(medicine.id),
            slot: Value((data['slot'] as String?) ?? 'matin'),
            timeMinutes: Value(timeMinutes.clamp(0, 1439)),
            daysOfWeek: Value(daysOfWeek.clamp(0, 127)),
            doseLabel: Value(data['doseLabel'] as String?),
            active: Value(data['active'] as bool? ?? true),
            endDate: Value(_asDate(data['endDate'])),
          ),
        );
      }
    }
  }

  Future<void> _pullLogs() async {
    final snapshot = await _collection('doseLogs').get();
    for (final doc in snapshot.docs) {
      final data = doc.data();
      final scheduleRemoteId = data['scheduleRemoteId'] as String?;
      final medicineRemoteId = data['medicineRemoteId'] as String?;
      final date = data['date'] as String?;
      if (scheduleRemoteId == null ||
          medicineRemoteId == null ||
          date == null) {
        continue;
      }
      final schedule = await (_db.select(_db.intakeSchedules)
            ..where((t) => t.remoteId.equals(scheduleRemoteId)))
          .getSingleOrNull();
      final medicine = await (_db.select(_db.medicines)
            ..where((t) => t.remoteId.equals(medicineRemoteId)))
          .getSingleOrNull();
      if (schedule == null || medicine == null) continue;

      final takenAt = _asDate(data['takenAt']) ?? DateTime.now();
      final quantityDelta = _asInt(data['quantityDelta'], fallback: 1);
      final existing = await (_db.select(_db.intakeLogs)
            ..where((t) => t.remoteId.equals(doc.id)))
          .getSingleOrNull();
      if (existing != null) continue;

      // The unique (schedule, date) key may already be filled by a local row
      // that has not been pushed yet: attach the remote id to it instead of
      // violating the constraint.
      final sameDay = await (_db.select(_db.intakeLogs)
            ..where(
              (t) => t.scheduleId.equals(schedule.id) & t.date.equals(date),
            ))
          .getSingleOrNull();
      if (sameDay != null) {
        await (_db.update(_db.intakeLogs)
              ..where((t) => t.id.equals(sameDay.id)))
            .write(IntakeLogsCompanion(remoteId: Value(doc.id)));
        continue;
      }

      await _db.into(_db.intakeLogs).insert(
            IntakeLogsCompanion.insert(
              scheduleId: schedule.id,
              medicineId: medicine.id,
              date: date,
              takenAt: takenAt,
              quantityDelta: Value(quantityDelta),
              remoteId: Value(doc.id),
            ),
          );
    }
  }

  Future<void> _pullAppointments() async {
    final snapshot = await _collection('schedules')
        .where('kind', isEqualTo: appointmentKind)
        .get();
    for (final doc in snapshot.docs) {
      final data = doc.data();
      final memberRemoteId = data['memberRemoteId'] as String?;
      final title = (data['title'] as String?)?.trim();
      final scheduledAt = _asDate(data['scheduledAt']);
      if (memberRemoteId == null ||
          title == null ||
          title.isEmpty ||
          scheduledAt == null) {
        continue;
      }
      final member = await (_db.select(_db.familyMembers)
            ..where((t) => t.remoteId.equals(memberRemoteId)))
          .getSingleOrNull();
      if (member == null) continue;
      final existing = await (_db.select(_db.appointments)
            ..where((t) => t.remoteId.equals(doc.id)))
          .getSingleOrNull();
      if (existing == null) {
        await _db.into(_db.appointments).insert(
              AppointmentsCompanion.insert(
                memberId: member.id,
                title: title,
                scheduledAt: scheduledAt,
                location: Value(data['location'] as String?),
                notes: Value(data['notes'] as String?),
                createdAt:
                    Value(_asDate(data['createdAt']) ?? DateTime.now()),
                remoteId: Value(doc.id),
              ),
            );
      } else {
        await (_db.update(_db.appointments)
              ..where((t) => t.id.equals(existing.id)))
            .write(
          AppointmentsCompanion(
            memberId: Value(member.id),
            title: Value(title),
            scheduledAt: Value(scheduledAt),
            location: Value(data['location'] as String?),
            notes: Value(data['notes'] as String?),
          ),
        );
      }
    }
  }

  Future<void> _pullSettings() async {
    final doc = await _household.collection('settings').doc('app').get();
    final data = doc.data();
    if (data == null) return;
    final expirySoonDays =
        _asInt(data['expirySoonDays'], fallback: 30).clamp(0, 365);
    await _putSetting(expirySoonDaysKey, expirySoonDays.toString());
    if (data['notificationsEnabled'] is bool) {
      await _putSetting(
        notificationsEnabledKey,
        (data['notificationsEnabled'] as bool).toString(),
      );
    }
    if (data['doseRemindersEnabled'] is bool) {
      await _putSetting(
        doseRemindersEnabledKey,
        (data['doseRemindersEnabled'] as bool).toString(),
      );
    }
    if (data['expiryCheckHour'] is int) {
      await _putSetting(
        expiryCheckHourKey,
        (data['expiryCheckHour'] as int).clamp(0, 23).toString(),
      );
    }
  }

  Future<void> _putSetting(String key, String value) {
    return _db.into(_db.appSettingsTable).insertOnConflictUpdate(
          AppSettingsTableCompanion.insert(key: key, value: value),
        );
  }

  int _asInt(Object? value, {required int fallback}) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? fallback;
    return fallback;
  }

  DateTime? _asDate(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }
}
