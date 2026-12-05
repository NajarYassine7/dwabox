import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/services.dart';

import '../../../core/clock/clock.dart';
import '../../../core/db/app_database.dart';
import '../domain/pharmacy_models.dart';
import '../domain/pharmacy_repository.dart';

class DriftPharmacyRepository implements PharmacyRepository {
  DriftPharmacyRepository(this._db, this._clock);

  static const assetPath = 'assets/data/pharmacies_garde.json';

  final AppDatabase _db;
  final Clock _clock;

  @override
  Stream<List<Pharmacy>> watchPharmacies() {
    final query = _db.select(_db.pharmacies)
      ..orderBy([(t) => OrderingTerm.asc(t.name)]);
    return query.watch().map(
          (rows) => rows
              .map((row) => Pharmacy(
                    id: row.id,
                    name: row.name,
                    neighborhood: row.neighborhood,
                    phone: row.phone,
                    address: row.address,
                    guardPeriod: row.guardPeriod,
                    updatedAt: row.updatedAt,
                    isSample: row.isSample,
                  ))
              .toList(),
        );
  }

  @override
  Future<void> ensureSeededFromAsset() async {
    final count = _db.pharmacies.id.count();
    final row = await (_db.selectOnly(_db.pharmacies)..addColumns([count]))
        .getSingle();
    if ((row.read(count) ?? 0) > 0) return;
    final text = await rootBundle.loadString(assetPath);
    await importFromJson(text);
  }

  @override
  Future<int> importFromJson(String jsonText, {bool replaceExisting = true}) async {
    final drafts = _parse(jsonText);
    final now = _clock.now();
    await _db.transaction(() async {
      if (replaceExisting) {
        await _db.delete(_db.pharmacies).go();
      }
      await _db.batch((batch) {
        for (final draft in drafts) {
          batch.insert(
            _db.pharmacies,
            PharmaciesCompanion.insert(
              name: draft.name,
              neighborhood: draft.neighborhood,
              phone: draft.phone,
              address: draft.address,
              guardPeriod: Value(draft.guardPeriod),
              isSample: Value(draft.isSample),
              updatedAt: Value(now),
            ),
          );
        }
      });
    });
    return drafts.length;
  }

  @override
  Future<String> exportJson() async {
    final rows = await _db.select(_db.pharmacies).get();
    final payload = <String, Object?>{
      'version': 1,
      'generatedAt': _clock.now().toUtc().toIso8601String(),
      'notice':
          'Données exportées par DwaBox. Les entrées « EXEMPLE » ne sont pas réelles.',
      'pharmacies': rows
          .map(
            (row) => <String, Object?>{
              'name': row.name,
              'neighborhood': row.neighborhood,
              'phone': row.phone,
              'address': row.address,
              'guardPeriod': row.guardPeriod,
              'isSample': row.isSample,
            },
          )
          .toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  @override
  Future<DateTime?> lastUpdatedAt() async {
    final maxUpdated = _db.pharmacies.updatedAt.max();
    final row = await (_db.selectOnly(_db.pharmacies)..addColumns([maxUpdated]))
        .getSingle();
    return row.read(maxUpdated);
  }

  List<PharmacyDraft> _parse(String jsonText) {
    Object? decoded;
    try {
      decoded = jsonDecode(jsonText);
    } on FormatException catch (error) {
      throw PharmacyImportException('JSON invalide: ${error.message}');
    }

    final rawList = switch (decoded) {
      List<Object?> list => list,
      Map<String, Object?> map => map['pharmacies'],
      _ => null,
    };
    if (rawList is! List) {
      throw const PharmacyImportException(
        'Format attendu: une liste ou un objet avec une clé "pharmacies".',
      );
    }

    final drafts = <PharmacyDraft>[];
    for (var i = 0; i < rawList.length; i++) {
      final item = rawList[i];
      if (item is! Map) {
        throw PharmacyImportException('Entrée ${i + 1}: objet attendu.');
      }
      String required(String key) {
        final value = item[key];
        if (value is! String || value.trim().isEmpty) {
          throw PharmacyImportException(
            'Entrée ${i + 1}: champ "$key" manquant ou vide.',
          );
        }
        return value.trim();
      }

      drafts.add(
        PharmacyDraft(
          name: required('name'),
          neighborhood: required('neighborhood'),
          phone: required('phone'),
          address: required('address'),
          guardPeriod: (item['guardPeriod'] as String?)?.trim() ?? '',
          isSample: item['isSample'] == true,
        ),
      );
    }
    if (drafts.isEmpty) {
      throw const PharmacyImportException('Aucune pharmacie dans le fichier.');
    }
    return drafts;
  }
}
