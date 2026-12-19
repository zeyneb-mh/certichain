// Tests de l'écran d'accueil et de la connexion par espace.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:certichain/screens/login_screen.dart';

Widget _app() => MaterialApp(home: LoginScreen(onLoggedIn: () {}));

/// Écran de test de 900 x 1600 points : la police des tests Flutter est beaucoup
/// plus large que celle de l'iPhone, un écran de téléphone ferait déborder les titres.
void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1800, 3200);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets("l'accueil affiche les 4 espaces", (tester) async {
    _phone(tester);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    expect(find.text('Choisissez votre espace'), findsOneWidget);
    for (final espace in ['Ministère', 'Institut', 'Étudiant', 'Entreprise']) {
      expect(find.text(espace), findsOneWidget, reason: 'carte $espace');
    }
  });

  testWidgets("toucher une carte ouvre le formulaire de cet espace", (tester) async {
    _phone(tester);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Entreprise'));
    await tester.pumpAndSettle();

    expect(find.text('Espace Entreprise'), findsOneWidget);
    expect(find.text('Se connecter'), findsOneWidget);
    expect(find.text('Se souvenir de moi'), findsOneWidget);
  });

  testWidgets("se connecter sans e-mail ni mot de passe affiche un message", (tester) async {
    _phone(tester);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Étudiant'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Se connecter'));
    await tester.pumpAndSettle();

    expect(find.text('Champs manquants'), findsOneWidget);
    await tester.tap(find.text('Compris'));
    await tester.pumpAndSettle();
    expect(find.text('Champs manquants'), findsNothing);
  });
}
