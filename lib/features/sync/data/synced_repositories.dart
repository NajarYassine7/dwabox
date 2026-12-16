import '../../../core/clock/clock.dart';
import '../../inventory/domain/inventory_models.dart';
import '../../inventory/domain/inventory_repository.dart';
import '../../pillbox/domain/pillbox_models.dart';
import '../../pillbox/domain/pillbox_repository.dart';
import '../../settings/domain/app_settings.dart';
import '../../settings/domain/settings_repository.dart';
import 'cloud_sync_service.dart';

/// Local-first inventory repository that mirrors every successful mutation to
/// Cloud Firestore. When [cloud] is null (signed out, tests or an unsupported
/// platform) DwaBox behaves exactly like the offline application.
class SyncedInventoryRepository implements InventoryRepository {
  SyncedInventoryRepository(this._local, this._cloud);

  final InventoryRepository _local;
  final CloudSyncService? _cloud;

  @override
  Stream<List<Medicine>> watchMedicines() => _local.watchMedicines();

  @override
  Stream<List<Category>> watchCategories() => _local.watchCategories();

  @override
  Future<int> addMedicine(MedicineDraft draft) async {
    _cloud?.requireManage();
    final id = await _local.addMedicine(draft);
    await _cloud?.pushMedicine(id);
    if (draft.photoPath != null) await _cloud?.pushMedicinePhoto(id);
    return id;
  }

  @override
  Future<void> updateMedicine(int id, MedicineDraft draft) async {
    _cloud?.requireManage();
    final photoBefore = await _cloud?.photoPathForMedicine(id);
    await _local.updateMedicine(id, draft);
    await _cloud?.pushMedicine(id);
    if (_cloud != null && photoBefore != draft.photoPath) {
      await _cloud.pushMedicinePhoto(id);
    }
  }

  @override
  Future<void> deleteMedicine(int id) async {
    _cloud?.requireManage();
    final remoteId = await _cloud?.remoteIdForMedicine(id);
    await _local.deleteMedicine(id);
    if (remoteId != null) {
      await _cloud?.deleteMedicine(remoteId);
    }
  }

  @override
  Future<void> adjustQuantity(int id, int delta) async {
    _cloud?.requireManage();
    await _local.adjustQuantity(id, delta);
    await _cloud?.pushMedicine(id);
  }

  @override
  Future<int> addCategory(String name) => _local.addCategory(name);

  @override
  Future<void> deleteCategory(int id) => _local.deleteCategory(id);
}

/// Local-first pillbox repository. Family members and schedules are
/// administrator-only; dose logging is open to administrators and members.
class SyncedPillboxRepository implements PillboxRepository {
  SyncedPillboxRepository(this._local, this._cloud);

  final PillboxRepository _local;
  final CloudSyncService? _cloud;

  @override
  Stream<List<FamilyMember>> watchMembers() => _local.watchMembers();

  @override
  Stream<List<IntakeSchedule>> watchSchedules() => _local.watchSchedules();

  @override
  Stream<List<IntakeLog>> watchLogsForDate(DateTime date) =>
      _local.watchLogsForDate(date);

  @override
  Stream<List<DoseOccurrence>> watchOccurrences(DateTime date) =>
      _local.watchOccurrences(date);

  @override
  Stream<List<IntakeLog>> watchRecentLogs({int limit = 100}) =>
      _local.watchRecentLogs(limit: limit);

  @override
  Future<int> addMember(
    String name, {
    int? colorValue,
    String? accountUid,
  }) async {
    _cloud?.requireManage();
    final id = await _local.addMember(
      name,
      colorValue: colorValue,
      accountUid: accountUid,
    );
    await _cloud?.pushMember(id);
    return id;
  }

  @override
  Future<void> updateMember(
    int id, {
    required String name,
    int? colorValue,
  }) async {
    _cloud?.requireManage();
    await _local.updateMember(id, name: name, colorValue: colorValue);
    await _cloud?.pushMember(id);
  }

