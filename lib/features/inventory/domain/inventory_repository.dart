import 'inventory_models.dart';

abstract interface class InventoryRepository {
  Stream<List<Medicine>> watchMedicines();

  Stream<List<Category>> watchCategories();

  Future<int> addMedicine(MedicineDraft draft);

  Future<void> updateMedicine(int id, MedicineDraft draft);

  Future<void> deleteMedicine(int id);

  /// Applies [delta] to the stock, clamped to `0..9999`.
  Future<void> adjustQuantity(int id, int delta);

  Future<int> addCategory(String name);

  Future<void> deleteCategory(int id);
}
