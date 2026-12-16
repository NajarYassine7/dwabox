import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dwabox/core/clock/clock.dart';
import 'package:dwabox/core/db/app_database.dart';
import 'package:dwabox/core/providers.dart';
import 'package:dwabox/features/auth/domain/auth_models.dart';
import 'package:dwabox/features/pharmacies/domain/guard_marks.dart';
import 'package:dwabox/features/pharmacies/domain/pharmacy_models.dart';
import 'package:dwabox/features/pharmacies/domain/pharmacy_repository.dart';
import 'package:dwabox/features/pillbox/data/drift_pillbox_repository.dart';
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

class _FakePharmacyRepository implements PharmacyRepository {
  _FakePharmacyRepository(this.items);

  final List<Pharmacy> items;

  @override
  Stream<List<Pharmacy>> watchPharmacies() => Stream.value(items);

  @override
  Future<void> ensureSeededFromAsset() async {}

  @override
  Future<int> importFromJson(String jsonText, {bool replaceExisting = true}) async {
    return 0;
  }

  @override
  Future<String> exportJson() async => '{"pharmacies": []}';

  @override
  Future<DateTime?> lastUpdatedAt() async => DateTime(2026, 12, 16);
}

Widget _app(
  AppDatabase database,
  Clock clock,
  List<Pharmacy> pharmacies, {
  List<GuardMark> marks = const [],
  UserProfile profile = _adminProfile,
}) {
  return ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(database),
      clockProvider.overrideWithValue(clock),
      pharmacyRepositoryProvider.overrideWithValue(
        _FakePharmacyRepository(pharmacies),
      ),
      guardMarksProvider.overrideWith((ref) => Stream.value(marks)),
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

List<Pharmacy> _pharmacies(DateTime day) => [
      Pharmacy(
        id: 1,
        name: 'Pharmacie Atlas',
        neighborhood: 'Casablanca',
        phone: '0522001122',
        address: 'Boulevard Mohammed V',
        guardPeriod: '',
        updatedAt: day,
        isSample: false,
        latitude: 33.59,
        longitude: -7.62,
      ),
      Pharmacy(
        id: 2,
        name: 'Pharmacie Andalous',
        neighborhood: 'Rabat',
        phone: '-',
        address: 'Avenue Hassan II',
        guardPeriod: '',
        updatedAt: day,
        isSample: false,
        latitude: 34.02,
        longitude: -6.83,
      ),
      Pharmacy(
        id: 3,
        name: 'Pharmacie Al Amal',
        neighborhood: 'Casablanca',
        phone: '-',
        address: 'Rue des Écoles',
        guardPeriod: '',
        updatedAt: day,
        isSample: false,
      ),
    ];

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

Future<void> _scrollUntil(
  WidgetTester tester,
  Key listKey,
  Finder target, {
  double delta = -250,
  int times = 24,
}) async {
  for (var i = 0; i < times && target.evaluate().isEmpty; i++) {
    await tester.drag(find.byKey(listKey), Offset(0, delta));
    await tester.pump(const Duration(milliseconds: 60));
  }
  await tester.pump(const Duration(milliseconds: 120));
}

Future<void> _openPharmacies(WidgetTester tester) async {
  await tester.tap(find.text('Pharmacies').last);
  await _waitFor(tester, find.byKey(const Key('pharmacy-list')));
  await _settle(tester);
}

Future<void> _openAgenda(WidgetTester tester) async {
  await tester.tap(find.text('Agenda').last);
  await _waitFor(tester, find.byKey(const Key('agenda-list')));
  await _settle(tester);
}

void main() {
  testWidgets('pharmacies show on-duty first and filter by search and city',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final now = DateTime(2026, 12, 16, 9);
    final clock = _FixedClock(now);
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final pharmacies = _pharmacies(now);
    final mark = GuardMark(
      key: pharmacyKey(pharmacies.first),
      name: pharmacies.first.name,
      city: pharmacies.first.neighborhood,
      from: now,
      to: now,
    );

    await tester.pumpWidget(
      _app(db, clock, pharmacies, marks: [mark]),
    );
    await _settle(tester);
    await _openPharmacies(tester);

    expect(find.byKey(const Key('pharmacy-search')), findsOneWidget);
    expect(find.text('De garde aujourd’hui'), findsWidgets);
    expect(find.text('De garde'), findsWidgets);
    expect(
      find.byKey(const Key('pharmacy-on-duty-section')),
      findsOneWidget,
    );

    final firstCard = find.byKey(const Key('pharmacy-card-1'));
    final secondCard = find.byKey(const Key('pharmacy-card-2'));
    await _scrollUntil(
      tester,
      const Key('pharmacy-list'),
      secondCard,
      delta: -200,
    );
    expect(firstCard, findsOneWidget);
    expect(secondCard, findsOneWidget);
    expect(
      tester.getTopLeft(firstCard).dy,
      lessThan(tester.getTopLeft(secondCard).dy),
    );

    final search = find.byKey(const Key('pharmacy-search'));
    await tester.ensureVisible(search);
    await tester.enterText(search, 'Andalous');
    await _settle(tester);

    expect(find.byKey(const Key('pharmacy-card-1')), findsNothing);
    expect(find.byKey(const Key('pharmacy-card-2')), findsOneWidget);

    await tester.tap(find.byTooltip('Effacer la recherche'));
    await _settle(tester);
    expect(find.byKey(const Key('pharmacy-card-1')), findsOneWidget);

    final rabat = find.byKey(const ValueKey('pharmacy-city-Rabat'));
    await tester.ensureVisible(rabat);
    await tester.tap(rabat);
    await _settle(tester);

    expect(find.byKey(const Key('pharmacy-card-2')), findsOneWidget);
    expect(find.byKey(const Key('pharmacy-card-1')), findsNothing);

    final reset = find.text('Réinitialiser');
    await tester.ensureVisible(reset);
    await tester.tap(reset);
    await _settle(tester);
    expect(find.byKey(const Key('pharmacy-card-1')), findsOneWidget);

    await _unmount(tester);
  });

  testWidgets('pharmacy search shows a recoverable empty state',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final now = DateTime(2026, 12, 16, 9);
    final clock = _FixedClock(now);
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(_app(db, clock, _pharmacies(now)));
    await _settle(tester);
    await _openPharmacies(tester);

    final search = find.byKey(const Key('pharmacy-search'));
    await tester.enterText(search, 'introuvable');
    await _settle(tester);

    await _scrollUntil(
      tester,
      const Key('pharmacy-list'),
      find.text('Aucune pharmacie trouvée'),
      delta: -220,
    );
    expect(find.text('Aucune pharmacie trouvée'), findsOneWidget);
    expect(find.text('Effacer les filtres'), findsOneWidget);

    await tester.tap(find.text('Effacer les filtres'));
    await _settle(tester);
    await _scrollUntil(
      tester,
      const Key('pharmacy-list'),
      find.byKey(const Key('pharmacy-card-1')),
      delta: -220,
    );
    expect(find.byKey(const Key('pharmacy-card-1')), findsOneWidget);

    await _unmount(tester);
  });

  testWidgets('agenda groups upcoming appointments and filters by day and past',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final now = DateTime(2026, 12, 16, 9);
    final clock = _FixedClock(now);
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final pillbox = DriftPillboxRepository(db, clock);
    final memberId = await pillbox.addMember('Yassine');
    final todayId = await pillbox.addAppointment(
      memberId: memberId,
      title: 'Dentiste',
      scheduledAt: DateTime(2026, 12, 16, 14),
      location: 'Cabinet central',
      notes: 'Apporter la carte',
    );
    final tomorrowId = await pillbox.addAppointment(
      memberId: memberId,
      title: 'Cardiologue',
      scheduledAt: DateTime(2026, 12, 17, 10),
    );
    final pastId = await pillbox.addAppointment(
      memberId: memberId,
      title: 'Vaccin',
      scheduledAt: DateTime(2026, 12, 15, 9),
    );

    await tester.pumpWidget(_app(db, clock, _pharmacies(now)));
    await _settle(tester);
    await _openAgenda(tester);
    await _waitFor(
      tester,
      find.byKey(Key('appointment-card-$todayId')),
    );

    expect(find.text('Dentiste'), findsOneWidget);
    expect(find.text('Cardiologue'), findsOneWidget);
    expect(find.text('Vaccin'), findsNothing);
    expect(find.text('Aujourd’hui'), findsWidgets);

    final tomorrowChip = find.byKey(const Key('agenda-day-2026-12-17'));
    await tester.ensureVisible(tomorrowChip);
    await tester.tap(tomorrowChip);
    await _settle(tester);

    expect(find.byKey(Key('appointment-card-$todayId')), findsNothing);
    expect(
      find.byKey(Key('appointment-card-$tomorrowId')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('agenda-day-all')));
    await _settle(tester);
    expect(find.byKey(Key('appointment-card-$todayId')), findsOneWidget);

    await tester.tap(find.text('Passés'));
    await _settle(tester);

    expect(find.byKey(Key('appointment-card-$pastId')), findsOneWidget);
    expect(find.byKey(Key('appointment-card-$todayId')), findsNothing);
    expect(find.text('Passé'), findsOneWidget);

    await _unmount(tester);
  });

  testWidgets('agenda filters appointments by household member',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final now = DateTime(2026, 12, 16, 9);
    final clock = _FixedClock(now);
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final pillbox = DriftPillboxRepository(db, clock);
    final yassineId = await pillbox.addMember('Yassine');
    final salmaId = await pillbox.addMember('Salma');
    final dentistId = await pillbox.addAppointment(
      memberId: yassineId,
      title: 'Dentiste',
      scheduledAt: DateTime(2026, 12, 16, 14),
    );
    final pediatricianId = await pillbox.addAppointment(
      memberId: salmaId,
      title: 'Pédiatre',
      scheduledAt: DateTime(2026, 12, 16, 16),
    );

    await tester.pumpWidget(_app(db, clock, _pharmacies(now)));
    await _settle(tester);
    await _openAgenda(tester);
    await _waitFor(tester, find.byKey(Key('appointment-card-$dentistId')));
    expect(find.byKey(Key('appointment-card-$pediatricianId')), findsOneWidget);

    final salmaChip = find.byKey(Key('agenda-member-$salmaId'));
    await tester.ensureVisible(salmaChip);
    await tester.tap(salmaChip);
    await _settle(tester);

    expect(find.byKey(Key('appointment-card-$dentistId')), findsNothing);
    expect(
      find.byKey(Key('appointment-card-$pediatricianId')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('agenda-member-all')));
    await _settle(tester);
    expect(find.byKey(Key('appointment-card-$dentistId')), findsOneWidget);
    expect(
      find.byKey(Key('appointment-card-$pediatricianId')),
      findsOneWidget,
    );

    await _unmount(tester);
  });

  testWidgets('appointment editor validates and creates a rendez-vous',
      (tester) async {
    final now = DateTime(2026, 12, 16, 9);
    final clock = _FixedClock(now);
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await DriftPillboxRepository(db, clock).addMember('Yassine');

    await tester.pumpWidget(_app(db, clock, _pharmacies(now)));
    await _settle(tester);
    await _openAgenda(tester);

    await tester.tap(find.byType(FloatingActionButton));
    await _settleRoute(tester);

    expect(find.text('Nouveau rendez-vous'), findsOneWidget);
    await tester.tap(find.byKey(const Key('appointment-save')));
    await tester.pump();

    expect(find.text('Indiquez l’objet du rendez-vous.'), findsOneWidget);
    expect(await db.select(db.appointments).get(), isEmpty);

    await tester.enterText(
      find.byKey(const Key('appointment-title')),
      '  Ophtalmologue  ',
    );
    await tester.enterText(
      find.byKey(const Key('appointment-location')),
      '  Clinique Atlas  ',
    );
    await tester.tap(find.byKey(const Key('appointment-save')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));

    expect(find.text('Nouveau rendez-vous'), findsNothing);
    final rows = await db.select(db.appointments).get();
    expect(rows, hasLength(1));
    expect(rows.single.title, 'Ophtalmologue');
    expect(rows.single.location, 'Clinique Atlas');
    expect(rows.single.scheduledAt, DateTime(2026, 12, 17, 10));

    await _unmount(tester);
  });

  testWidgets('appointment editor edits in place and deletes with confirmation',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final now = DateTime(2026, 12, 16, 9);
    final clock = _FixedClock(now);
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final pillbox = DriftPillboxRepository(db, clock);
    final memberId = await pillbox.addMember('Yassine');
    final appointmentId = await pillbox.addAppointment(
      memberId: memberId,
      title: 'Dentiste',
      scheduledAt: DateTime(2026, 12, 16, 14),
      location: 'Cabinet central',
      notes: 'Apporter la carte',
    );

    await tester.pumpWidget(_app(db, clock, _pharmacies(now)));
    await _settle(tester);
    await _openAgenda(tester);
    await _waitFor(
      tester,
      find.byKey(Key('appointment-card-$appointmentId')),
    );

    final edit = find.byTooltip('Modifier le rendez-vous');
    await tester.ensureVisible(edit);
    await tester.tap(edit);
    await _settleRoute(tester);

    expect(find.text('Modifier le rendez-vous'), findsOneWidget);
    final titleField = tester.widget<TextFormField>(
      find.byKey(const Key('appointment-title')),
    );
    expect(titleField.controller?.text, 'Dentiste');

    await tester.enterText(
      find.byKey(const Key('appointment-title')),
      'Dentiste urgent',
    );
    await tester.tap(find.byKey(const Key('appointment-save')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));

    expect(find.text('Modifier le rendez-vous'), findsNothing);
    var rows = await db.select(db.appointments).get();
    expect(rows, hasLength(1));
    expect(rows.single.id, appointmentId);
    expect(rows.single.title, 'Dentiste urgent');
    expect(rows.single.location, 'Cabinet central');
    expect(rows.single.notes, 'Apporter la carte');

    final delete = find.byTooltip('Supprimer le rendez-vous');
    await tester.ensureVisible(delete);
    await tester.tap(delete);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Supprimer ce rendez-vous ?'), findsOneWidget);
    await tester.tap(find.text('Supprimer'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    rows = await db.select(db.appointments).get();
    expect(rows, isEmpty);
    expect(find.text('Aucun rendez-vous prévu'), findsOneWidget);

    await _unmount(tester);
  });

  testWidgets('viewers can read the agenda but cannot manage appointments',
      (tester) async {
    final now = DateTime(2026, 12, 16, 9);
    final clock = _FixedClock(now);
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final pillbox = DriftPillboxRepository(db, clock);
    final memberId = await pillbox.addMember('Salma');
    final appointmentId = await pillbox.addAppointment(
      memberId: memberId,
      title: 'Dentiste',
      scheduledAt: DateTime(2026, 12, 16, 14),
    );

    await tester.pumpWidget(
      _app(
        db,
        clock,
        _pharmacies(now),
        profile: _viewerProfile,
      ),
    );
    await _settle(tester);
    await _openAgenda(tester);
    await _waitFor(
      tester,
      find.byKey(Key('appointment-card-$appointmentId')),
    );

    expect(find.text('Dentiste'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.byTooltip('Modifier le rendez-vous'), findsNothing);
    expect(find.byTooltip('Supprimer le rendez-vous'), findsNothing);

    await _unmount(tester);
  });

  test('updateAppointment keeps identity and cleans optional fields', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final clock = _FixedClock(DateTime(2026, 12, 16, 9));
    final pillbox = DriftPillboxRepository(db, clock);
    final memberId = await pillbox.addMember('Yassine');
    final id = await pillbox.addAppointment(
      memberId: memberId,
      title: 'Dentiste',
      scheduledAt: DateTime(2026, 12, 16, 14),
      location: 'Cabinet',
      notes: 'Note',
    );

    await pillbox.updateAppointment(
      id: id,
      memberId: memberId,
      title: '  Dentiste urgent  ',
      scheduledAt: DateTime(2026, 12, 18, 11),
      location: '   ',
      notes: '  Nouvelle note  ',
    );

    final rows = await db.select(db.appointments).get();
    expect(rows, hasLength(1));
    expect(rows.single.id, id);
    expect(rows.single.title, 'Dentiste urgent');
    expect(rows.single.location, isNull);
    expect(rows.single.notes, 'Nouvelle note');
    expect(rows.single.scheduledAt, DateTime(2026, 12, 18, 11));
  });

  for (final scale in [1.0, 1.3, 2.0]) {
    testWidgets('pharmacies and agenda lay out at 360x800, scale $scale',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(() => tester.binding.setSurfaceSize(null));
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final now = DateTime(2026, 12, 16, 9);
      final clock = _FixedClock(now);
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final pillbox = DriftPillboxRepository(db, clock);
      final memberId = await pillbox.addMember('Yassine');
      await pillbox.addAppointment(
        memberId: memberId,
        title: 'Cardiologue de contrôle',
        scheduledAt: DateTime(2026, 12, 16, 14),
        location: 'Clinique Atlas, 12 boulevard Mohammed V',
        notes: 'Apporter les ordonnances et la carte de mutuelle.',
      );

      await tester.pumpWidget(_app(db, clock, _pharmacies(now)));
      await _settle(tester);
      await _openPharmacies(tester);

      await tester.dragUntilVisible(
        find.byTooltip('Importer un fichier JSON'),
        find.byKey(const Key('pharmacy-list')),
        const Offset(0, -100),
      );
      await tester.pump(const Duration(milliseconds: 120));
      await tester.tap(find.byTooltip('Importer un fichier JSON'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Importer des pharmacies'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Annuler'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      await tester.drag(
        find.byKey(const Key('pharmacy-list')),
        const Offset(0, -700),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Agenda').last);
      await _waitFor(tester, find.byKey(const Key('agenda-list')));
      await _settle(tester);
      expect(tester.takeException(), isNull);

      await tester.drag(
        find.byKey(const Key('agenda-list')),
        const Offset(0, -500),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);

      await tester.tap(find.byType(FloatingActionButton));
      await _settleRoute(tester);
      expect(find.text('Nouveau rendez-vous'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.drag(
        find.byKey(const Key('appointment-editor-list')),
        const Offset(0, -700),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip('Annuler'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await _unmount(tester);
    });
  }
}