  @override
  Future<void> deleteMember(int id) async {
    _cloud?.requireManage();
    final remoteId = await _cloud?.remoteIdForMember(id);
    await _local.deleteMember(id);
    if (remoteId != null) {
      await _cloud?.deleteMember(remoteId);
    }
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
  }) async {
    _cloud?.requireManage();
    final id = await _local.addSchedule(
      memberId: memberId,
      medicineId: medicineId,
      slot: slot,
      timeMinutes: timeMinutes,
      daysOfWeek: daysOfWeek,
      doseLabel: doseLabel,
      endDate: endDate,
    );
    await _cloud?.pushSchedule(id);
    return id;
  }

  @override
  Future<void> updateSchedule(IntakeSchedule schedule) async {
    _cloud?.requireManage();
    await _local.updateSchedule(schedule);
    await _cloud?.pushSchedule(schedule.id);
  }

  @override
  Future<void> deleteSchedule(int id) async {
    _cloud?.requireManage();
    final remoteId = await _cloud?.remoteIdForSchedule(id);
    await _local.deleteSchedule(id);
    if (remoteId != null) {
      await _cloud?.deleteSchedule(remoteId);
    }
  }

  @override
  Future<void> takeDose({
    required int scheduleId,
    required int medicineId,
    required DateTime date,
    required DateTime takenAt,
    int quantityDelta = 1,
  }) async {
    _cloud?.requireLogDose();
    await _local.takeDose(
      scheduleId: scheduleId,
      medicineId: medicineId,
      date: date,
      takenAt: takenAt,
      quantityDelta: quantityDelta,
    );
    final cloud = _cloud;
    if (cloud != null) {
      await cloud.pushMedicineQuantity(medicineId);
      await cloud.pushDoseForScheduleDay(
        scheduleId: scheduleId,
        day: isoDate(date),
      );
    }
  }

  @override
  Future<void> undoDose(int logId) async {
    _cloud?.requireLogDose();
    final cloud = _cloud;
    final remoteId = await cloud?.remoteIdForLog(logId);
    final medicineId = await cloud?.medicineIdForLog(logId);
    await _local.undoDose(logId);
    if (cloud != null) {
      if (remoteId != null) {
        await cloud.deleteDoseLog(remoteId);
      }
      if (medicineId != null) {
        await cloud.pushMedicineQuantity(medicineId);
      }
    }
  }

  @override
  Stream<List<Appointment>> watchAppointments() => _local.watchAppointments();

  @override
  Future<int> addAppointment({
    required int memberId,
    required String title,
    required DateTime scheduledAt,
    String? location,
    String? notes,
  }) async {
    _cloud?.requireManage();
    final id = await _local.addAppointment(
      memberId: memberId,
      title: title,
      scheduledAt: scheduledAt,
      location: location,
      notes: notes,
    );
    try {
      await _cloud?.pushAppointment(id);
    } catch (error) {
      // Saved locally; it will be pushed once the rules allow it.
      if (!error.toString().contains('permission-denied')) rethrow;
    }
    return id;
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
    _cloud?.requireManage();
    await _local.updateAppointment(
      id: id,
      memberId: memberId,
      title: title,
      scheduledAt: scheduledAt,
      location: location,
      notes: notes,
    );
    try {
      await _cloud?.pushAppointment(id);
    } catch (error) {
      // Saved locally; it will be pushed once the rules allow it.
      if (!error.toString().contains('permission-denied')) rethrow;
    }
  }

  @override
  Future<void> deleteAppointment(int id) async {
    _cloud?.requireManage();
    final remoteId = await _cloud?.remoteIdForAppointment(id);
    await _local.deleteAppointment(id);
    if (remoteId != null) {
      await _cloud?.deleteAppointment(remoteId);
    }
  }
}

/// Settings are shared by the household, so only administrators may save
/// them. Onboarding remains a device-local preference.
class SyncedSettingsRepository implements SettingsRepository {
  SyncedSettingsRepository(this._local, this._cloud);

  final SettingsRepository _local;
  final CloudSyncService? _cloud;

  @override
  Stream<AppSettings> watch() => _local.watch();

  @override
  Future<AppSettings> load() => _local.load();

  @override
  Future<void> save(AppSettings settings) async {
    _cloud?.requireManage();
    await _local.save(settings);
    await _cloud?.pushSettings(settings);
  }

  @override
  Future<void> setOnboarded(bool value) => _local.setOnboarded(value);
}
