import '../../../core/clock/clock.dart';
import '../../inventory/domain/inventory_models.dart';

class FamilyMember {
  const FamilyMember({
    required this.id,
    required this.name,
    required this.colorValue,
    required this.createdAt,
    this.accountUid,
  });

  final int id;
  final String name;
  final int? colorValue;
  final DateTime createdAt;

  /// Firebase uid when this profile belongs to a household account.
  final String? accountUid;
}

enum IntakeSlot {
  matin('matin', 0),
  midi('midi', 1),
  soir('soir', 2),
  autre('autre', 3);

  const IntakeSlot(this.storageKey, this.order);

  final String storageKey;
  final int order;

  static IntakeSlot fromStorage(String value) {
    return IntakeSlot.values.firstWhere(
      (slot) => slot.storageKey == value,
      orElse: () => IntakeSlot.autre,
    );
  }
}

class IntakeSchedule {
  const IntakeSchedule({
    required this.id,
    required this.memberId,
    required this.medicineId,
    required this.slot,
    required this.timeMinutes,
    required this.daysOfWeek,
    required this.doseLabel,
    required this.active,
    required this.createdAt,
    this.endDate,
  });

  final int id;
  final int memberId;
  final int medicineId;
  final IntakeSlot slot;
  final int timeMinutes;
  final int daysOfWeek;
  final String? doseLabel;
  final bool active;
  final DateTime createdAt;

  /// Last day of the treatment (inclusive), or null for an ongoing one.
  final DateTime? endDate;

  bool runsOn(DateTime date) =>
      active && Weekdays.includes(daysOfWeek, date) && !isFinishedOn(date);

  /// True once [date] is after the last day of the treatment.
  bool isFinishedOn(DateTime date) =>
      endDate != null && dateOnly(date).isAfter(dateOnly(endDate!));

  /// 1-based day of the treatment and its total length, when it has an end.
  ({int day, int total})? treatmentProgress(DateTime date) {
    final end = endDate;
    if (end == null) return null;
    final start = dateOnly(createdAt);
    final total = dateOnly(end).difference(start).inDays + 1;
    final day = dateOnly(date).difference(start).inDays + 1;
    if (total <= 0) return null;
    return (day: day.clamp(1, total), total: total);
  }

  IntakeSchedule copyWith({
    int? memberId,
    int? medicineId,
    IntakeSlot? slot,
    int? timeMinutes,
    int? daysOfWeek,
    String? doseLabel,
    bool? active,
    DateTime? endDate,
    bool clearEndDate = false,
  }) {
    return IntakeSchedule(
      id: id,
      memberId: memberId ?? this.memberId,
      medicineId: medicineId ?? this.medicineId,
      slot: slot ?? this.slot,
      timeMinutes: timeMinutes ?? this.timeMinutes,
      daysOfWeek: daysOfWeek ?? this.daysOfWeek,
      doseLabel: doseLabel ?? this.doseLabel,
      active: active ?? this.active,
      createdAt: createdAt,
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
    );
  }
}

class IntakeLog {
  const IntakeLog({
    required this.id,
    required this.scheduleId,
    required this.medicineId,
    required this.date,
    required this.takenAt,
    required this.quantityDelta,
  });

  final int id;
  final int scheduleId;
  final int medicineId;

  /// Local calendar day at midnight.
  final DateTime date;
  final DateTime takenAt;
  final int quantityDelta;
}

/// A schedule occurrence on a given day, joined with its medicine and member.
class DoseOccurrence {
  const DoseOccurrence({
    required this.schedule,
    required this.medicine,
    required this.member,
    required this.log,
  });

  final IntakeSchedule schedule;
  final Medicine medicine;
  final FamilyMember member;
  final IntakeLog? log;

  bool get isTaken => log != null;

  int get timeMinutes => schedule.timeMinutes;

  String get timeLabel => formatMinutes(schedule.timeMinutes);

  String get slotLabel => switch (schedule.slot) {
        IntakeSlot.matin => 'Matin',
        IntakeSlot.midi => 'Midi',
        IntakeSlot.soir => 'Soir',
        IntakeSlot.autre => schedule.doseLabel ?? 'Autre',
      };
}

class Weekdays {
  const Weekdays._();

  static const int everyDay = 127;

  /// Monday = bit 0, Sunday = bit 6.
  static int bitFor(DateTime date) => 1 << (date.weekday - 1);

  static bool includes(int mask, DateTime date) =>
      (mask & bitFor(date)) != 0;

  static bool isEveryDay(int mask) => mask & everyDay == everyDay;

  static int toggle(int mask, int weekday) {
    final bit = 1 << (weekday - 1);
    return (mask & bit) != 0 ? (mask & ~bit) : (mask | bit);
  }

