import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dwabox/core/providers.dart';
import 'package:dwabox/features/settings/domain/app_settings.dart';
import 'package:dwabox/main.dart';

void main() {
  testWidgets('DwaBox renders home screen and opens add medication dialog',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appSettingsProvider.overrideWith(
            (ref) => Stream.value(const AppSettings(onboarded: true)),
          ),
        ],
        child: const DwaBoxApp(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('DwaBox — Pharmacie & Garde'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Ajouter un médicament'), findsOneWidget);
  });

  testWidgets('welcome screen shows the medical disclaimer', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appSettingsProvider.overrideWith(
            (ref) => Stream.value(const AppSettings()),
          ),
        ],
        child: const DwaBoxApp(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Commencer'), findsOneWidget);
    expect(find.textContaining('aucun conseil médical'), findsOneWidget);
    expect(find.text('DwaBox — Pharmacie & Garde'), findsNothing);
  });

  testWidgets('settings screen shows the medical disclaimer', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appSettingsProvider.overrideWith(
            (ref) => Stream.value(const AppSettings(onboarded: true)),
          ),
        ],
        child: const DwaBoxApp(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.byTooltip('Paramètres'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Paramètres'), findsOneWidget);
    expect(find.text('Avertissement médical'), findsOneWidget);
    expect(find.textContaining('outil d’organisation'), findsOneWidget);
  });
}
