import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/inventory/data/drift_inventory_repository.dart';
import '../features/inventory/domain/expiry.dart';
import '../features/inventory/domain/inventory_filters.dart';
import '../features/inventory/domain/inventory_models.dart';
import '../features/inventory/domain/inventory_repository.dart';
import '../features/pharmacies/data/drift_pharmacy_repository.dart';
import '../features/pharmacies/domain/pharmacy_models.dart';
import '../features/pharmacies/domain/pharmacy_repository.dart';
import '../features/pillbox/data/drift_pillbox_repository.dart';
import '../features/pillbox/domain/pillbox_models.dart';
import '../features/pillbox/domain/pillbox_repository.dart';
import '../features/settings/data/drift_settings_repository.dart';
import '../features/settings/domain/app_settings.dart';
import '../features/settings/domain/settings_repository.dart';
import 'clock/clock.dart';
import 'db/app_database.dart';

// ---------------------------------------------------------------------------
// Core
// ---------------------------------------------------------------------------

final clockProvider = Provider<Clock>((ref) => const SystemClock());

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

/// Local calendar day. Read through this provider so tests can override it.
final todayProvider = Provider<DateTime>((ref) {
  return dateOnly(ref.watch(clockProvider).now());
});

// ---------------------------------------------------------------------------
// Repositories
// ---------------------------------------------------------------------------

final inventoryRepositoryProvider = Provider<InventoryRepository>((ref) {
  return DriftInventoryRepository(
    ref.watch(databaseProvider),
    ref.watch(clockProvider),
  );
});

final pillboxRepositoryProvider = Provider<PillboxRepository>((ref) {
  return DriftPillboxRepository(
    ref.watch(databaseProvider),
    ref.watch(clockProvider),
  );
});

final pharmacyRepositoryProvider = Provider<PharmacyRepository>((ref) {
  return DriftPharmacyRepository(
    ref.watch(databaseProvider),
    ref.watch(clockProvider),
  );
});

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  return DriftSettingsRepository(ref.watch(databaseProvider));
});

// ---------------------------------------------------------------------------
// Settings
// ---------------------------------------------------------------------------

final appSettingsProvider = StreamProvider<AppSettings>((ref) {
  return ref.watch(settingsRepositoryProvider).watch();
});

final expiryCalculatorProvider = Provider<ExpiryCalculator>((ref) {
  final settings = ref.watch(appSettingsProvider);
  final settingsValue = settings.asData?.value;
  final soonDays = settingsValue?.expirySoonDays ?? 30;
  return ExpiryCalculator(soonDays: soonDays);
});

// ---------------------------------------------------------------------------
// Inventory
// ---------------------------------------------------------------------------

final medicinesProvider = StreamProvider<List<Medicine>>((ref) {
  return ref.watch(inventoryRepositoryProvider).watchMedicines();
});

final categoriesProvider = StreamProvider<List<Category>>((ref) {
  return ref.watch(inventoryRepositoryProvider).watchCategories();
});

class InventoryFilterNotifier extends Notifier<InventoryFilter> {
  @override
  InventoryFilter build() => const InventoryFilter();

  void setQuery(String query) {
    state = state.copyWith(query: query);
  }

  void setCategory(int? categoryId) {
    state = categoryId == null
        ? state.copyWith(clearCategory: true)
        : state.copyWith(categoryId: categoryId);
  }

  void setStatus(ExpiryStatus? status) {
    state = status == null
        ? state.copyWith(clearStatus: true)
        : state.copyWith(status: status);
  }

  void clear() {
    state = const InventoryFilter();
  }
}

final inventoryFilterProvider =
    NotifierProvider<InventoryFilterNotifier, InventoryFilter>(
  InventoryFilterNotifier.new,
);

final filteredMedicinesProvider = Provider<AsyncValue<List<Medicine>>>((ref) {
  final medicines = ref.watch(medicinesProvider);
  final filter = ref.watch(inventoryFilterProvider);
  final calculator = ref.watch(expiryCalculatorProvider);
  final today = ref.watch(todayProvider);
  return medicines.whenData(
    (list) => applyInventoryFilter(
      medicines: list,
      filter: filter,
      calculator: calculator,
      today: today,
    ),
  );
});

class InventoryStats {
  const InventoryStats({
    this.valid = 0,
    this.expiringSoon = 0,
    this.expired = 0,
    this.noExpiry = 0,
    this.outOfStock = 0,
    this.lowStock = 0,
  });

  final int valid;
  final int expiringSoon;
  final int expired;
  final int noExpiry;
  final int outOfStock;
  final int lowStock;

  int get total => valid + expiringSoon + expired + noExpiry;
}

