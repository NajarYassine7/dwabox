import 'pharmacy_models.dart';

abstract interface class PharmacyRepository {
  Stream<List<Pharmacy>> watchPharmacies();

  /// Loads the bundled EXEMPLE dataset when the table is empty.
  Future<void> ensureSeededFromAsset();

  /// Imports the documented JSON format. When [replaceExisting] is true the
  /// current rows are replaced in a single transaction.
  Future<int> importFromJson(String jsonText, {bool replaceExisting = true});

  Future<String> exportJson();

  Future<DateTime?> lastUpdatedAt();
}
