import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dwabox/core/clock/clock.dart';
import 'package:dwabox/core/db/app_database.dart';
import 'package:dwabox/core/providers.dart';
import 'package:dwabox/features/auth/domain/auth_models.dart';
import 'package:dwabox/features/auth/domain/auth_repository.dart';
import 'package:dwabox/features/inventory/data/drift_inventory_repository.dart';
import 'package:dwabox/features/inventory/domain/inventory_models.dart';
import 'package:dwabox/features/pillbox/data/drift_pillbox_repository.dart';
import 'package:dwabox/features/pillbox/domain/pillbox_models.dart';
import 'package:dwabox/features/pharmacies/domain/pharmacy_models.dart';
import 'package:dwabox/features/pharmacies/domain/pharmacy_repository.dart';
import 'package:dwabox/features/settings/domain/app_settings.dart';
import 'package:dwabox/main.dart';

const _adminProfile = UserProfile(
  uid: 'test-admin',
  email: 'admin@dwabox.test',
  displayName: 'Yassine',
  householdId: 'household-test',
  householdName: 'Foyer de test',
  joinCode: 'ABC123',
  role: UserRole.admin,
);

class _FixedClock implements Clock {
  const _FixedClock(this.value);

  final DateTime value;

  @override
  DateTime now() => value;
}

class _FakePharmacy implements PharmacyRepository {
  _FakePharmacy({this.exportError, this.importError});

  final Object? exportError;
  final Object? importError;

  @override
  Stream<List<Pharmacy>> watchPharmacies() => Stream.value(const []);

  @override
  Future<void> ensureSeededFromAsset() async {}

  @override
  Future<int> importFromJson(
    String jsonText, {
    bool replaceExisting = true,
  }) async {
    if (importError != null) throw importError!;
    return 1;
  }

  @override
  Future<String> exportJson() async {
    if (exportError != null) throw exportError!;
    return '{"pharmacies": []}';
  }

  @override
  Future<DateTime?> lastUpdatedAt() async => null;
}

class _FakeAuth implements AuthRepository {
  _FakeAuth({this.resetError});

  final Object? resetError;
  final List<String> resetEmails = [];

  @override
  Stream<UserProfile?> authStateChanges() => Stream.value(_adminProfile);

  @override
  Future<UserProfile> signIn({
    required String email,
    required String password,
  }) async =>
      _adminProfile;

  @override
  Future<UserProfile> register({
    required String email,
    required String password,
    required String displayName,
    String? joinCode,
  }) async =>
      _adminProfile;

  @override
  Future<void> signOut() async {}

  @override
  Future<void> sendPasswordReset(String email) async {
    resetEmails.add(email);
    if (resetError != null) throw resetError!;
  }

  @override
  Future<UserProfile?> refreshProfile() async => _adminProfile;

  @override
  Future<void> joinHousehold(String joinCode) async {}

  @override
  Stream<List<HouseholdMember>> watchMembers(String householdId) =>
      Stream.value(const []);

  @override
  Future<void> updateMemberRole({
    required String householdId,
    required String memberUid,
    required UserRole role,
  }) async {}

  @override
  Future<void> leaveHousehold() async {}
}

Widget _app(
  AppDatabase db,
  Clock clock, {
  UserProfile? profile = _adminProfile,
  _FakeAuth? auth,
  PharmacyRepository? pharmacy,
}) {
  return ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(db),
      clockProvider.overrideWithValue(clock),
      cloudSyncProvider.overrideWithValue(null),
      firebaseBootstrapProvider.overrideWithValue(
        const FirebaseBootstrap(available: true),
      ),
      authRepositoryProvider.overrideWithValue(auth),
      if (pharmacy != null)
        pharmacyRepositoryProvider.overrideWithValue(pharmacy),
      appSettingsProvider.overrideWith(
        (ref) => Stream.value(const AppSettings(onboarded: true)),
      ),
      authStateProvider.overrideWith((ref) => Stream.value(profile)),
    ],
    child: const DwaBoxApp(),
  );
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 120));
  await tester.pump(const Duration(milliseconds: 120));
}

Future<void> _settleRoute(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 600));
}

Future<void> _waitFor(
  WidgetTester tester,
  Finder finder, {
  int tries = 40,
}) async {
  for (var i = 0; i < tries && finder.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.pump(const Duration(milliseconds: 120));
}

Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  for (var i = 0; i < 30 && target.evaluate().isEmpty; i++) {
    final lists = find.byType(ListView);
    if (lists.evaluate().isEmpty) break;
    await tester.drag(lists.last, const Offset(0, -250));
    await tester.pump(const Duration(milliseconds: 60));
  }
  await tester.pump(const Duration(milliseconds: 120));
}

Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 20));
}

void _testWidgets(String description, Future<void> Function(WidgetTester) body) {
  testWidgets(description, (tester) async {
    try {
      await body(tester);
    } finally {
      await _unmount(tester);
    }
  });
}

