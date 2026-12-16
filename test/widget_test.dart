import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dwabox/core/db/app_database.dart';
import 'package:dwabox/core/providers.dart';
import 'package:dwabox/features/auth/domain/auth_models.dart';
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

Widget _app({
  required bool onboarded,
  UserProfile? profile = _adminProfile,
  bool firebaseAvailable = true,
}) {
  final database = AppDatabase.forTesting(NativeDatabase.memory());
  return ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(database),
      firebaseBootstrapProvider.overrideWithValue(
        FirebaseBootstrap(available: firebaseAvailable),
      ),
      authRepositoryProvider.overrideWithValue(null),
      cloudSyncProvider.overrideWithValue(null),
      appSettingsProvider.overrideWith(
        (ref) => Stream.value(AppSettings(onboarded: onboarded)),
      ),
      authStateProvider.overrideWith((ref) => Stream.value(profile)),
    ],
    child: const DwaBoxApp(),
  );
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

/// Bounded scroll helper. The project deliberately avoids `pumpAndSettle`
/// because the Drift streams never settle.
Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  for (var i = 0; i < 40 && find.byType(ListView).evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  for (var i = 0; i < 24 && target.evaluate().isEmpty; i++) {
    final lists = find.byType(ListView);
    if (lists.evaluate().isEmpty) break;
    await tester.drag(lists.last, const Offset(0, -300));
    await tester.pump(const Duration(milliseconds: 60));
  }
  // Let scrollbar fades and other short-lived timers finish so the test
  // binding does not fail with pending timers.
  await tester.pump(const Duration(seconds: 2));
}

/// Disposes the widget tree inside the fake-async zone so Drift can finish
/// cancelling its stream queries before the test binding checks for timers.
Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 20));
}

void main() {
  testWidgets('DwaBox renders the dashboard for a signed-in administrator',
      (tester) async {
    await tester.pumpWidget(_app(onboarded: true));
    await _settle(tester);

    expect(find.text('Bonjour Yassine'), findsOneWidget);
    expect(find.text('Foyer de test'), findsWidgets);
    expect(find.text('Administrateur'), findsWidgets);

    await _scrollTo(tester, find.text('Prises du jour'));
    await _settle(tester);
    expect(find.text('Prises du jour'), findsOneWidget);

    await _unmount(tester);
  });

  testWidgets('administrator can open the add medication dialog',
      (tester) async {
    await tester.pumpWidget(_app(onboarded: true));
    await _settle(tester);

    await tester.tap(find.text('Inventaire').last);
    await _settle(tester);

    await tester.tap(find.byIcon(Icons.add));
    await _settle(tester);

    expect(find.text('Ajouter un médicament'), findsOneWidget);

    await _unmount(tester);
  });

  testWidgets('viewer role hides the add medication action', (tester) async {
    const viewer = UserProfile(
      uid: 'test-viewer',
      email: 'viewer@dwabox.test',
      displayName: 'Salma',
      householdId: 'household-test',
      householdName: 'Foyer de test',
      joinCode: 'ABC123',
      role: UserRole.viewer,
    );
    await tester.pumpWidget(_app(onboarded: true, profile: viewer));
    await _settle(tester);

    await tester.tap(find.text('Inventaire').last);
    await _settle(tester);

    await _scrollTo(tester, find.textContaining('sans le modifier'));
    await _settle(tester);
    expect(find.byIcon(Icons.add), findsNothing);
    expect(find.textContaining('sans le modifier'), findsOneWidget);

    await _unmount(tester);
  });

  testWidgets('signed-out visitors see the authentication screen',
      (tester) async {
    await tester.pumpWidget(_app(onboarded: true, profile: null));
    await _settle(tester);

    expect(find.text('Bon retour sur DwaBox'), findsOneWidget);
    expect(find.text('Se connecter'), findsOneWidget);
    expect(find.textContaining('aucun conseil médical'), findsOneWidget);

    await _unmount(tester);
  });

  testWidgets('platform without Firebase keeps the local dashboard',
      (tester) async {
    await tester.pumpWidget(
      _app(onboarded: true, profile: null, firebaseAvailable: false),
    );
    await _settle(tester);

    expect(find.text('Bonjour Utilisateur local'), findsOneWidget);
    expect(find.text('Bon retour sur DwaBox'), findsNothing);
    expect(find.text('Se connecter'), findsNothing);

    await _unmount(tester);
  });

  testWidgets('welcome screen shows the medical disclaimer', (tester) async {
    await tester.pumpWidget(_app(onboarded: false, profile: null));
    await _settle(tester);

    expect(find.text('Commencer'), findsOneWidget);
    expect(find.textContaining('aucun conseil médical'), findsOneWidget);
    expect(find.text('Bon retour sur DwaBox'), findsNothing);

    await _unmount(tester);
  });

  testWidgets('settings screen shows the medical disclaimer', (tester) async {
    await tester.pumpWidget(_app(onboarded: true));
    await _settle(tester);

    await tester.tap(find.byTooltip('Paramètres'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Paramètres'), findsOneWidget);
    await _scrollTo(tester, find.text('Avertissement médical'));
    await _settle(tester);
    expect(find.text('Avertissement médical'), findsOneWidget);
    expect(find.textContaining('outil d’organisation'), findsOneWidget);

    await _unmount(tester);
  });

  testWidgets('appointments tab and treatment dialog open', (tester) async {
    await tester.pumpWidget(_app(onboarded: true));
    await _settle(tester);

    await tester.tap(find.text('Agenda').last);
    await _settle(tester);
    expect(find.text('Aucun rendez-vous prévu'), findsOneWidget);
    expect(find.text('Rendez-vous'), findsWidgets);

    await tester.tap(find.text('Pilulier').last);
    await _settle(tester);
    expect(find.byTooltip('Prises oubliées'), findsOneWidget);

    await _unmount(tester);
  });
}
