import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dwabox/core/clock/clock.dart';
import 'package:dwabox/core/db/app_database.dart';
import 'package:dwabox/core/providers.dart';
import 'package:dwabox/features/auth/domain/auth_models.dart';
import 'package:dwabox/features/inventory/data/drift_inventory_repository.dart';
import 'package:dwabox/features/inventory/domain/inventory_models.dart';
import 'package:dwabox/features/pillbox/data/drift_pillbox_repository.dart';
import 'package:dwabox/features/pillbox/domain/pillbox_models.dart';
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

const _viewerProfile = UserProfile(
  uid: 'test-viewer',
  email: 'viewer@dwabox.test',
  displayName: 'Salma',
  householdId: 'household-test',
  householdName: 'Foyer de test',
  joinCode: 'ABC123',
  role: UserRole.viewer,
);

class _FixedClock implements Clock {
  const _FixedClock(this.value);

  final DateTime value;

  @override
  DateTime now() => value;
}

class _Seed {
  const _Seed({
    required this.clock,
    required this.memberId,
    required this.medicineId,
  });

  final Clock clock;
  final int memberId;
  final int medicineId;
}

Widget _app(
  AppDatabase database,
  Clock clock, {
  UserProfile profile = _adminProfile,
}) {
  return ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(database),
      clockProvider.overrideWithValue(clock),
      firebaseBootstrapProvider.overrideWithValue(
        const FirebaseBootstrap(available: true),
      ),
      authRepositoryProvider.overrideWithValue(null),
      cloudSyncProvider.overrideWithValue(null),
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

Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 20));
}

Future<void> _waitFor(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 30 && finder.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.pump(const Duration(milliseconds: 100));
}

Future<void> _openPillbox(WidgetTester tester) async {
  await tester.tap(find.text('Pilulier').last);
  for (var i = 0;
      i < 30 &&
          find.byKey(const Key('pillbox-progress')).evaluate().isEmpty;
      i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  await _settle(tester);
}

Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  for (var i = 0; i < 20 && target.evaluate().isEmpty; i++) {
    final lists = find.byType(ListView);
    if (lists.evaluate().isEmpty) break;
    await tester.drag(lists.last, const Offset(0, -200));
    await tester.pump(const Duration(milliseconds: 60));
  }
  await _settle(tester);
}

/// Scrolls the reminder editor until [target] is built and visible.
Future<void> _reveal(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(
    target,
    180,
    scrollable: find.byType(Scrollable).last,
  );
  await tester.pump(const Duration(milliseconds: 100));
}

Future<_Seed> _seed(AppDatabase db, DateTime at) async {
  final clock = _FixedClock(at);
  final pillbox = DriftPillboxRepository(db, clock);
  final inventory = DriftInventoryRepository(db, clock);
  final memberId = await pillbox.addMember('Yassine');
  final medicineId = await inventory.addMedicine(
    MedicineDraft(
      name: 'Doliprane',
      categoryId: null,
      quantity: 20,
      expiryDate: DateTime(at.year + 3, 1, 1),
    ),
  );
  return _Seed(clock: clock, memberId: memberId, medicineId: medicineId);
}

