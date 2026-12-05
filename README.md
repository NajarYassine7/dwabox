# DwaBox — Armoire à pharmacie familiale & garde

Application Flutter **hors ligne, Android d'abord**, pour gérer les médicaments
d'une famille, les rappels de pilulier et les pharmacies de garde.

> **Avertissement médical** : DwaBox est un outil d'organisation. Il ne fournit
> aucun conseil médical, posologique ou diagnostique. En cas de doute ou
> d'urgence, contactez un professionnel de santé ou les secours.

## Fonctionnalités

- Inventaire des médicaments : ajout, recherche, filtres par statut, quantités,
  suppression par glissement, alertes de stock bas.
- Péremption : calcul par jour calendaire, seuil « expire bientôt » configurable,
  couleurs et libellés en français.
- Pilulier : membres de la famille, prises du jour, validation d'une prise avec
  décrément du stock dans une transaction, annulation avec restauration.
- Pharmacies de garde : annuaire local, recherche par quartier, données
  d'exemple marquées **EXEMPLE**, import JSON.
- Données 100 % locales (SQLite via Drift), aucune connexion réseau, aucun compte.
- Premier lancement : écran de bienvenue, avertissement médical et réglages
  persistés (seuil de péremption, rappel de l'avertissement).

## Stack

- Flutter 3.47 / Dart 3.13
- Riverpod 3 pour l'état
- Drift + SQLite pour la persistance
- `intl` / `flutter_localizations` pour le français

## Démarrage

Toutes les commandes se lancent depuis le dossier `dwabox/`.

```bash
flutter pub get
flutter analyze
flutter test
```

### Android

L'application cible Android en priorité. Le NDK `28.2.13676358` est requis par
les dépendances natives (SQLite). S'il manque :

```bash
android --sdk="%LOCALAPPDATA%\\Sdk" sdk install "ndk;28.2.13676358"
```

Puis, avec un appareil ou un émulateur connecté :

```bash
flutter devices
flutter run -d <device-id>
```

Pour vérifier la compilation Android sans appareil :

```bash
flutter build apk --debug
```

Le premier build installe les composants SDK requis (NDK, CMake, platforms
35/36) et peut prendre plusieurs minutes.

### Web (développement)

Le web sert uniquement au développement rapide. La base SQLite utilise
`web/sqlite3.wasm` et `web/drift_worker.js` ; ces deux fichiers doivent rester
dans le dépôt.

```bash
flutter run -d edge
```

Edge est le navigateur recommandé pour le débogage sur cette machine. Si Chrome
reste bloqué sur `Waiting for connection from debug service`, le service de
débogage DWDS/Chrome ne répond pas. L'application elle-même fonctionne ; utilisez
Edge, ou le mode release :

```bash
flutter run -d chrome --release
```

ou servez une build release :

```bash
flutter build web --release
flutter run -d web-server --release --web-hostname=127.0.0.1 --web-port=8080
```

### Windows

Le support Windows n'est pas configuré sur cette machine (Visual Studio absent).

## Qualité

```bash
flutter analyze
flutter test
```

Les tests couvrent les règles de péremption, les horaires de pilulier, les
transactions de stock (idempotence et annulation) et le rendu de l'écran
d'accueil.

## Données et confidentialité

- Les données sont stockées dans une base SQLite locale.
- Aucune donnée n'est envoyée sur Internet.
- Les pharmacies fournies sont fictives et marquées **EXEMPLE**. Ne les utilisez
  jamais pour appeler un vrai service de garde.
- L'import JSON de pharmacies est prévu pour un fichier local vérifié par
  l'utilisateur.

## Structure

```text
lib/
  core/                 # base Drift, horloge, providers Riverpod
  features/
    inventory/          # médicaments, péremption, filtres
    pillbox/            # membres, horaires, prises
    pharmacies/         # annuaire de garde, import JSON
    settings/           # préférences persistées
  main.dart             # coquille de l'application, 3 onglets
assets/data/            # jeu de données pharmacies fictives
web/                    # assets SQLite pour le web
test/                   # tests unitaires et widget
```

## Code généré

Le fichier `lib/core/db/app_database.g.dart` est versionné pour que le projet
compile sans codegen. Après une modification du schéma Drift :

```bash
dart run build_runner build
```
