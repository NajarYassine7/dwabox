import 'package:flutter_test/flutter_test.dart';

import 'package:dwabox/features/pharmacies/domain/guard_marks.dart';
import 'package:dwabox/features/pharmacies/domain/pharmacy_models.dart';

Pharmacy _pharmacy(String name) => Pharmacy(
      id: 1,
      name: name,
      neighborhood: 'El Jadida',
      phone: '-',
      address: 'Rue X',
      guardPeriod: '',
      updatedAt: DateTime(2026, 12, 1),
      isSample: false,
      latitude: 33.2541,
      longitude: -8.5060,
    );

void main() {
  final today = DateTime(2026, 12, 15);

  test('a mark is active on each day of its range only', () {
    final marks = updateGuardMarks(
      const [],
      _pharmacy('Pharmacie Al Amal'),
      today: today,
      from: today,
      to: DateTime(2026, 12, 16),
    );
    expect(marks.single.isActiveOn(DateTime(2026, 12, 15, 23)), isTrue);
    expect(marks.single.isActiveOn(DateTime(2026, 12, 16)), isTrue);
    expect(marks.single.isActiveOn(DateTime(2026, 12, 17)), isFalse);
  });

  test('marks survive the JSON round trip used by the sync', () {
    final marks = updateGuardMarks(
      const [],
      _pharmacy('Pharmacie Al Amal'),
      today: today,
      from: today,
    );
    final decoded = decodeGuardMarks(encodeGuardMarks(marks));
    expect(decoded.single.key, pharmacyKey(_pharmacy('Pharmacie Al Amal')));
    expect(decoded.single.city, 'El Jadida');
    expect(decodeGuardMarks('not json'), isEmpty);
  });

  test('removing a mark and pruning old ones', () {
    final pharmacy = _pharmacy('Pharmacie Al Amal');
    var marks = updateGuardMarks(
      const [],
      _pharmacy('Ancienne'),
      today: DateTime(2026, 11, 1),
      from: DateTime(2026, 11, 1),
    );
    marks = updateGuardMarks(marks, pharmacy, today: today, from: today);
    expect(marks.map((m) => m.name), ['Pharmacie Al Amal']);

    marks = updateGuardMarks(marks, pharmacy, today: today);
    expect(marks, isEmpty);
  });
}