void main() {
  testWidgets('pillbox shows the day plan, records a dose and undoes it',
      (tester) async {
    final now = DateTime.now();
    final clock = _FixedClock(DateTime(now.year, now.month, now.day, 9));
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final seed = await _seed(db, clock.now());
    await DriftPillboxRepository(db, clock).addSchedule(
      memberId: seed.memberId,
      medicineId: seed.medicineId,
      slot: IntakeSlot.matin,
      timeMinutes: 8 * 60,
      daysOfWeek: Weekdays.everyDay,
    );

    await tester.pumpWidget(_app(db, clock));
    await _settle(tester);
    await _openPillbox(tester);

    expect(find.text('Progression du jour'), findsOneWidget);
    expect(find.text('Doliprane'), findsOneWidget);
    expect(find.text('08:00'), findsOneWidget);
    expect(find.text('En retard'), findsOneWidget);
    expect(find.text('1 en retard'), findsOneWidget);
    expect(find.text('Pris'), findsOneWidget);

    final pris = find.text('Pris');
    await tester.ensureVisible(pris);
    await tester.pump();
    await tester.tap(pris);
    await _waitFor(tester, find.text('Annuler'));

    expect(find.text('Prise enregistrée'), findsOneWidget);
    expect(find.text('1/1 prises'), findsOneWidget);
    expect(await db.select(db.intakeLogs).get(), hasLength(1));
    var medicines = await db.select(db.medicines).get();
    expect(medicines.single.quantity, 19);

    await tester.tap(find.text('Annuler'));
    await _waitFor(tester, find.text('Pris'));

    expect(await db.select(db.intakeLogs).get(), isEmpty);
    medicines = await db.select(db.medicines).get();
    expect(medicines.single.quantity, 20);

    await _unmount(tester);
  });

  test('daily logs reset and finished treatments leave the pillbox', () async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day, 9);
    final clock = _FixedClock(today);
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final seed = await _seed(db, today);
    final pillbox = DriftPillboxRepository(db, clock);

    final ongoing = await pillbox.addSchedule(
      memberId: seed.memberId,
      medicineId: seed.medicineId,
      slot: IntakeSlot.matin,
      timeMinutes: 8 * 60,
      daysOfWeek: Weekdays.everyDay,
    );
    final yesterday = DateTime(today.year, today.month, today.day - 1, 9);
    await pillbox.takeDose(
      scheduleId: ongoing,
      medicineId: seed.medicineId,
      date: yesterday,
      takenAt: yesterday,
    );

    final todaysDoses = await pillbox.watchOccurrences(today).first;
    expect(todaysDoses, hasLength(1));
    expect(todaysDoses.single.schedule.id, ongoing);
    expect(todaysDoses.single.isTaken, isFalse);
    expect(todaysDoses.single.log, isNull);

    final finished = await pillbox.addSchedule(
      memberId: seed.memberId,
      medicineId: seed.medicineId,
      slot: IntakeSlot.soir,
      timeMinutes: 20 * 60,
      daysOfWeek: Weekdays.everyDay,
      endDate: yesterday,
    );
    final afterCompletion = await pillbox.watchOccurrences(today).first;
    expect(afterCompletion.map((item) => item.schedule.id), isNot(contains(finished)));
    final schedules = await pillbox.watchSchedules().first;
    final finishedSchedule =
        schedules.firstWhere((schedule) => schedule.id == finished);
    expect(finishedSchedule.isFinishedOn(today), isTrue);
  });

  testWidgets('reminder editor creates doses, weekdays and duration',
      (tester) async {
    final now = DateTime.now();
    final clock = _FixedClock(DateTime(now.year, now.month, now.day, 9));
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final seed = await _seed(db, clock.now());

    await tester.pumpWidget(_app(db, clock));
    await _settle(tester);
    await _openPillbox(tester);
    expect(find.text('Aucune prise prévue'), findsOneWidget);

    await tester.tap(find.text('Rappel'));
    await _settleRoute(tester);

    expect(find.text('Programmer un traitement'), findsOneWidget);
    expect(find.text('Doliprane'), findsWidgets);
    expect(find.text('Yassine'), findsWidgets);
    expect(find.text('08:00'), findsOneWidget);

    await tester.tap(find.byKey(const Key('schedule-doses')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('2 fois par jour').last);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('20:00'), findsOneWidget);

    final sunday = find.byKey(const Key('schedule-day-7'));
    await _reveal(tester, sunday);
    await tester.tap(sunday);
    await tester.pump();

    final duration = find.byKey(const Key('schedule-duration'));
    await _reveal(tester, duration);
    await tester.enterText(duration, '5');
    await tester.pump();

    await tester.tap(find.byKey(const Key('schedule-save')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));

    expect(find.text('Programmer un traitement'), findsNothing);
    final rows = await db.select(db.intakeSchedules).get();
    expect(rows, hasLength(2));
    expect(rows.map((row) => row.timeMinutes).toSet(), {8 * 60, 20 * 60});
    expect(rows.every((row) => row.memberId == seed.memberId), isTrue);
    expect(rows.every((row) => row.medicineId == seed.medicineId), isTrue);
    expect(rows.every((row) => row.daysOfWeek == 63), isTrue);
    final expectedEnd = DateTime(now.year, now.month, now.day + 4);
    for (final row in rows) {
      expect(row.endDate, isNotNull);
      expect(dateOnly(row.endDate!), expectedEnd);
    }

    await _unmount(tester);
  });

  testWidgets('reminder editor prepopulates and updates an existing reminder',
      (tester) async {
    final now = DateTime.now();
    final clock = _FixedClock(DateTime(now.year, now.month, now.day, 9));
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final seed = await _seed(db, clock.now());
    final end = DateTime(now.year, now.month, now.day + 6);
    final scheduleId = await DriftPillboxRepository(db, clock).addSchedule(
      memberId: seed.memberId,
      medicineId: seed.medicineId,
      slot: IntakeSlot.matin,
      timeMinutes: 8 * 60,
      daysOfWeek: 63,
      endDate: end,
    );

    await tester.pumpWidget(_app(db, clock));
    await _settle(tester);
    await _openPillbox(tester);

    await tester.ensureVisible(find.byTooltip('Modifier le rappel'));
    await tester.pump();
    await tester.tap(find.byTooltip('Modifier le rappel'));
    await _settleRoute(tester);

    expect(find.text('Modifier le rappel'), findsOneWidget);
    expect(find.text('08:00'), findsOneWidget);
    expect(find.text('Doliprane'), findsWidgets);
    expect(find.text('Yassine'), findsWidgets);

    final durationKey = find.byKey(const Key('schedule-duration'));
    await _reveal(tester, durationKey);
    final durationField = tester.widget<TextFormField>(durationKey);
    expect(durationField.controller?.text, '7');

    await tester.enterText(durationKey, '10');
    await tester.pump();
    await tester.tap(find.byKey(const Key('schedule-save')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));

    expect(find.text('Modifier le rappel'), findsNothing);
    final rows = await db.select(db.intakeSchedules).get();
    expect(rows, hasLength(1));
    final row = rows.single;
    expect(row.id, scheduleId);
    expect(row.timeMinutes, 8 * 60);
    expect(row.daysOfWeek, 63);
    expect(row.endDate, isNotNull);
    expect(
      dateOnly(row.endDate!),
      dateOnly(row.createdAt).add(const Duration(days: 9)),
    );

    await _unmount(tester);
  });

  testWidgets('reminder editor blocks invalid duration and empty weekdays',
      (tester) async {
    final now = DateTime.now();
    final clock = _FixedClock(DateTime(now.year, now.month, now.day, 9));
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await _seed(db, clock.now());

    await tester.pumpWidget(_app(db, clock));
    await _settle(tester);
    await _openPillbox(tester);
    await tester.tap(find.text('Rappel'));
    await _settleRoute(tester);

    final duration = find.byKey(const Key('schedule-duration'));
    await _reveal(tester, duration);
    await tester.enterText(duration, '0');
    await tester.tap(find.byKey(const Key('schedule-save')));
    await tester.pump();

    expect(find.text('Indiquez au moins 1 jour.'), findsOneWidget);
    expect(find.text('Programmer un traitement'), findsOneWidget);
    expect(await db.select(db.intakeSchedules).get(), isEmpty);

    for (var weekday = 1; weekday <= 7; weekday++) {
      final chip = find.byKey(Key('schedule-day-$weekday'));
      await _reveal(tester, chip);
      await tester.tap(chip);
      await tester.pump();
    }
    await tester.tap(find.byKey(const Key('schedule-save')));
    await tester.pump();

    expect(find.text('Choisissez au moins un jour de prise.'), findsOneWidget);
    expect(await db.select(db.intakeSchedules).get(), isEmpty);

    await _unmount(tester);
  });

  testWidgets('finished treatments are listed after they stop occurring',
      (tester) async {
    final now = DateTime.now();
    final clock = _FixedClock(DateTime(now.year, now.month, now.day, 9));
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final seed = await _seed(db, clock.now());
    final scheduleId = await DriftPillboxRepository(db, clock).addSchedule(
      memberId: seed.memberId,
      medicineId: seed.medicineId,
      slot: IntakeSlot.matin,
      timeMinutes: 8 * 60,
      daysOfWeek: Weekdays.everyDay,
      endDate: DateTime(now.year, now.month, now.day - 1),
    );
    await (db.update(db.intakeSchedules)
          ..where((row) => row.id.equals(scheduleId)))
        .write(
      IntakeSchedulesCompanion(
        createdAt: Value(DateTime(now.year, now.month, now.day - 10)),
      ),
    );

    await tester.pumpWidget(_app(db, clock));
    await _settle(tester);
    await _openPillbox(tester);

    expect(find.text('Aucune prise prévue'), findsOneWidget);
    await _scrollTo(tester, find.text('Traitements terminés'));
    expect(find.text('Traitements terminés'), findsOneWidget);
    expect(find.text('Doliprane'), findsOneWidget);
    expect(find.textContaining('terminé le'), findsOneWidget);

    await _unmount(tester);
  });

  testWidgets('viewers can read the pillbox but cannot act on it',
      (tester) async {
    final now = DateTime.now();
    final clock = _FixedClock(DateTime(now.year, now.month, now.day, 9));
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final seed = await _seed(db, clock.now());
    await DriftPillboxRepository(db, clock).addSchedule(
      memberId: seed.memberId,
      medicineId: seed.medicineId,
      slot: IntakeSlot.matin,
      timeMinutes: 8 * 60,
      daysOfWeek: Weekdays.everyDay,
    );

    await tester.pumpWidget(_app(db, clock, profile: _viewerProfile));
    await _settle(tester);
    await _openPillbox(tester);

    expect(find.text('Doliprane'), findsOneWidget);
    expect(find.text('Pris'), findsNothing);
    expect(find.byTooltip('Modifier le rappel'), findsNothing);
    await _scrollTo(tester, find.textContaining('ne permet pas d’enregistrer'));
    expect(
      find.textContaining('ne permet pas d’enregistrer'),
      findsOneWidget,
    );

    await _unmount(tester);
  });

  for (final scale in [1.0, 1.3, 2.0]) {
    testWidgets('pillbox and reminder editor lay out at 360x800, scale $scale',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(() => tester.binding.setSurfaceSize(null));
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final now = DateTime.now();
      final clock = _FixedClock(DateTime(now.year, now.month, now.day, 9));
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final seed = await _seed(db, clock.now());
      final pillbox = DriftPillboxRepository(db, clock);
      await pillbox.addSchedule(
        memberId: seed.memberId,
        medicineId: seed.medicineId,
        slot: IntakeSlot.matin,
        timeMinutes: 8 * 60,
        daysOfWeek: Weekdays.everyDay,
      );
      await pillbox.addSchedule(
        memberId: seed.memberId,
        medicineId: seed.medicineId,
        slot: IntakeSlot.soir,
        timeMinutes: 20 * 60,
        daysOfWeek: Weekdays.everyDay,
      );

      await tester.pumpWidget(_app(db, clock));
      await _settle(tester);
      await _openPillbox(tester);
      expect(tester.takeException(), isNull);

      await tester.drag(find.byType(ListView).last, const Offset(0, -500));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);

      await tester.drag(find.byType(ListView).last, const Offset(0, 900));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);

      final edits = find.byTooltip('Modifier le rappel');
      await _scrollTo(tester, edits);
      expect(edits, findsWidgets);
      final edit = edits.first;
      await tester.ensureVisible(edit);
      await tester.pump();
      await tester.tap(edit);
      await _settleRoute(tester);
      expect(find.text('Modifier le rappel'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.drag(find.byType(ListView).last, const Offset(0, -600));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);

      await _unmount(tester);
    });
  }
}
