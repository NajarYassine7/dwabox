import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dwabox/core/clock/clock.dart';
import 'package:dwabox/core/db/app_database.dart';
import 'package:dwabox/features/pharmacies/data/drift_pharmacy_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bundled OpenStreetMap pharmacies replace old EXEMPLE entries',
      () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repository = DriftPharmacyRepository(db, const SystemClock());

    // An install seeded with the old fictitious data.
    await repository.importFromJson('''
      {"pharmacies": [{"name": "EXEMPLE", "neighborhood": "Centre",
        "phone": "+212600000001", "address": "EXEMPLE", "isSample": true}]}
    ''');

    await repository.ensureSeededFromAsset();
    final all = await repository.watchPharmacies().first;

    expect(all.length, greaterThan(1000));
    expect(all.where((p) => p.isSample), isEmpty);
    expect(all.where((p) => p.hasPosition).length, all.length);
    expect(all.map((p) => p.neighborhood).toSet(), contains('El Jadida'));
  });

  test('user imports are kept when no sample is left', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repository = DriftPharmacyRepository(db, const SystemClock());
    await repository.importFromJson('''
      [{"name": "Pharmacie Test", "neighborhood": "Casablanca",
        "phone": "0522000000", "address": "1 rue Test", "lat": 33.5, "lon": -7.6}]
    ''');

    await repository.ensureSeededFromAsset();
    final all = await repository.watchPharmacies().first;
    expect(all.single.name, 'Pharmacie Test');
    expect(all.single.latitude, 33.5);
  });
}
