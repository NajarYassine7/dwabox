import 'dart:convert';

import '../../../core/clock/clock.dart';
import 'pharmacy_models.dart';

/// A pharmacy marked "de garde" by the household administrator for a range
/// of days (inclusive). Morocco publishes no open on-call feed, so the
/// household keeps its own list and shares it through the sync.
class GuardMark {
  const GuardMark({
    required this.key,
    required this.name,
    required this.city,
    required this.from,
    required this.to,
  });

  final String key;
  final String name;
  final String city;
  final DateTime from;
  final DateTime to;

  bool isActiveOn(DateTime day) {
    final d = dateOnly(day);
    return !d.isBefore(dateOnly(from)) && !d.isAfter(dateOnly(to));
  }

  Map<String, Object?> toJson() => {
        'key': key,
        'name': name,
        'city': city,
        'from': isoDate(from),
        'to': isoDate(to),
      };

  static GuardMark? fromJson(Object? value) {
    if (value is! Map) return null;
    final key = value['key'];
    final from = value['from'];
    final to = value['to'];
    if (key is! String || from is! String || to is! String) return null;
    try {
      return GuardMark(
        key: key,
        name: (value['name'] as String?) ?? '',
        city: (value['city'] as String?) ?? '',
        from: parseIsoDate(from),
        to: parseIsoDate(to),
      );
    } on FormatException {
      return null;
    }
  }
}

/// Stable identity of a pharmacy across devices (rows ids are local).
String pharmacyKey(Pharmacy pharmacy) {
  final where = pharmacy.hasPosition
      ? '${pharmacy.latitude!.toStringAsFixed(5)},'
          '${pharmacy.longitude!.toStringAsFixed(5)}'
      : pharmacy.address;
  return '${pharmacy.name}|$where';
}

List<GuardMark> decodeGuardMarks(String? text) {
  if (text == null || text.isEmpty) return const [];
  try {
    final decoded = jsonDecode(text);
    if (decoded is! List) return const [];
    return decoded.map(GuardMark.fromJson).whereType<GuardMark>().toList();
  } on FormatException {
    return const [];
  }
}

String encodeGuardMarks(List<GuardMark> marks) =>
    jsonEncode(marks.map((mark) => mark.toJson()).toList());

/// Replaces the mark of [pharmacy] (or removes it when [from] is null) and
/// drops marks that ended more than a week ago.
List<GuardMark> updateGuardMarks(
  List<GuardMark> marks,
  Pharmacy pharmacy, {
  required DateTime today,
  DateTime? from,
  DateTime? to,
}) {
  final key = pharmacyKey(pharmacy);
  final limit = DateTime(today.year, today.month, today.day - 7);
  final next = marks
      .where((mark) => mark.key != key && !mark.to.isBefore(limit))
      .toList();
  if (from != null) {
    next.add(GuardMark(
      key: key,
      name: pharmacy.name,
      city: pharmacy.neighborhood,
      from: dateOnly(from),
      to: dateOnly(to ?? from),
    ));
  }
  return next;
}
