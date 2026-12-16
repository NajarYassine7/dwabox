import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dwabox/core/clock/clock.dart';
import 'package:dwabox/core/db/app_database.dart';
import 'package:dwabox/core/providers.dart';
import 'package:dwabox/features/auth/domain/auth_models.dart';
import 'package:dwabox/features/auth/domain/auth_repository.dart';
import 'package:dwabox/features/inventory/domain/inventory_models.dart';
import 'package:dwabox/features/pharmacies/domain/guard_marks.dart';
import 'package:dwabox/features/pharmacies/domain/pharmacy_models.dart';
import 'package:dwabox/features/pharmacies/domain/pharmacy_repository.dart';
import 'package:dwabox/features/pillbox/data/drift_pillbox_repository.dart';
import 'package:dwabox/features/pillbox/domain/pillbox_models.dart';
import 'package:dwabox/features/settings/domain/app_settings.dart';
import 'package:dwabox/features/settings/domain/settings_repository.dart';
import 'package:dwabox/main.dart';

const _admin = UserProfile(
  uid: 'test-admin',
  email: 'admin@dwabox.test',
  displayName: 'Yassine',
  householdId: 'household-test',
  householdName: 'Foyer de test',
  joinCode: 'ABC123',
  role: UserRole.admin,
);

class _Clock implements Clock {
  const _Clock(this.value);
  final DateTime value;
  @override
  DateTime now() => value;
}

class _FakeAuth implements AuthRepository {
  @override
  Stream<UserProfile?> authStateChanges() => Stream.value(_admin);
  @override
  Future<UserProfile> signIn({required String email, required String password}) async => _admin;
  @override
  Future<UserProfile> register({required String email, required String password, required String displayName, String? joinCode}) async => _admin;
  @override
  Future<void> signOut() async {}
  @override
  Future<void> sendPasswordReset(String email) async {}
  @override
  Future<UserProfile?> refreshProfile() async => _admin;
  @override
  Future<void> joinHousehold(String joinCode) async {}
  @override
  Stream<List<HouseholdMember>> watchMembers(String householdId) => Stream.value(const [
    HouseholdMember(uid: 'test-admin', displayName: 'Yassine', email: 'admin@dwabox.test', role: UserRole.admin),
    HouseholdMember(uid: 'test-member', displayName: 'Mohammed Abdelkader', email: 'mohammed.abdelkader@exemple.test', role: UserRole.member, joinedAt: null),
  ]);
  @override
  Future<void> updateMemberRole({required String householdId, required String memberUid, required UserRole role}) async {}
  @override
  Future<void> leaveHousehold() async {}
}

class _FakeSettings implements SettingsRepository {
  @override
  Stream<AppSettings> watch() => Stream.value(const AppSettings(onboarded: true, expirySoonDays: 30));
  @override
  Future<AppSettings> load() async => const AppSettings(onboarded: true, expirySoonDays: 30);
  @override
  Future<void> save(AppSettings settings) async {}
  @override
  Future<void> setOnboarded(bool value) async {}
}

class _FakePharmacy implements PharmacyRepository {
  _FakePharmacy(this.items);
  final List<Pharmacy> items;
  @override
  Stream<List<Pharmacy>> watchPharmacies() => Stream.value(items);
  @override
  Future<void> ensureSeededFromAsset() async {}
  @override
  Future<int> importFromJson(String jsonText, {bool replaceExisting = true}) async => 0;
  @override
  Future<String> exportJson() async => '{"pharmacies": []}';
  @override
  Future<DateTime?> lastUpdatedAt() async => DateTime(2026, 12, 16);
}

