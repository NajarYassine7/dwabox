import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dwabox/main.dart';

void main() {
  testWidgets('DwaBox renders home screen and opens add medication dialog',
      (WidgetTester tester) async {
    await tester.pumpWidget(const DwaBoxApp());

    // Vérifie que l'écran principal DwaBox s'affiche
    expect(find.text('DwaBox — Pharmacie & Garde'), findsOneWidget);
    expect(find.text('Paracétamol 500mg'), findsOneWidget);

    // Appuie sur le bouton "+" pour ouvrir la boîte d'ajout de médicament
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();

    expect(find.text('Ajouter un médicament'), findsOneWidget);
  });
}