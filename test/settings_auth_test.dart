import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dwabox/core/db/app_database.dart';
import 'package:dwabox/core/providers.dart';
import 'package:dwabox/features/auth/domain/auth_models.dart';
import 'package:dwabox/features/auth/domain/auth_repository.dart';
import 'package:dwabox/features/inventory/domain/inventory_models.dart';
import 'package:dwabox/features/pillbox/domain/pillbox_models.dart';
import 'package:dwabox/features/settings/domain/app_settings.dart';
import 'package:dwabox/features/settings/domain/settings_repository.dart';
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

const _members = [
  HouseholdMember(
    uid: 'test-admin',
    displayName: 'Yassine',
    email: 'admin@dwabox.test',
    role: UserRole.admin,
  ),
  HouseholdMember(
    uid: 'test-member',
    displayName: 'Nadia',
    email: 'nadia@dwabox.test',
    role: UserRole.member,
    joinedAt: null,
  ),
];

class _FakeAuthRepository implements AuthRepository {
  UserProfile? profile = _adminProfile;
  final List<HouseholdMember> members = _members;
  final List<String> signInEmails = [];
  final List<String> resetEmails = [];
  final List<({String memberUid, UserRole role})> roleChanges = [];
  int signOutCalls = 0;
  int registerCalls = 0;
  String? lastJoinCode;
  String? lastName;
  AuthFailure? signInFailure;
  AuthFailure? resetFailure;

  @override
  Stream<UserProfile?> authStateChanges() => Stream.value(profile);

  @override
  Future<UserProfile> signIn({
    required String email,
    required String password,
  }) async {
    signInEmails.add(email);
    if (signInFailure != null) throw signInFailure!;
    return profile ?? _adminProfile;
  }

  @override
  Future<UserProfile> register({
    required String email,
    required String password,
    required String displayName,
    String? joinCode,
  }) async {
    registerCalls++;
    lastJoinCode = joinCode;
    lastName = displayName;
    return _adminProfile.copyWith(displayName: displayName);
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    if (resetFailure != null) throw resetFailure!;
    resetEmails.add(email);
  }

  @override
  Future<UserProfile?> refreshProfile() async => profile;

  @override
  Future<void> joinHousehold(String joinCode) async {}

  @override
  Stream<List<HouseholdMember>> watchMembers(String householdId) =>
      Stream.value(members);

  @override
  Future<void> updateMemberRole({
    required String householdId,
    required String memberUid,
    required UserRole role,
  }) async {
    roleChanges.add((memberUid: memberUid, role: role));
  }

  @override
  Future<void> leaveHousehold() async {}
}

class _FakeSettingsRepository implements SettingsRepository {
  _FakeSettingsRepository(this._settings);

  AppSettings _settings;
  final List<AppSettings> saves = [];

  @override
  Stream<AppSettings> watch() => Stream.value(_settings);

  @override
  Future<AppSettings> load() async => _settings;

  @override
  Future<void> save(AppSettings settings) async {
    saves.add(settings);
    _settings = settings;
  }

  @override
  Future<void> setOnboarded(bool value) async {
    _settings = _settings.copyWith(onboarded: value);
  }
}