  static const Map<int, String> shortLabelsFr = {
    DateTime.monday: 'L',
    DateTime.tuesday: 'M',
    DateTime.wednesday: 'M',
    DateTime.thursday: 'J',
    DateTime.friday: 'V',
    DateTime.saturday: 'S',
    DateTime.sunday: 'D',
  };
}

String formatMinutes(int minutes) {
  final normalized = minutes.clamp(0, 23 * 60 + 59);
  final h = (normalized ~/ 60).toString().padLeft(2, '0');
  final m = (normalized % 60).toString().padLeft(2, '0');
  return '$h:$m';
}

int? parseMinutes(String value) {
  final match = RegExp(r'^\s*(\d{1,2})\s*[:hH]\s*(\d{2})\s*$').firstMatch(value);
  if (match == null) return null;
  final h = int.parse(match.group(1)!);
  final m = int.parse(match.group(2)!);
  if (h < 0 || h > 23 || m < 0 || m > 59) return null;
  return h * 60 + m;
}

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// The next scheduled dose at or after [from], scanning up to 7 days.
({IntakeSchedule schedule, DateTime at})? nextDose(
  List<IntakeSchedule> schedules,
  DateTime from,
) {
  final start = dateOnly(from);
  for (var offset = 0; offset <= 7; offset++) {
    final day = DateTime(start.year, start.month, start.day + offset);
    final candidates = schedules
        .where((schedule) => schedule.runsOn(day))
        .map((schedule) {
          final at = DateTime(
            day.year,
            day.month,
            day.day,
            schedule.timeMinutes ~/ 60,
            schedule.timeMinutes % 60,
          );
          return (schedule: schedule, at: at);
        })
        .where((candidate) => !candidate.at.isBefore(from))
        .toList()
      ..sort((a, b) => a.at.compareTo(b.at));
    if (candidates.isNotEmpty) return candidates.first;
  }
  return null;
}

/// Default intake times for a number of doses per day (minutes since midnight).
List<int> defaultDoseTimes(int dosesPerDay) {
  return switch (dosesPerDay) {
    <= 1 => [8 * 60],
    2 => [8 * 60, 20 * 60],
    3 => [8 * 60, 13 * 60, 20 * 60],
    4 => [8 * 60, 12 * 60, 16 * 60, 20 * 60],
    5 => [7 * 60, 10 * 60, 13 * 60, 17 * 60, 21 * 60],
    _ => [6 * 60, 9 * 60, 12 * 60, 15 * 60, 18 * 60, 21 * 60],
  };
}

/// Slot that matches a time of day, used when several doses are generated.
IntakeSlot slotForMinutes(int minutes) {
  if (minutes < 11 * 60) return IntakeSlot.matin;
  if (minutes < 16 * 60) return IntakeSlot.midi;
  if (minutes >= 18 * 60) return IntakeSlot.soir;
  return IntakeSlot.autre;
}

/// Doses of one medicine for one member on one day that were not all taken.
class MissedDoseEntry {
  const MissedDoseEntry({
    required this.date,
    required this.member,
    required this.medicine,
    required this.planned,
    required this.taken,
  });

  final DateTime date;
  final FamilyMember member;
  final Medicine medicine;
  final int planned;
  final int taken;

  bool get isPartial => taken > 0 && taken < planned;
  int get missed => planned - taken;
}

/// Groups past occurrences by member and medicine and keeps the ones where
/// at least one planned dose was not recorded. Doses planned before the
/// schedule existed are ignored.
List<MissedDoseEntry> summarizeMissedDoses(
  Map<DateTime, List<DoseOccurrence>> occurrencesByDay,
) {
  final result = <MissedDoseEntry>[];
  final days = occurrencesByDay.keys.toList()..sort((a, b) => b.compareTo(a));
  for (final day in days) {
    final groups = <(int, int), List<DoseOccurrence>>{};
    for (final occurrence in occurrencesByDay[day]!) {
      if (dateOnly(occurrence.schedule.createdAt).isAfter(dateOnly(day))) {
        continue;
      }
      groups
          .putIfAbsent(
            (occurrence.member.id, occurrence.medicine.id),
            () => [],
          )
          .add(occurrence);
    }
    for (final group in groups.values) {
      final taken = group.where((item) => item.isTaken).length;
      if (taken < group.length) {
        result.add(MissedDoseEntry(
          date: dateOnly(day),
          member: group.first.member,
          medicine: group.first.medicine,
          planned: group.length,
          taken: taken,
        ));
      }
    }
  }
  return result;
}

/// A medical appointment planned for a household member.
class Appointment {
  const Appointment({
    required this.id,
    required this.memberId,
    required this.title,
    required this.location,
    required this.scheduledAt,
    required this.notes,
  });

  final int id;
  final int memberId;
  final String title;
  final String? location;
  final DateTime scheduledAt;
  final String? notes;
}