void main() {
  _testWidgets(
    'password reset dialog fits landscape large text and reports unexpected errors',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(640, 360));
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(() => tester.binding.setSurfaceSize(null));
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final auth = _FakeAuth(resetError: StateError('service unavailable'));

      await tester.pumpWidget(
        _app(
          db,
          _FixedClock(DateTime(2026, 12, 16, 9)),
          profile: null,
          auth: auth,
        ),
      );
      await _settle(tester);
      expect(find.text('Mot de passe oublié ?'), findsOneWidget);

      final trigger = find.text('Mot de passe oublié ?');
      await tester.ensureVisible(trigger);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(trigger);
      await _settleRoute(tester);
      expect(find.text('Mot de passe oublié'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.enterText(
        find.byType(TextFormField).last,
        'recours@dwabox.test',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Envoyer'));
      await _settleRoute(tester);

      expect(auth.resetEmails, ['recours@dwabox.test']);
      expect(
        find.text(
          'Une erreur inattendue est survenue. Réessayez dans un instant.',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  _testWidgets(
    'add-member dialog validates empty names and fits landscape large text',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(640, 360));
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(() => tester.binding.setSurfaceSize(null));
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final auth = _FakeAuth();

      await tester.pumpWidget(
        _app(
          db,
          _FixedClock(DateTime(2026, 12, 16, 9)),
          auth: auth,
        ),
      );
      await _settle(tester);

      await _scrollTo(tester, find.text('Rappel'));
      await tester.ensureVisible(find.text('Rappel'));
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(find.text('Rappel'));
      await _settleRoute(tester);

      expect(find.text('Ajouter un membre'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.widgetWithText(FilledButton, 'Ajouter'));
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.text('Indiquez le nom du membre.'), findsOneWidget);
      expect(find.text('Ajouter un membre'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).last, 'Nadia');
      await tester.tap(find.widgetWithText(FilledButton, 'Ajouter'));
      await _settleRoute(tester);
      expect(find.text('Ajouter un membre'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  _testWidgets(
    'new-category dialog validates the name before adding it',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(() => tester.binding.setSurfaceSize(null));
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);

      await tester.pumpWidget(
        _app(db, _FixedClock(DateTime(2026, 12, 16, 9))),
      );
      await _settle(tester);
      await tester.tap(find.text('Inventaire').last);
      await _settle(tester);
      await tester.tap(find.widgetWithText(FloatingActionButton, 'Médicament'));
      await _settleRoute(tester);
      expect(find.text('Ajouter un médicament'), findsOneWidget);

      await tester.tap(find.text('Sans catégorie'));
      await _settleRoute(tester);
      await tester.tap(find.text('Autre (nouvelle catégorie)...').last);
      await _settleRoute(tester);
      expect(find.text('Nouvelle catégorie'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Ajouter'));
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.text('Indiquez le nom de la catégorie.'), findsOneWidget);
      expect(find.text('Nouvelle catégorie'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).last, 'Vitamines');
      await tester.tap(find.widgetWithText(FilledButton, 'Ajouter'));
      await _settleRoute(tester);
      expect(find.text('Nouvelle catégorie'), findsNothing);
      expect(find.text('Vitamines'), findsOneWidget);
    },
  );

  _testWidgets(
    'finished-treatment row stays usable at 320px and 2x text',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(() => tester.binding.setSurfaceSize(null));
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final clock = _FixedClock(DateTime(2026, 12, 16, 9));
      final pillbox = DriftPillboxRepository(db, clock);
      final inventory = DriftInventoryRepository(db, clock);
      final memberId = await pillbox.addMember('Mohammed Abdelkader');
      final medicineId = await inventory.addMedicine(
        MedicineDraft(
          name: 'Doliprane 1000 mg comprimés boîte de 8',
          categoryId: null,
          quantity: 20,
          expiryDate: DateTime(2027, 6, 1),
        ),
      );
      final scheduleId = await pillbox.addSchedule(
        memberId: memberId,
        medicineId: medicineId,
        slot: IntakeSlot.matin,
        timeMinutes: 8 * 60,
        daysOfWeek: Weekdays.everyDay,
        endDate: DateTime(2026, 12, 15),
      );
      await (db.update(db.intakeSchedules)
            ..where((row) => row.id.equals(scheduleId)))
          .write(
        IntakeSchedulesCompanion(
          createdAt: Value(DateTime(2026, 12, 5)),
        ),
      );

      await tester.pumpWidget(_app(db, clock));
      await _settle(tester);
      await tester.tap(find.text('Pilulier').last);
      await _waitFor(tester, find.byKey(const Key('pillbox-progress')));
      await _settle(tester);

      await _scrollTo(tester, find.text('Traitements terminés'));
      expect(find.text('Traitements terminés'), findsOneWidget);
      expect(find.text('Supprimer'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  _testWidgets(
    'agenda day chips meet the 48px target with a single readable label',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final handle = tester.ensureSemantics();
      try {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final clock = _FixedClock(DateTime(2026, 12, 16, 9));
        final pillbox = DriftPillboxRepository(db, clock);
        final memberId = await pillbox.addMember('Yassine');
        await pillbox.addAppointment(
          memberId: memberId,
          title: 'Cardiologue',
          scheduledAt: DateTime(2026, 12, 16, 14),
        );

        await tester.pumpWidget(_app(db, clock));
        await _settle(tester);
        await tester.tap(find.text('Agenda').last);
        await _waitFor(tester, find.byKey(const Key('agenda-list')));
        await _settle(tester);

        final chip = find.byKey(const Key('agenda-day-2026-12-16'));
        expect(chip, findsOneWidget);
        final size = tester.getSize(chip);
        expect(size.width, greaterThanOrEqualTo(48));
        expect(size.height, greaterThanOrEqualTo(48));
        final semantics = tester.getSemantics(chip);
        expect(semantics.label, 'mercredi 16 décembre, 1 rendez-vous');
        expect(tester.takeException(), isNull);
      } finally {
        handle.dispose();
      }
    },
  );

  _testWidgets(
    'daily alerts dialog fits landscape large text and can be dismissed',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(640, 360));
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(() => tester.binding.setSurfaceSize(null));
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final clock = _FixedClock(DateTime(2026, 12, 16, 9));
      final inventory = DriftInventoryRepository(db, clock);
      await inventory.addMedicine(
        const MedicineDraft(
          name: 'Doliprane 1000 mg comprimés boîte de 8',
          categoryId: null,
          quantity: 0,
          expiryDate: null,
          lowStockThreshold: 3,
        ),
      );
      await inventory.addMedicine(
        MedicineDraft(
          name: 'Amoxicilline 500 mg gélules',
          categoryId: null,
          quantity: 12,
          expiryDate: DateTime(2026, 12, 20),
        ),
      );

      await tester.pumpWidget(_app(db, clock));
      await _waitFor(tester, find.text('Alertes du jour'));
      expect(find.text('Alertes du jour'), findsOneWidget);
      expect(tester.takeException(), isNull);

      final ok = find.widgetWithText(FilledButton, 'OK');
      await tester.ensureVisible(ok);
      await tester.tap(ok);
      await _settleRoute(tester);
      expect(find.text('Alertes du jour'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  _testWidgets(
    'pharmacy export failure is reported instead of escaping asynchronously',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final clock = _FixedClock(DateTime(2026, 12, 16, 9));

      await tester.pumpWidget(
        _app(
          db,
          clock,
          pharmacy: _FakePharmacy(exportError: StateError('base illisible')),
        ),
      );
      await _settle(tester);
      await tester.tap(find.text('Pharmacies').last);
      await _settle(tester);

      final export = find.byKey(const Key('pharmacy-export'));
      await tester.ensureVisible(export);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(export);
      await _settle(tester);

      expect(find.textContaining('Une erreur est survenue'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  _testWidgets(
    'pharmacy import reports invalid JSON and closes without controller errors',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final clock = _FixedClock(DateTime(2026, 12, 16, 9));

      await tester.pumpWidget(
        _app(
          db,
          clock,
          pharmacy: _FakePharmacy(
            importError: const PharmacyImportException('JSON invalide'),
          ),
        ),
      );
      await _settle(tester);
      await tester.tap(find.text('Pharmacies').last);
      await _settle(tester);

      await tester.tap(find.byKey(const Key('pharmacy-import')));
      await _settleRoute(tester);
      expect(find.text('Importer des pharmacies'), findsOneWidget);

      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        '{"pharmacies": [',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Importer'));
      await _settleRoute(tester);

      expect(find.textContaining('Import impossible'), findsOneWidget);
      expect(find.text('Importer des pharmacies'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  _testWidgets(
    'dashboard inventory metric exposes one clean semantic label',
    (tester) async {
      final handle = tester.ensureSemantics();
      try {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final clock = _FixedClock(DateTime(2026, 12, 16, 9));
        final inventory = DriftInventoryRepository(db, clock);
        await inventory.addMedicine(
          const MedicineDraft(
            name: 'Doliprane',
            categoryId: null,
            quantity: 2,
            expiryDate: null,
            lowStockThreshold: 3,
          ),
        );

        await tester.pumpWidget(_app(db, clock));
        await _waitFor(tester, find.widgetWithText(FilledButton, 'OK'));
        await tester.tap(find.widgetWithText(FilledButton, 'OK'));
        await _settleRoute(tester);
        await _waitFor(tester, find.bySemanticsLabel('Stock faible : 1'));

        expect(find.bySemanticsLabel('Stock faible : 1'), findsOneWidget);
        expect(tester.takeException(), isNull);
      } finally {
        handle.dispose();
      }
    },
  );

  _testWidgets(
    'pharmacy export dialog fits landscape large text',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(640, 360));
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(() => tester.binding.setSurfaceSize(null));
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final clock = _FixedClock(DateTime(2026, 12, 16, 9));

      await tester.pumpWidget(_app(db, clock, pharmacy: _FakePharmacy()));
      await _settle(tester);
      await tester.tap(find.text('Pharmacies').last);
      await _settle(tester);

      final export = find.byKey(const Key('pharmacy-export'));
      await tester.ensureVisible(export);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(export);
      await _settleRoute(tester);

      expect(find.text('Export JSON'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Fermer'));
      await _settleRoute(tester);
      expect(find.text('Export JSON'), findsNothing);
    },
  );
}