void main() {
  final viewports = <(String, Size, List<double>)>[
    ('phone-320', const Size(320, 640), [1.0, 1.6, 2.0]),
    ('phone-360', const Size(360, 800), [1.0, 2.0]),
    ('phone-390', const Size(390, 844), [1.0, 2.0]),
    ('tablet-1024', const Size(1024, 768), [1.0, 1.6]),
    ('landscape-640', const Size(640, 360), [1.0, 1.6]),
  ];

  for (final (name, size, scales) in viewports) {
    for (final scale in scales) {
      testWidgets('phase6 audit $name scale $scale', (tester) async {
        await tester.binding.setSurfaceSize(size);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(() => tester.binding.setSurfaceSize(null));
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        final now = DateTime.now();
        final clock = _Clock(DateTime(now.year, now.month, now.day, 9));
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final inventory = DriftPillboxRepository(db, clock);

        final medRow = await db.into(db.medicines).insertReturning(
          MedicinesCompanion.insert(
            name: 'Doliprane 1000 mg comprimés boîte de 8',
            quantity: const Value(2),
            expiryDate: const Value(null),
            lowStockThreshold: const Value(3),
          ),
        );
        final med2Row = await db.into(db.medicines).insertReturning(
          MedicinesCompanion.insert(
            name: 'Amoxicilline',
            quantity: const Value(20),
            expiryDate: Value(clock.now().add(const Duration(days: 150))),
            lowStockThreshold: const Value(3),
          ),
        );
        final memberRow = await db.into(db.familyMembers).insertReturning(
          FamilyMembersCompanion.insert(name: 'Yassine'),
        );
        final member2Row = await db.into(db.familyMembers).insertReturning(
          FamilyMembersCompanion.insert(name: 'Mohammed Abdelkader'),
        );
        final scheduleId = await inventory.addSchedule(
          memberId: memberRow.id,
          medicineId: medRow.id,
          slot: IntakeSlot.matin,
          timeMinutes: 8 * 60,
          daysOfWeek: Weekdays.everyDay,
        );
        await inventory.addSchedule(
          memberId: member2Row.id,
          medicineId: med2Row.id,
          slot: IntakeSlot.soir,
          timeMinutes: 20 * 60,
          daysOfWeek: Weekdays.everyDay,
        );
        await inventory.takeDose(
          scheduleId: scheduleId,
          medicineId: medRow.id,
          date: clock.now(),
          takenAt: clock.now(),
        );
        await inventory.addAppointment(
          memberId: memberRow.id,
          title: 'Cardiologue de contrôle',
          scheduledAt: DateTime(now.year, now.month, now.day, 14),
          location: 'Clinique Atlas, 12 boulevard Mohammed V',
          notes: 'Apporter les ordonnances et la carte de mutuelle.',
        );
        await inventory.addAppointment(
          memberId: member2Row.id,
          title: 'Dentiste',
          scheduledAt: DateTime(now.year, now.month, now.day + 1, 10),
        );
        await inventory.addAppointment(
          memberId: memberRow.id,
          title: 'Analyse sanguine',
          scheduledAt: DateTime(now.year, now.month, now.day - 1, 10),
        );

        final pharmacies = [
          Pharmacy(
            id: 1,
            name: 'Pharmacie Atlas',
            neighborhood: 'Casablanca',
            phone: '0522001122',
            address: 'Boulevard Mohammed V',
            guardPeriod: '',
            updatedAt: clock.now(),
            isSample: false,
          ),
          Pharmacy(
            id: 2,
            name: 'Pharmacie Al Amal',
            neighborhood: 'Rabat',
            phone: '-',
            address: 'Rue des Écoles',
            guardPeriod: '',
            updatedAt: clock.now(),
            isSample: false,
          ),
        ];
        final marks = [
          GuardMark(
            key: pharmacyKey(pharmacies[0]),
            name: pharmacies[0].name,
            city: pharmacies[0].neighborhood,
            from: clock.now(),
            to: clock.now(),
          ),
        ];

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              databaseProvider.overrideWithValue(db),
              clockProvider.overrideWithValue(clock),
              authRepositoryProvider.overrideWithValue(_FakeAuth()),
              settingsRepositoryProvider.overrideWithValue(_FakeSettings()),
              pharmacyRepositoryProvider.overrideWithValue(_FakePharmacy(pharmacies)),
              guardMarksProvider.overrideWith((ref) => Stream.value(marks)),
              cloudSyncProvider.overrideWithValue(null),
              firebaseBootstrapProvider.overrideWithValue(
                const FirebaseBootstrap(available: true),
              ),
              missedDosesProvider.overrideWith((ref) async => [
                MissedDoseEntry(
                  date: DateTime(now.year, now.month, now.day - 1),
                  member: FamilyMember(id: 1, name: 'Mohammed Abdelkader', colorValue: null, createdAt: now),
                  medicine: Medicine(
                    id: 1,
                    name: 'Doliprane 1000 mg comprimés boîte de 8',
                    categoryId: null,
                    categoryName: null,
                    quantity: 2,
                    expiryDate: null,
                    lowStockThreshold: 3,
                    createdAt: now,
                    updatedAt: now,
                  ),
                  planned: 3,
                  taken: 1,
                ),
              ]),
            ],
            child: const DwaBoxApp(),
          ),
        );
        await _settle(tester);

        final errors = <String>[];
        void check(String label) {
          while (true) {
            final e = tester.takeException();
            if (e == null) break;
            final line = '$name/$scale $label: ${e.toString().split('\n').first}';
            errors.add(line);
            debugPrint('AUDIT $line');
          }
        }

        Future<void> tapText(String text, {int index = -1}) async {
          final f = find.text(text);
          if (f.evaluate().isEmpty) return;
          final target = index < 0 ? f.last : f.at(index);
          await tester.ensureVisible(target);
          await tester.pump(const Duration(milliseconds: 60));
          await tester.tap(target, warnIfMissed: false);
          await _settleRoute(tester);
        }

        Future<void> scrollList(double dy) async {
          final lists = find.byType(ListView);
          if (lists.evaluate().isEmpty) return;
          await tester.drag(lists.last, Offset(0, dy), warnIfMissed: false);
          await tester.pump(const Duration(milliseconds: 100));
        }

        await _settle(tester);
        check('dashboard initial');
        await scrollList(-500);
        check('dashboard scrolled');

        await tapText('Inventaire');
        check('inventory');
        await scrollList(-500);
        check('inventory scrolled');
        final editBtn = find.byTooltip('Modifier');
        if (editBtn.evaluate().isNotEmpty) {
          await tester.ensureVisible(editBtn.first);
          await tester.pump(const Duration(milliseconds: 60));
          await tester.tap(editBtn.first, warnIfMissed: false);
          await _settleRoute(tester);
          check('medicine editor');
          if (find.text('Modifier le médicament').evaluate().isNotEmpty) {
            await tester.drag(find.byType(ListView).last, const Offset(0, -600), warnIfMissed: false);
            await tester.pump(const Duration(milliseconds: 100));
            check('medicine editor scrolled');
            await tester.tap(find.byTooltip('Annuler').first, warnIfMissed: false);
            await _settleRoute(tester);
          }
        }

        await tapText('Pilulier');
        check('pillbox');
        final missedBtn = find.byTooltip('Prises oubliées');
        if (missedBtn.evaluate().isNotEmpty) {
          await tester.tap(missedBtn, warnIfMissed: false);
          await _settleRoute(tester);
          check('missed history');
          if (find.text('Prises oubliées').evaluate().isNotEmpty) {
            await tester.drag(find.byType(ListView).last, const Offset(0, -400), warnIfMissed: false);
            await tester.pump(const Duration(milliseconds: 100));
            check('missed history scrolled');
            await tester.tap(find.byType(BackButton), warnIfMissed: false);
            await _settleRoute(tester);
          }
        }
        await scrollList(-500);
        check('pillbox scrolled');
        final reminderFab = find.widgetWithText(FloatingActionButton, 'Rappel');
        if (reminderFab.evaluate().isNotEmpty) {
          await tester.tap(reminderFab, warnIfMissed: false);
          await _settleRoute(tester);
          check('schedule editor');
          if (find.text('Modifier le rappel').evaluate().isNotEmpty ||
              find.text('Programmer un traitement').evaluate().isNotEmpty) {
            await tester.drag(find.byType(ListView).last, const Offset(0, -700), warnIfMissed: false);
            await tester.pump(const Duration(milliseconds: 100));
            check('schedule editor scrolled');
            await tester.tap(find.byTooltip('Annuler').first, warnIfMissed: false);
            await _settleRoute(tester);
          }
        }

        await tapText('Pharmacies');
        check('pharmacies');
        final import = find.byTooltip('Importer un fichier JSON');
        if (import.evaluate().isNotEmpty) {
          await tester.ensureVisible(import);
          await tester.pump(const Duration(milliseconds: 80));
          await tester.tap(import);
          await _settleRoute(tester);
          check('import dialog');
          if (find.text('Importer des pharmacies').evaluate().isNotEmpty) {
            await tester.tap(find.text('Annuler').last);
            await _settleRoute(tester);
          }
        }
        await scrollList(-600);
        check('pharmacies scrolled');
        for (var i = 0;
            i < 12 && find.text('De garde').hitTestable().evaluate().isEmpty;
            i++) {
          await scrollList(-300);
        }
        final guard = find.text('De garde').hitTestable();
        if (guard.evaluate().isNotEmpty) {
          await tester.tap(guard.last, warnIfMissed: false);
          await _settleRoute(tester);
          check('guard sheet');
          await tester.tapAt(const Offset(5, 5));
          await _settleRoute(tester);
        }

        await tapText('Agenda');
        check('agenda');
        await scrollList(-500);
        check('agenda scrolled');
        if (find.text('Passés').evaluate().isNotEmpty) {
          await tester.ensureVisible(find.text('Passés').last);
          await tester.pump(const Duration(milliseconds: 60));
          await tester.tap(find.text('Passés').last, warnIfMissed: false);
          await _settleRoute(tester);
          check('agenda past');
        }
        final apptFab = find.widgetWithText(FloatingActionButton, 'Rendez-vous');
        if (apptFab.evaluate().isNotEmpty) {
          await tester.tap(apptFab, warnIfMissed: false);
          await _settleRoute(tester);
          check('appointment editor');
          if (find.text('Nouveau rendez-vous').evaluate().isNotEmpty) {
            await tester.drag(find.byType(ListView).last, const Offset(0, -600), warnIfMissed: false);
            await tester.pump(const Duration(milliseconds: 100));
            check('appointment editor scrolled');
            await tester.tap(find.byTooltip('Annuler').first, warnIfMissed: false);
            await _settleRoute(tester);
          }
        }

        final settingsBtn = find.byTooltip('Paramètres');
        if (settingsBtn.evaluate().isNotEmpty) {
          await tester.tap(settingsBtn, warnIfMissed: false);
          await _settleRoute(tester);
          check('settings');
          await scrollList(-700);
          check('settings scrolled');
          await scrollList(900);
          final manage = find.text('Gérer');
          if (manage.evaluate().isNotEmpty) {
            await tester.ensureVisible(manage);
            await tester.pump(const Duration(milliseconds: 60));
            await tester.tap(manage, warnIfMissed: false);
            await _settleRoute(tester);
            check('users');
            for (var i = 0; i < 10 && find.byTooltip('Modifier les droits').evaluate().isEmpty; i++) {
              await scrollList(-400);
            }
            check('users scrolled');
            final popups = find.byTooltip('Modifier les droits');
            if (popups.evaluate().isNotEmpty) {
              await tester.ensureVisible(popups.first);
              await tester.pump(const Duration(milliseconds: 60));
              await tester.tap(popups.first, warnIfMissed: false);
              await _settleRoute(tester);
              check('role popup');
              await tester.tapAt(const Offset(5, 5));
              await _settleRoute(tester);
            }
            await tester.tap(find.byType(BackButton).last, warnIfMissed: false);
            await _settleRoute(tester);
          }
        }

        check('final');
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 20));
        if (errors.isNotEmpty) {
          fail('Layout errors:\n${errors.join('\n')}');
        }
      });
    }
  }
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
