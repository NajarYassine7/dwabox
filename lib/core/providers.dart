import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/data/firebase_auth_repository.dart';
import '../features/auth/domain/auth_models.dart';
import '../features/auth/domain/auth_repository.dart';
import '../features/inventory/data/drift_inventory_repository.dart';
import '../features/inventory/domain/expiry.dart';
import '../features/inventory/domain/inventory_filters.dart';
import '../features/inventory/domain/inventory_models.dart';
import '../features/inventory/domain/inventory_repository.dart';
import '../features/pharmacies/data/drift_pharmacy_repository.dart';
import '../features/pharmacies/domain/guard_marks.dart';
import '../features/pharmacies/domain/pharmacy_models.dart';
import '../features/pharmacies/domain/pharmacy_repository.dart';
import '../features/pillbox/data/drift_pillbox_repository.dart';
import '../features/pillbox/domain/pillbox_models.dart';
import '../features/pillbox/domain/pillbox_repository.dart';
import '../features/settings/data/drift_settings_repository.dart';
import '../features/settings/domain/app_settings.dart';
import '../features/settings/domain/settings_repository.dart';
import '../features/sync/data/cloud_sync_service.dart';
import '../features/sync/data/synced_repositories.dart';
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
/// Current calendar day. Recomputed just after midnight so the pillbox
/// checks start fresh every day even if the app stays open.
final todayProvider = Provider<DateTime>((ref) {
  final now = ref.watch(clockProvider).now();
  final today = dateOnly(now);
  final tomorrow = DateTime(today.year, today.month, today.day + 1);
  final timer = Timer(
    tomorrow.difference(now) + const Duration(seconds: 1),
    ref.invalidateSelf,
  );
  ref.onDispose(timer.cancel);
  return today;
});

// ---------------------------------------------------------------------------
// Firebase bootstrap
// ---------------------------------------------------------------------------

/// Whether a Firebase app was initialised. Unsupported desktop targets and the
/// test environment simply keep the application fully offline.
class FirebaseBootstrap {
  const FirebaseBootstrap({required this.available});

  final bool available;
}

final firebaseBootstrapProvider = Provider<FirebaseBootstrap>((ref) {
  return FirebaseBootstrap(available: Firebase.apps.isNotEmpty);
});

// ---------------------------------------------------------------------------
// Authentication, household and roles
// ---------------------------------------------------------------------------

final authRepositoryProvider = Provider<AuthRepository?>((ref) {
  if (!ref.watch(firebaseBootstrapProvider).available) return null;
  return FirebaseAuthRepository(
    FirebaseAuth.instance,
    FirebaseFirestore.instance,
    ref.watch(databaseProvider),
  );
});

final authStateProvider = StreamProvider<UserProfile?>((ref) {
  final repository = ref.watch(authRepositoryProvider);
  if (repository == null) return Stream<UserProfile?>.value(null);
  return repository.authStateChanges();
});

/// Offline-only profile used on desktop targets without a FlutterFire
/// configuration. It keeps every local feature available, with administrator
/// rights on the single-device data set.
const localModeProfile = UserProfile(
  uid: 'local',
  email: '',
  displayName: 'Utilisateur local',
  householdId: 'local',
  householdName: 'Mode local',
  joinCode: '',
  role: UserRole.admin,
);

final currentProfileProvider = Provider<UserProfile?>((ref) {
  if (!ref.watch(firebaseBootstrapProvider).available) {
    return localModeProfile;
  }
  return ref.watch(authStateProvider).asData?.value;
});

final isAdminProvider = Provider<bool>((ref) {
  return ref.watch(currentProfileProvider)?.role.isAdmin ?? false;
});

final canLogDosesProvider = Provider<bool>((ref) {
  return ref.watch(currentProfileProvider)?.canLogDoses ?? false;
});

final householdMembersProvider = StreamProvider<List<HouseholdMember>>((ref) {
  final profile = ref.watch(currentProfileProvider);
  final repository = ref.watch(authRepositoryProvider);
  if (profile == null || repository == null) {
    return Stream<List<HouseholdMember>>.value(const []);
  }
  return repository.watchMembers(profile.householdId);
});

// ---------------------------------------------------------------------------
// Cloud synchronisation
// ---------------------------------------------------------------------------

final cloudSyncProvider = Provider<CloudSyncService?>((ref) {
  final profile = ref.watch(currentProfileProvider);
  if (profile == null || !ref.watch(firebaseBootstrapProvider).available) {
    return null;
  }
  return CloudSyncService(
    FirebaseFirestore.instance,
    ref.watch(databaseProvider),
    profile,
  );
});

/// Pulls the household documents on sign-in, then uploads local data when the
/// signed-in role allows it.
final initialSyncProvider = FutureProvider<void>((ref) async {
  final cloud = ref.watch(cloudSyncProvider);
  if (cloud == null) return;
  await cloud.pullAll();
  if (cloud.canManage) {
    await cloud.pushAll();
  }
});

// ---------------------------------------------------------------------------
// Repositories
// ---------------------------------------------------------------------------

final inventoryRepositoryProvider = Provider<InventoryRepository>((ref) {
  final local = DriftInventoryRepository(
    ref.watch(databaseProvider),
    ref.watch(clockProvider),
  );
  return SyncedInventoryRepository(local, ref.watch(cloudSyncProvider));
});

final pillboxRepositoryProvider = Provider<PillboxRepository>((ref) {
  final local = DriftPillboxRepository(
    ref.watch(databaseProvider),
    ref.watch(clockProvider),
  );
  return SyncedPillboxRepository(local, ref.watch(cloudSyncProvider));
});

final pharmacyRepositoryProvider = Provider<PharmacyRepository>((ref) {
  return DriftPharmacyRepository(
    ref.watch(databaseProvider),
    ref.watch(clockProvider),
  );
});

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  final local = DriftSettingsRepository(ref.watch(databaseProvider));
  return SyncedSettingsRepository(local, ref.watch(cloudSyncProvider));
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

final appointmentsProvider = StreamProvider<List<Appointment>>((ref) {
  return ref.watch(pillboxRepositoryProvider).watchAppointments();
});

/// Doses that were not (or only partly) recorded during the last 14 days.
final missedDosesProvider = FutureProvider<List<MissedDoseEntry>>((ref) async {
  final repository = ref.watch(pillboxRepositoryProvider);
  final today = ref.watch(todayProvider);
  // Recompute when a dose is logged or a schedule changes.
  ref.watch(recentLogsProvider);
  ref.watch(schedulesProvider);
  final byDay = <DateTime, List<DoseOccurrence>>{};
  for (var offset = 1; offset <= 14; offset++) {
    final day = DateTime(today.year, today.month, today.day - offset);
    byDay[day] = await repository.watchOccurrences(day).first;
  }
  return summarizeMissedDoses(byDay);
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

final guardMarksProvider = StreamProvider<List<GuardMark>>((ref) {
  return ref
      .watch(databaseProvider)
      .watchLocalValue(CloudSyncService.guardMarksKey)
      .map(decodeGuardMarks);
});

/// Saves the on-call list locally, then shares it with the household.
Future<void> saveGuardMarks(WidgetRef ref, List<GuardMark> marks) async {
  final cloud = ref.read(cloudSyncProvider);
  cloud?.requireManage();
  final json = encodeGuardMarks(marks);
  await ref
      .read(databaseProvider)
      .writeLocalValue(CloudSyncService.guardMarksKey, json);
  await cloud?.pushGuardMarks(json);
}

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
