import 'pillbox_models.dart';

abstract interface class PillboxRepository {
  Stream<List<FamilyMember>> watchMembers();

  Stream<List<IntakeSchedule>> watchSchedules();

  Stream<List<IntakeLog>> watchLogsForDate(DateTime date);

  /// Active schedules for [date] joined with member, medicine and today's log.
  Stream<List<DoseOccurrence>> watchOccurrences(DateTime date);

  /// Most recent intake logs first, used by the history view.
  Stream<List<IntakeLog>> watchRecentLogs({int limit = 100});

  Future<int> addMember(String name, {int? colorValue, String? accountUid});

  Future<void> updateMember(int id, {required String name, int? colorValue});

  Future<void> deleteMember(int id);

  Future<int> addSchedule({
    required int memberId,
    required int medicineId,
    required IntakeSlot slot,
    required int timeMinutes,
    required int daysOfWeek,
    String? doseLabel,
    DateTime? endDate,
  });

  Future<void> updateSchedule(IntakeSchedule schedule);

  Future<void> deleteSchedule(int id);

  /// Inserts the log and decrements the medicine quantity in one transaction.
  /// Calling it twice for the same schedule/day is a no-op.
  Future<void> takeDose({
    required int scheduleId,
    required int medicineId,
    required DateTime date,
    required DateTime takenAt,
    int quantityDelta = 1,
  });

  /// Deletes the log and restores the quantity that was decremented.
  Future<void> undoDose(int logId);

  Stream<List<Appointment>> watchAppointments();

  Future<int> addAppointment({
    required int memberId,
    required String title,
    required DateTime scheduledAt,
    String? location,
    String? notes,
  });

  /// Updates an existing appointment in place, keeping its identity.
  Future<void> updateAppointment({
    required int id,
    required int memberId,
    required String title,
    required DateTime scheduledAt,
    String? location,
    String? notes,
  });

  Future<void> deleteAppointment(int id);
}
