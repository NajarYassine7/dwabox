import 'package:drift/drift.dart';

import '../../../core/clock/clock.dart';
import '../../../core/db/app_database.dart';
import '../../../core/ids.dart';
import '../domain/inventory_models.dart';
import '../domain/inventory_repository.dart';

class DriftInventoryRepository implements InventoryRepository {
  DriftInventoryRepository(this._db, this._clock);

  final AppDatabase _db;
  final Clock _clock;

  @override
  Stream<List<Medicine>> watchMedicines() {
    final query = _db.select(_db.medicines).join([
      leftOuterJoin(
        _db.categories,
        _db.categories.id.equalsExp(_db.medicines.categoryId),
      ),
    ]);
    return query.watch().map(
          (rows) => rows
              .map((row) => _mapMedicine(
                    row.readTable(_db.medicines),
                    row.readTableOrNull(_db.categories),
                  ))
              .toList(),
        );
  }

  @override
  Stream<List<Category>> watchCategories() {
    final query = _db.select(_db.categories)
      ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]);
    return query.watch().map(
          (rows) => rows
              .map((row) => Category(
                    id: row.id,
                    name: row.name,
                    sortOrder: row.sortOrder,
                  ))
              .toList(),
        );
  }

  @override
  Future<int> addMedicine(MedicineDraft draft) {
    return _db.into(_db.medicines).insert(
          MedicinesCompanion.insert(
            name: draft.name.trim(),
            categoryId: Value(draft.categoryId),
            quantity: Value(draft.quantity.clamp(0, 9999)),
            expiryDate: Value(
              draft.expiryDate == null ? null : dateOnly(draft.expiryDate!),
            ),
            lowStockThreshold: Value(draft.lowStockThreshold.clamp(0, 9999)),
            remoteId: Value(newRemoteId()),
            photoPath: Value(draft.photoPath),
          ),
        );
  }

  @override
  Future<void> updateMedicine(int id, MedicineDraft draft) async {
    await (_db.update(_db.medicines)..where((t) => t.id.equals(id))).write(
      MedicinesCompanion(
        name: Value(draft.name.trim()),
        categoryId: Value(draft.categoryId),
        quantity: Value(draft.quantity.clamp(0, 9999)),
        expiryDate: Value(
          draft.expiryDate == null ? null : dateOnly(draft.expiryDate!),
        ),
        lowStockThreshold: Value(draft.lowStockThreshold.clamp(0, 9999)),
        updatedAt: Value(_clock.now()),
        photoPath: Value(draft.photoPath),
      ),
    );
  }

  @override
  Future<void> deleteMedicine(int id) async {
    await (_db.delete(_db.medicines)..where((t) => t.id.equals(id))).go();
  }

  @override
  Future<void> adjustQuantity(int id, int delta) {
    return _db.transaction(() async {
      final row = await (_db.select(_db.medicines)..where((t) => t.id.equals(id)))
          .getSingleOrNull();
      if (row == null) return;
      final next = (row.quantity + delta).clamp(0, 9999);
      await (_db.update(_db.medicines)..where((t) => t.id.equals(id))).write(
        MedicinesCompanion(
          quantity: Value(next),
          updatedAt: Value(_clock.now()),
        ),
      );
    });
  }

  @override
  Future<int> addCategory(String name) {
    return _db.transaction(() async {
      final trimmed = name.trim();
      final existing = await (_db.select(_db.categories)
            ..where((t) => t.name.equals(trimmed)))
          .getSingleOrNull();
      if (existing != null) return existing.id;

      final maxSort = _db.categories.id.max();
      final row = await (_db.selectOnly(_db.categories)
            ..addColumns([maxSort]))
          .getSingle();
      final nextSort = (row.read(maxSort) ?? 0) + 1;
      return _db.into(_db.categories).insert(
            CategoriesCompanion.insert(
              name: trimmed,
              sortOrder: Value(nextSort),
            ),
          );
    });
  }

  @override
  Future<void> deleteCategory(int id) async {
    await (_db.delete(_db.categories)..where((t) => t.id.equals(id))).go();
  }

  Medicine _mapMedicine(MedicineRow row, CategoryRow? category) {
    return Medicine(
      id: row.id,
      name: row.name,
      categoryId: row.categoryId,
      categoryName: category?.name,
      quantity: row.quantity,
      expiryDate: row.expiryDate,
      lowStockThreshold: row.lowStockThreshold,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      photoPath: row.photoPath,
    );
  }
}
