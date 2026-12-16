import 'package:drift/drift.dart' hide isNull;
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

Widget _app(AppDatabase database) {
  return ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(database),
      firebaseBootstrapProvider.overrideWithValue(
        const FirebaseBootstrap(available: true),
      ),
      authRepositoryProvider.overrideWithValue(null),
      cloudSyncProvider.overrideWithValue(null),
      appSettingsProvider.overrideWith(
        (ref) => Stream.value(const AppSettings(onboarded: true)),
      ),
      authStateProvider.overrideWith((ref) => Stream.value(_adminProfile)),
    ],
    child: const DwaBoxApp(),
  );
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 120));
  await tester.pump(const Duration(milliseconds: 120));
}

Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 20));
}

/// The app shows the day's stock alerts once per day; close it so it does not
/// absorb the taps meant for the inventory tab.
Future<void> _dismissDailyAlerts(WidgetTester tester) async {
  for (var i = 0;
      i < 10 && find.text('Alertes du jour').evaluate().isEmpty;
      i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  if (find.text('Alertes du jour').evaluate().isEmpty) return;
  await tester.tap(find.text('OK'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _openInventory(WidgetTester tester) async {
  await tester.tap(find.text('Inventaire').last, warnIfMissed: false);
  for (var i = 0;
      i < 20 &&
          find.byKey(const Key('inventory-search')).evaluate().isEmpty;
      i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  await _settle(tester);
}

/// Scrolls the visible inventory list until [target] is built.
Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  for (var i = 0; i < 12 && target.evaluate().isEmpty; i++) {
    await tester.drag(find.byType(ListView).last, const Offset(0, -200));
    await tester.pump(const Duration(milliseconds: 60));
  }
  await _settle(tester);
}

void main() {
  testWidgets('populated inventory shows summaries, statuses and filters',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final today = DateTime.now();
    await db.into(db.medicines).insert(
          MedicinesCompanion.insert(
            name: 'Doliprane',
            quantity: const Value(2),
            expiryDate: Value(today.add(const Duration(days: 10))),
            lowStockThreshold: const Value(3),
          ),
        );
    await db.into(db.medicines).insert(
          MedicinesCompanion.insert(
            name: 'Amoxicilline',
            quantity: const Value(8),
            expiryDate: Value(today.subtract(const Duration(days: 5))),
          ),
        );
    await db.into(db.medicines).insert(
          MedicinesCompanion.insert(
            name: 'Vitamine D',
            quantity: const Value(0),
            expiryDate: Value(today.add(const Duration(days: 365))),
          ),
        );

    await tester.pumpWidget(_app(db));
    await _settle(tester);
    await _dismissDailyAlerts(tester);
    await _openInventory(tester);

    expect(find.text('1 périmé'), findsOneWidget);
    expect(find.text('1 bientôt périmé'), findsOneWidget);
    expect(find.text('1 en rupture'), findsOneWidget);
    expect(find.text('1 stock faible'), findsOneWidget);

    await tester.tap(find.text('Périmés'));
    await _settle(tester);
    await _scrollTo(tester, find.text('Amoxicilline'));
    expect(find.text('Amoxicilline'), findsOneWidget);
    expect(find.text('Doliprane'), findsNothing);
    expect(find.text('Vitamine D'), findsNothing);

    await tester.drag(find.byType(ListView).last, const Offset(0, 900));
    await _settle(tester);
    await tester.tap(find.text('Tous'));
    await _settle(tester);

    await _scrollTo(tester, find.text('Doliprane'));
    expect(find.text('Doliprane'), findsOneWidget);
    expect(find.text('Bientôt'), findsOneWidget);
    expect(find.text('Stock faible'), findsOneWidget);
    await _scrollTo(tester, find.text('Vitamine D'));
    expect(find.text('Vitamine D'), findsOneWidget);
    expect(find.text('Rupture'), findsOneWidget);
    expect(find.text('Périmé'), findsOneWidget);

    await _unmount(tester);
  });

  testWidgets('medicine editor creates a medicine', (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await tester.pumpWidget(_app(db));
    await _settle(tester);
    await _openInventory(tester);

    await tester.tap(find.byIcon(Icons.add));
    await _settle(tester);

    expect(find.text('Ajouter un médicament'), findsOneWidget);
    expect(find.text('Nom du médicament *'), findsOneWidget);
    expect(find.text('Catégorie (facultatif)'), findsOneWidget);
    expect(find.text('Quantité'), findsOneWidget);
    expect(find.text('Seuil faible'), findsOneWidget);
    expect(find.text('Date de péremption'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nom du médicament *'),
      'Ibuprofène',
    );
    await tester.tap(find.text('Enregistrer'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));

    expect(find.text('Nom du médicament *'), findsNothing);
    await _scrollTo(tester, find.text('Ibuprofène'));
    expect(find.text('Ibuprofène'), findsOneWidget);

    final rows = await db.select(db.medicines).get();
    expect(rows, hasLength(1));
    expect(rows.single.name, 'Ibuprofène');

    await _unmount(tester);
  });

  testWidgets('medicine editor prepopulates and updates an existing medicine',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final expiry = DateTime(2030, 6, 15);
    await db.into(db.medicines).insert(
          MedicinesCompanion.insert(
            name: 'Doliprane',
            quantity: const Value(7),
            expiryDate: Value(expiry),
            lowStockThreshold: const Value(2),
          ),
        );

    await tester.pumpWidget(_app(db));
    await _settle(tester);
    await _openInventory(tester);
    await _scrollTo(tester, find.text('Doliprane'));

    await tester.tap(find.text('Doliprane'));
    await _settle(tester);

    expect(find.text('Modifier le médicament'), findsOneWidget);
    expect(find.text('Expiration : 15/06/2030'), findsOneWidget);
    final fields = tester
        .widgetList<EditableText>(find.byType(EditableText))
        .map((field) => field.controller.text)
        .toList();
    expect(fields, containsAll(<String>['Doliprane', '7', '2']));

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nom du médicament *'),
      'Doliprane 1000',
    );
    await tester.tap(find.text('Enregistrer'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));

    final rows = await db.select(db.medicines).get();
    expect(rows.single.name, 'Doliprane 1000');
    expect(rows.single.quantity, 7);
    expect(rows.single.lowStockThreshold, 2);

    await _unmount(tester);
  });

  for (final scale in [1.0, 1.3, 2.0]) {
    testWidgets('inventory and editor lay out at 360x800, scale $scale',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(() => tester.binding.setSurfaceSize(null));
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      await db.into(db.medicines).insert(
            MedicinesCompanion.insert(
              name: 'Doliprane comprimés 1000 mg boîte de 8',
              quantity: const Value(2),
              expiryDate:
                  Value(DateTime.now().add(const Duration(days: 10))),
              lowStockThreshold: const Value(3),
            ),
          );

      await tester.pumpWidget(_app(db));
      await _settle(tester);
      await _dismissDailyAlerts(tester);
      await _openInventory(tester);
      expect(tester.takeException(), isNull);

      await _scrollTo(
        tester,
        find.text('Doliprane comprimés 1000 mg boîte de 8'),
      );
      expect(
        find.text('Doliprane comprimés 1000 mg boîte de 8'),
        findsOneWidget,
      );
      await tester.ensureVisible(
        find.text('Doliprane comprimés 1000 mg boîte de 8'),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text('Doliprane comprimés 1000 mg boîte de 8'));
      await _settle(tester);
      expect(find.text('Modifier le médicament'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.drag(find.byType(ListView).last, const Offset(0, -600));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);

      await _unmount(tester);
    });
  }
}
