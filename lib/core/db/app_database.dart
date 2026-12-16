import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

@DataClassName('FamilyMemberRow')
class FamilyMembers extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 80)();
  IntColumn get colorValue => integer().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  /// Cloud Firestore document id. Null until the row is pushed.
  TextColumn get remoteId => text().nullable()();

  /// Firebase uid when this pillbox profile represents a household account.
  TextColumn get accountUid => text().nullable()();
}

@DataClassName('CategoryRow')
class Categories extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 60).unique()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

@DataClassName('MedicineRow')
class Medicines extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 120)();
  IntColumn get categoryId =>
      integer().nullable().references(Categories, #id, onDelete: KeyAction.setNull)();
  IntColumn get quantity => integer().withDefault(const Constant(0))();
  DateTimeColumn get expiryDate => dateTime().nullable()();
  IntColumn get lowStockThreshold => integer().withDefault(const Constant(3))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  /// Cloud Firestore document id. Null until the row is pushed.
  TextColumn get remoteId => text().nullable()();

  /// Local file path of a photo of the box (device only, not synced).
  TextColumn get photoPath => text().nullable()();
}

@DataClassName('IntakeScheduleRow')
class IntakeSchedules extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get memberId => integer().references(
        FamilyMembers,
        #id,
        onDelete: KeyAction.cascade,
      )();
  IntColumn get medicineId => integer().references(
        Medicines,
        #id,
        onDelete: KeyAction.cascade,
      )();
  /// Storage value of `IntakeSlot.name` (`matin`, `midi`, `soir`, `autre`).
  TextColumn get slot => text().withLength(min: 1, max: 20)();
  /// Minutes since midnight, local time.
  IntColumn get timeMinutes => integer()();
  /// Bitmask: Monday = 1, Tuesday = 2, ... Sunday = 64. 127 = every day.
  IntColumn get daysOfWeek => integer().withDefault(const Constant(127))();
  TextColumn get doseLabel => text().nullable()();
  BoolColumn get active => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  /// Cloud Firestore document id. Null until the row is pushed.
  TextColumn get remoteId => text().nullable()();

  /// Last day of the treatment (inclusive). Null means no end date.
  DateTimeColumn get endDate => dateTime().nullable()();
}

@DataClassName('IntakeLogRow')
class IntakeLogs extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get scheduleId => integer().references(
        IntakeSchedules,
        #id,
        onDelete: KeyAction.cascade,
      )();
  IntColumn get medicineId => integer().references(
        Medicines,
        #id,
        onDelete: KeyAction.cascade,
      )();
  /// `yyyy-MM-dd` in local time.
  TextColumn get date => text().withLength(min: 10, max: 10)();
  DateTimeColumn get takenAt => dateTime()();
  IntColumn get quantityDelta => integer().withDefault(const Constant(1))();

  /// Cloud Firestore document id. Null until the row is pushed.
  TextColumn get remoteId => text().nullable()();

  @override
  List<Set<Column>> get uniqueKeys => [
        {scheduleId, date},
      ];
}

@DataClassName('AppointmentRow')
class Appointments extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get memberId => integer().references(
        FamilyMembers,
        #id,
        onDelete: KeyAction.cascade,
      )();
  TextColumn get title => text().withLength(min: 1, max: 120)();
  TextColumn get location => text().nullable()();
  DateTimeColumn get scheduledAt => dateTime()();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  /// Cloud Firestore document id. Null until the row is pushed.
  TextColumn get remoteId => text().nullable()();
}

@DataClassName('PharmacyRow')
class Pharmacies extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 120)();
  TextColumn get neighborhood => text().withLength(min: 1, max: 80)();
  TextColumn get phone => text().withLength(min: 1, max: 40)();
  TextColumn get address => text().withLength(min: 1, max: 200)();
  TextColumn get guardPeriod => text().withDefault(const Constant(''))();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  BoolColumn get isSample => boolean().withDefault(const Constant(false))();

  /// Position from OpenStreetMap, used for the map link.
  RealColumn get latitude => real().nullable()();
  RealColumn get longitude => real().nullable()();
}

@DataClassName('SettingRow')
class AppSettingsTable extends Table {
  @override
  String get tableName => 'app_settings';

  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

@DriftDatabase(
  tables: [
    FamilyMembers,
    Categories,
    Medicines,
    IntakeSchedules,
    IntakeLogs,
    Appointments,
    Pharmacies,
    AppSettingsTable,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase()
      : super(
          driftDatabase(
            name: 'dwabox',
            web: DriftWebOptions(
              sqlite3Wasm: Uri.parse('sqlite3.wasm'),
              driftWorker: Uri.parse('drift_worker.js'),
            ),
          ),
        );

  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _seedCategories();
        },
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.addColumn(familyMembers, familyMembers.remoteId);
            await m.addColumn(medicines, medicines.remoteId);
            await m.addColumn(intakeSchedules, intakeSchedules.remoteId);
            await m.addColumn(intakeLogs, intakeLogs.remoteId);
          }
          if (from < 3) {
            await m.addColumn(familyMembers, familyMembers.accountUid);
            await m.addColumn(medicines, medicines.photoPath);
            await m.addColumn(intakeSchedules, intakeSchedules.endDate);
            await m.createTable(appointments);
            await m.addColumn(pharmacies, pharmacies.latitude);
            await m.addColumn(pharmacies, pharmacies.longitude);
          }
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );

  /// Device-local key/value helpers (not synchronised).
  Future<String?> readLocalValue(String key) async {
    final row = await (select(appSettingsTable)
          ..where((t) => t.key.equals(key)))
        .getSingleOrNull();
    return row?.value;
  }

  Stream<String?> watchLocalValue(String key) {
    return (select(appSettingsTable)..where((t) => t.key.equals(key)))
        .watchSingleOrNull()
        .map((row) => row?.value);
  }

  Future<void> writeLocalValue(String key, String value) {
    return into(appSettingsTable).insertOnConflictUpdate(
      AppSettingsTableCompanion.insert(key: key, value: value),
    );
  }

  Future<void> _seedCategories() async {
    const names = <String>[
      'Antalgique',
      'Antibiotique',
      'ORL',
      'Vitamines',
      'Digestif',
      'Général',
    ];
    for (var i = 0; i < names.length; i++) {
      await into(categories).insert(
        CategoriesCompanion.insert(name: names[i], sortOrder: Value(i)),
      );
    }
  }
}