final inventoryStatsProvider = Provider<InventoryStats>((ref) {
  final medicinesAsync = ref.watch(medicinesProvider);
  final medicines = medicinesAsync.asData?.value ?? const <Medicine>[];
  final calculator = ref.watch(expiryCalculatorProvider);
  final today = ref.watch(todayProvider);
  var valid = 0;
  var expiringSoon = 0;
  var expired = 0;
  var noExpiry = 0;
  var outOfStock = 0;
  var lowStock = 0;
  for (final medicine in medicines) {
    switch (medicine.expiryStatus(calculator, today)) {
      case ExpiryStatus.valid:
        valid++;
      case ExpiryStatus.expiringSoon:
        expiringSoon++;
      case ExpiryStatus.expired:
        expired++;
      case ExpiryStatus.noExpiry:
        noExpiry++;
    }
    if (medicine.isOutOfStock) outOfStock++;
    if (medicine.isLowStock) lowStock++;
  }
  return InventoryStats(
    valid: valid,
    expiringSoon: expiringSoon,
    expired: expired,
    noExpiry: noExpiry,
    outOfStock: outOfStock,
    lowStock: lowStock,
  );
});

// ---------------------------------------------------------------------------
// Pillbox
// ---------------------------------------------------------------------------

final membersProvider = StreamProvider<List<FamilyMember>>((ref) {
  return ref.watch(pillboxRepositoryProvider).watchMembers();
});

final schedulesProvider = StreamProvider<List<IntakeSchedule>>((ref) {
  return ref.watch(pillboxRepositoryProvider).watchSchedules();
});

final todayOccurrencesProvider = StreamProvider<List<DoseOccurrence>>((ref) {
  final date = ref.watch(todayProvider);
  return ref.watch(pillboxRepositoryProvider).watchOccurrences(date);
});

final occurrencesForDayProvider =
    StreamProvider.family<List<DoseOccurrence>, DateTime>((ref, date) {
  return ref.watch(pillboxRepositoryProvider).watchOccurrences(date);
});

final recentLogsProvider = StreamProvider<List<IntakeLog>>((ref) {
  return ref.watch(pillboxRepositoryProvider).watchRecentLogs();
});

// ---------------------------------------------------------------------------
// Pharmacies
// ---------------------------------------------------------------------------

final pharmaciesProvider = StreamProvider<List<Pharmacy>>((ref) async* {
  final repository = ref.watch(pharmacyRepositoryProvider);
  await repository.ensureSeededFromAsset();
  yield* repository.watchPharmacies();
});

final pharmacyLastUpdatedProvider = FutureProvider<DateTime?>((ref) async {
  // Re-read when the imported dataset changes.
  ref.watch(pharmaciesProvider);
  return ref.watch(pharmacyRepositoryProvider).lastUpdatedAt();
});

class PharmacyFilter {
  const PharmacyFilter({this.query = '', this.neighborhood});

  final String query;
  final String? neighborhood;
}

class PharmacyFilterNotifier extends Notifier<PharmacyFilter> {
  @override
  PharmacyFilter build() => const PharmacyFilter();

  void setQuery(String query) => state = PharmacyFilter(
        query: query,
        neighborhood: state.neighborhood,
      );

  void setNeighborhood(String? neighborhood) => state = PharmacyFilter(
        query: state.query,
        neighborhood: neighborhood,
      );
}

final pharmacyFilterProvider =
    NotifierProvider<PharmacyFilterNotifier, PharmacyFilter>(
  PharmacyFilterNotifier.new,
);

final neighborhoodsProvider = Provider<List<String>>((ref) {
  final pharmaciesAsync = ref.watch(pharmaciesProvider);
  final pharmacies =
      pharmaciesAsync.asData?.value ?? const <Pharmacy>[];
  final set = <String>{};
  for (final pharmacy in pharmacies) {
    set.add(pharmacy.neighborhood);
  }
  final list = set.toList()..sort();
  return list;
});

final filteredPharmaciesProvider = Provider<AsyncValue<List<Pharmacy>>>((ref) {
  final pharmacies = ref.watch(pharmaciesProvider);
  final filter = ref.watch(pharmacyFilterProvider);
  final query = foldForSearch(filter.query.trim());
  return pharmacies.whenData((list) {
    return list.where((pharmacy) {
      if (filter.neighborhood != null &&
          pharmacy.neighborhood != filter.neighborhood) {
        return false;
      }
      if (query.isEmpty) return true;
      return foldForSearch(pharmacy.name).contains(query) ||
          foldForSearch(pharmacy.address).contains(query) ||
          foldForSearch(pharmacy.neighborhood).contains(query);
    }).toList();
  });
});