Widget _app(
  AppDatabase db, {
  _FakeSettingsRepository? settings,
  _FakeAuthRepository? auth,
  UserProfile? profile = _adminProfile,
  bool firebaseAvailable = true,
  Object? authError,
  List<MissedDoseEntry>? missed,
}) {
  final settingsRepository = settings ??
      _FakeSettingsRepository(const AppSettings(onboarded: true));
  return ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(db),
      cloudSyncProvider.overrideWithValue(null),
      firebaseBootstrapProvider.overrideWithValue(
        FirebaseBootstrap(available: firebaseAvailable),
      ),
      authRepositoryProvider.overrideWithValue(auth),
      settingsRepositoryProvider.overrideWithValue(settingsRepository),
      authStateProvider.overrideWith(
        (ref) => authError != null
            ? Stream<UserProfile?>.error(authError)
            : Stream.value(profile),
      ),
      if (missed != null)
        missedDosesProvider.overrideWith((ref) async => missed),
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

/// Bounded scroll helper: Drift streams never settle, so `pumpAndSettle` is
/// deliberately avoided across the suite.
Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  for (var i = 0; i < 30 && target.evaluate().isEmpty; i++) {
    final lists = find.byType(ListView);
    if (lists.evaluate().isEmpty) break;
    await tester.drag(lists.last, const Offset(0, -300));
    await tester.pump(const Duration(milliseconds: 60));
  }
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _openSettings(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Paramètres'));
  await _settleRoute(tester);
  await _waitFor(tester, find.text('Paramètres'));
}

/// Opens a popup menu and lets its entrance animation finish before tapping
/// an item; the first pump only builds the overlay route.
Future<void> _openPopup(WidgetTester tester, Finder trigger) async {
  await tester.tap(trigger);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
}

AppDatabase _newDatabase() {
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  addTearDown(db.close);
  return db;
}

/// Runs a widget test and always unmounts the tree, so a failed expectation
/// cannot leave Drift stream subscriptions alive and stall the test binding.
void _widgetTest(
  String description,
  Future<void> Function(WidgetTester) body, {
  Timeout timeout = const Timeout(Duration(seconds: 60)),
}) {
  testWidgets(
    description,
    (tester) async {
      try {
        await body(tester);
      } finally {
        await _unmount(tester);
      }
    },
    timeout: timeout,
  );
}

void main() {
  _widgetTest('settings groups account, household and preferences',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final db = _newDatabase();
    final auth = _FakeAuthRepository();
    final settings = _FakeSettingsRepository(
      const AppSettings(onboarded: true, expirySoonDays: 30),
    );

    await tester.pumpWidget(_app(db, auth: auth, settings: settings));
    await _settle(tester);
    await _openSettings(tester);

    expect(find.text('Paramètres'), findsOneWidget);
    expect(find.text('Yassine'), findsOneWidget);
    expect(find.text('admin@dwabox.test'), findsOneWidget);
    expect(find.text('Foyer de test'), findsWidgets);
    expect(find.text('ABC123'), findsOneWidget);
    expect(find.text('2 comptes'), findsOneWidget);
    expect(find.text('Alertes'), findsOneWidget);
    expect(find.text('Synchronisation'), findsOneWidget);

    await tester.tap(find.text('30 jours avant'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('14 jours avant').last);
    await _settle(tester);

    expect(settings.saves, hasLength(1));
    expect(settings.saves.single.expirySoonDays, 14);
    expect(find.text('Réglage enregistré.'), findsOneWidget);

    await _scrollTo(tester, find.text('Avertissement médical'));
    expect(find.text('Avertissement médical'), findsOneWidget);
    expect(find.textContaining('outil d’organisation'), findsOneWidget);
    await _scrollTo(tester, find.text('Pharmacies de garde'));
    expect(find.text('Pharmacies de garde'), findsOneWidget);

    await _unmount(tester);
  });

  _widgetTest('viewer settings are read-only and hide the join code',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final db = _newDatabase();

    await tester.pumpWidget(
      _app(db, profile: _viewerProfile, auth: _FakeAuthRepository()),
    );
    await _settle(tester);
    await _openSettings(tester);

    expect(find.text('Salma'), findsOneWidget);
    expect(find.text('ABC123'), findsNothing);
    expect(
      find.textContaining('Seul l’administrateur du foyer peut inviter'),
      findsOneWidget,
    );
    expect(find.text('Gérer'), findsNothing);

    await _scrollTo(tester, find.text('Alerte avant expiration'));
    expect(
      find.text('Seul l’administrateur peut modifier ce réglage.'),
      findsOneWidget,
    );
    final dropdown = tester.widget<DropdownButtonFormField<int>>(
      find.byType(DropdownButtonFormField<int>),
    );
    expect(dropdown.onChanged, isNull);

    await _unmount(tester);
  });

  _widgetTest('administrator changes a member role from the users screen',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final db = _newDatabase();
    final auth = _FakeAuthRepository();

    await tester.pumpWidget(_app(db, auth: auth));
    await _settle(tester);
    await _openSettings(tester);
    await tester.tap(find.text('Gérer'));
    await _settleRoute(tester);
    await _waitFor(tester, find.text('Comptes (2)'));

    expect(find.text('Utilisateurs'), findsOneWidget);
    expect(find.text('ABC123'), findsOneWidget);
    expect(find.text('Rôles et droits'), findsOneWidget);
    expect(find.text('Nadia'), findsOneWidget);
    expect(find.text('Yassine (vous)'), findsOneWidget);

    await _openPopup(tester, find.byTooltip('Modifier les droits').at(1));
    await tester.tap(find.text('Lecteur').last);
    await _settle(tester);

    expect(auth.roleChanges, hasLength(1));
    expect(auth.roleChanges.single.memberUid, 'test-member');
    expect(auth.roleChanges.single.role, UserRole.viewer);
    expect(find.text('Nadia est maintenant Lecteur.'), findsOneWidget);

    await _unmount(tester);
  });

  _widgetTest('changing your own admin role asks for confirmation',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final db = _newDatabase();
    final auth = _FakeAuthRepository();

    await tester.pumpWidget(_app(db, auth: auth));
    await _settle(tester);
    await _openSettings(tester);
    await tester.tap(find.text('Gérer'));
    await _settleRoute(tester);
    await _waitFor(tester, find.text('Comptes (2)'));

    await _openPopup(tester, find.byTooltip('Modifier les droits').at(0));
    await tester.tap(find.text('Membre').last);
    await _settle(tester);
    expect(find.text('Changer votre propre rôle ?'), findsOneWidget);
    await tester.tap(find.text('Annuler'));
    await _settle(tester);
    expect(auth.roleChanges, isEmpty);

    await _openPopup(tester, find.byTooltip('Modifier les droits').at(0));
    await tester.tap(find.text('Membre').last);
    await _settle(tester);
    await tester.tap(find.text('Changer mon rôle'));
    await _settle(tester);

    expect(auth.roleChanges, hasLength(1));
    expect(auth.roleChanges.single.role, UserRole.member);

    await _unmount(tester);
  });

  _widgetTest('logout from settings is confirmed before signing out',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final db = _newDatabase();
    final auth = _FakeAuthRepository();

    await tester.pumpWidget(_app(db, auth: auth));
    await _settle(tester);
    await _openSettings(tester);

    await _scrollTo(tester, find.text('Se déconnecter'));
    await tester.tap(find.text('Se déconnecter'));
    await _settle(tester);
    expect(find.text('Se déconnecter ?'), findsOneWidget);
    await tester.tap(find.text('Annuler'));
    await _settle(tester);
    expect(auth.signOutCalls, 0);

    await tester.tap(find.text('Se déconnecter'));
    await _settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Se déconnecter'));
    await _settle(tester);
    expect(auth.signOutCalls, 1);

    await _unmount(tester);
  });

  _widgetTest('sign-in validates fields, toggles password and sends reset',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final db = _newDatabase();
    final auth = _FakeAuthRepository();

    await tester.pumpWidget(
      _app(db, auth: auth, profile: null),
    );
    await _settle(tester);
    expect(find.text('Bon retour sur DwaBox'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Se connecter'));
    await _settle(tester);
    expect(find.text('Indiquez votre adresse e-mail.'), findsOneWidget);
    expect(find.text('Indiquez un mot de passe.'), findsOneWidget);
    expect(auth.signInEmails, isEmpty);

    await tester.enterText(find.byType(TextFormField).at(0), 'invalide');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
    await tester.tap(find.widgetWithText(FilledButton, 'Se connecter'));
    await _settle(tester);
    expect(find.text('Adresse e-mail invalide.'), findsOneWidget);
    expect(auth.signInEmails, isEmpty);

    await tester.tap(find.byTooltip('Afficher le mot de passe'));
    await _settle(tester);
    expect(find.byTooltip('Masquer le mot de passe'), findsOneWidget);

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'admin@dwabox.test',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Se connecter'));
    await _settle(tester);
    expect(auth.signInEmails, ['admin@dwabox.test']);

    await tester.tap(find.text('Mot de passe oublié ?'));
    await _settle(tester);
    expect(find.text('Mot de passe oublié'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).last, 'pas-un-email');
    await tester.tap(find.widgetWithText(FilledButton, 'Envoyer'));
    await _settle(tester);
    expect(find.text('Adresse e-mail invalide.'), findsOneWidget);
    expect(auth.resetEmails, isEmpty);

    await tester.enterText(
      find.byType(TextFormField).last,
      'recours@dwabox.test',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Envoyer'));
    await _settle(tester);
    expect(auth.resetEmails, ['recours@dwabox.test']);
    expect(
      find.text('E-mail de réinitialisation envoyé. Vérifiez votre boîte.'),
      findsOneWidget,
    );

    await _unmount(tester);
  });

  _widgetTest('registration validates the name, join code and reports failures',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final db = _newDatabase();
    final auth = _FakeAuthRepository();

    await tester.pumpWidget(_app(db, auth: auth, profile: null));
    await _settle(tester);

    await tester.tap(find.text('Inscription'));
    await _settle(tester);
    expect(find.text('Créer votre foyer'), findsOneWidget);
    expect(find.text('Nom affiché'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Créer mon compte'));
    await _settle(tester);
    expect(find.text('Indiquez votre nom.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'Nadia');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'nadia@dwabox.test',
    );
    await tester.enterText(find.byType(TextFormField).at(2), 'secret123');
    await tester.tap(find.text('Rejoindre un foyer existant'));
    await _settle(tester);
    await tester.enterText(find.byType(TextFormField).at(3), 'AB');
    await tester.tap(find.widgetWithText(FilledButton, 'Créer mon compte'));
    await _settle(tester);
    expect(find.text('Saisissez le code du foyer.'), findsOneWidget);
    expect(auth.registerCalls, 0);

    await tester.enterText(find.byType(TextFormField).at(3), 'ABC123');
    await tester.tap(find.widgetWithText(FilledButton, 'Créer mon compte'));
    await _settle(tester);
    expect(auth.registerCalls, 1);
    expect(auth.lastJoinCode, 'ABC123');
    expect(auth.lastName, 'Nadia');

    auth.signInFailure = const AuthFailure('Identifiants incorrects.');
    await tester.tap(find.text('Connexion'));
    await _settle(tester);
    await tester.enterText(find.byType(TextFormField).at(0), 'nadia@dwabox.test');
    await tester.enterText(find.byType(TextFormField).at(1), 'mauvais');
    await tester.tap(find.widgetWithText(FilledButton, 'Se connecter'));
    await _settle(tester);
    expect(find.text('Identifiants incorrects.'), findsOneWidget);

    await _unmount(tester);
  });

  _widgetTest('authentication errors keep retry and disconnect actions',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final db = _newDatabase();

    await tester.pumpWidget(
      _app(
        db,
        profile: null,
        authError: const AuthFailure('Réseau indisponible.'),
      ),
    );
    await _settle(tester);

    expect(find.text('Connexion au foyer impossible'), findsOneWidget);
    expect(find.textContaining('Réseau indisponible.'), findsOneWidget);
    expect(find.text('Réessayer'), findsOneWidget);
    expect(find.text('Se déconnecter'), findsOneWidget);

    await _unmount(tester);
  });

  _widgetTest('missed doses history summarises the last 14 days',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final db = _newDatabase();
    final auth = _FakeAuthRepository();

    final member = FamilyMember(
      id: 1,
      name: 'Yassine',
      colorValue: null,
      createdAt: DateTime(2026, 1, 1),
    );
    Medicine medicine(int id, String name) => Medicine(
          id: id,
          name: name,
          categoryId: null,
          categoryName: null,
          quantity: 8,
          expiryDate: null,
          lowStockThreshold: 2,
          createdAt: DateTime(2026, 1, 1),
          updatedAt: DateTime(2026, 1, 1),
        );
    final day = DateTime(2026, 12, 15);
    final entries = [
      MissedDoseEntry(
        date: day,
        member: member,
        medicine: medicine(1, 'Doliprane'),
        planned: 3,
        taken: 0,
      ),
      MissedDoseEntry(
        date: day,
        member: member,
        medicine: medicine(2, 'Amoxicilline'),
        planned: 2,
        taken: 1,
      ),
    ];

    await tester.pumpWidget(
      _app(db, auth: auth, missed: entries),
    );
    await _settle(tester);

    await tester.tap(find.text('Pilulier').last);
    await _settle(tester);
    await tester.tap(find.byTooltip('Prises oubliées'));
    await _settleRoute(tester);
    await _waitFor(tester, find.text('4 prises non enregistrées'));

    expect(find.text('4 prises non enregistrées'), findsOneWidget);
    expect(find.textContaining('1 partielle(s)'), findsOneWidget);
    expect(find.text('Doliprane'), findsOneWidget);
    expect(find.text('Amoxicilline'), findsOneWidget);
    expect(find.text('Non prise (0/3)'), findsOneWidget);
    expect(find.text('Partielle 1/2'), findsOneWidget);
    expect(find.text('Yassine • 3 prises prévues'), findsOneWidget);

    await _unmount(tester);
  });

  _widgetTest('missed doses history shows a calm empty state', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final db = _newDatabase();

    await tester.pumpWidget(
      _app(db, auth: _FakeAuthRepository(), missed: const []),
    );
    await _settle(tester);
    await tester.tap(find.text('Pilulier').last);
    await _settle(tester);
    await tester.tap(find.byTooltip('Prises oubliées'));
    await _settleRoute(tester);
    await _waitFor(tester, find.text('Aucune prise oubliée'));

    expect(find.text('Aucune prise oubliée'), findsOneWidget);

    await _unmount(tester);
  });

  for (final scale in [1.0, 1.6, 2.0]) {
    _widgetTest('settings and auth lay out at 320x640, scale $scale',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(() => tester.binding.setSurfaceSize(null));
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final db = _newDatabase();

      await tester.pumpWidget(
        _app(db, auth: _FakeAuthRepository()),
      );
      await _settle(tester);
      await _openSettings(tester);
      expect(find.text('Paramètres'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Gérer'));
      await _settleRoute(tester);
      await _waitFor(tester, find.text('Comptes (2)'));
      expect(find.text('Utilisateurs'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.drag(find.byType(ListView).last, const Offset(0, -400));
      await tester.pump(const Duration(milliseconds: 120));
      expect(tester.takeException(), isNull);
      await tester.tap(find.byType(BackButton));
      await _settleRoute(tester);

      await tester.drag(find.byType(ListView).last, const Offset(0, -500));
      await tester.pump(const Duration(milliseconds: 120));
      expect(tester.takeException(), isNull);

      await _scrollTo(tester, find.text('Avertissement médical'));
      expect(find.text('Avertissement médical'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await _unmount(tester);

      await tester.pumpWidget(
        _app(db, auth: _FakeAuthRepository(), profile: null),
      );
      await _settle(tester);
      expect(find.text('Bon retour sur DwaBox'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(find.text('Inscription'));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.tap(find.text('Inscription'));
      await _settle(tester);
      expect(find.text('Créer votre foyer'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await _unmount(tester);
    });
  }
}
