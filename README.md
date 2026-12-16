# DwaBox — Armoire à pharmacie familiale & garde

Application Flutter **Android d'abord**, pensée pour rester utilisable **hors
ligne**, qui gère les médicaments d'une famille, les rappels de pilulier et les
pharmacies de garde. Un compte Firebase permet de partager l'armoire et le
pilulier entre les membres d'un même foyer, avec des rôles.

> **Avertissement médical** : DwaBox est un outil d'organisation. Il ne fournit
> aucun conseil médical, posologique ou diagnostique. En cas de doute ou
> d'urgence, contactez un professionnel de santé ou les secours.

## Fonctionnalités

- **Compte et foyer** : inscription, connexion, déconnexion, mot de passe
  oublié, session conservée entre deux lancements. Chaque compte appartient à un
  foyer partagé, rejoignable avec un code à 6 caractères.
- **Rôles** : `Administrateur`, `Membre`, `Lecteur`. Les droits sont appliqués
  dans l'interface, dans le cache local et dans `firestore.rules`.
- **Inventaire** : ajout, modification, recherche, filtres par statut,
  quantités, suppression par glissement, alertes de stock bas.
- **Péremption** : calcul par jour calendaire, seuil « expire bientôt »
  configurable, pastilles de statut en français.
- **Pilulier** : membres de la famille, prises du jour, validation d'une prise
  avec décrément du stock dans une transaction, annulation avec restauration.
- **Pharmacies** : 3 384 pharmacies réelles de 14 villes marocaines issues
  d'**OpenStreetMap** (© contributeurs OpenStreetMap, licence ODbL), filtre par
  ville, recherche par nom ou quartier, bouton « Voir sur la carte » (position
  GPS) et « Appeler » quand le numéro est connu, import / export JSON. Aucune
  source officielle ouverte ne publie les gardes du jour au Maroc : l'onglet
  renvoie vers des listes externes (med.ma, Telecontact) à confirmer par
  téléphone.
- **Photo** du médicament (appareil photo ou galerie). Une copie compressée
  (~100 Ko) est partagée avec le foyer via Firestore
  (`medicines/{id}__photo`), sans Firebase Storage (payant).
- **Gardes du jour** : l'administrateur vérifie la garde puis touche « De
  garde » sur la pharmacie (aujourd'hui, cette nuit, 7 jours ou dates au
  choix). Tout le foyer voit le badge et la pharmacie passe en tête de liste.
- **Synchronisation** : miroir du cache SQLite vers Cloud Firestore, reprise
  hors ligne et fusion additive au retour du réseau.
- **Tableau de bord** Material 3 : statistiques du foyer, progression des prises
  du jour et médicaments à surveiller.
- **Traitements** : nombre de prises par jour (1 à 6, horaires réglables),
  durée du traitement facultative, rappel « prise 2/3 » et « jour 3/7 », message
  des prises restantes après chaque validation, suppression proposée quand le
  traitement est terminé. Les cases du pilulier repartent à zéro chaque jour,
  même si l'application reste ouverte après minuit.
- **Prises oubliées** : historique des 14 derniers jours (non prise ou
  partielle), bouton « Historique » du pilulier.
- **Alertes** : à l'ouverture (une fois par jour) et sur l'accueil, chaque
  alerte nomme le médicament : périmé, expire bientôt, stock faible ou épuisé.
- **Catégories** : choix dans la liste ou « Autre » pour en créer une, qui
  devient une option pour les médicaments suivants.
- **Utilisateurs** (administrateur) : page dédiée pour le code du foyer et les
  rôles. Chaque compte du foyer apparaît directement dans le choix de la
  personne lors de l'ajout d'un rappel ou d'un rendez-vous.
- **Rendez-vous** : onglet RDV, rendez-vous par membre (objet, lieu, date,
  notes), prochain rendez-vous affiché sur l'accueil.

## Rôles et matrice des droits

| Action | Administrateur | Membre | Lecteur |
| --- | --- | --- | --- |
| Consulter le foyer (inventaire, pilulier, réglages) | Oui | Oui | Oui |
| Enregistrer / annuler une prise | Oui | Oui | Non |
| Ajouter / modifier / supprimer un médicament | Oui | Non | Non |
| Gérer les membres de la famille et les rappels | Oui | Non | Non |
| Modifier les réglages partagés | Oui | Non | Non |
| Gérer les rôles et le code du foyer | Oui | Non | Non |

Un nouveau compte crée son propre foyer et en devient administrateur. Une
personne qui rejoint un foyer avec un code arrive en **Lecteur** ; un
administrateur peut ensuite élever son rôle.

## Stack

- Flutter 3.47 / Dart 3.13
- Riverpod 3 pour l'état
- Drift + SQLite pour le cache local (source de vérité hors ligne)
- Firebase Authentication (e-mail / mot de passe) et Cloud Firestore
- `intl` / `flutter_localizations` pour le français
- Thème Material 3 teal/émeraude (`lib/core/theme/app_theme.dart`)

## Démarrage

Toutes les commandes se lancent depuis le dossier `dwabox/`.

```bash
flutter pub get
flutter analyze
flutter test
```

### Android

L'application cible Android en priorité. `google-services.json` n'est pas
nécessaire pour compiler : le plugin Google Services n'est appliqué que si le
fichier est présent. Le NDK `28.2.13676358` est requis par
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
35/36) et peut prendre plusieurs minutes. Le manifeste déclare la permission
`INTERNET`, nécessaire à Firebase ; le reste de l'application fonctionne sans
réseau grâce au cache Drift.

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

Le SDK JavaScript Firebase est chargé automatiquement par FlutterFire sur le
web ; aucune balise `<script>` supplémentaire n'est nécessaire.

### Windows

Le support Windows n'est pas configuré sur cette machine (Visual Studio absent).
Sans configuration FlutterFire, `main()` ignore l'échec d'initialisation et
l'application démarre en mode local.

## Firebase et Firestore

Projet Firebase : `dwabox-39476`. La configuration cliente est versionnée dans
`lib/firebase_options.dart`. En revanche, `android/app/google-services.json`
contient la configuration propre au projet et reste **ignoré par Git** ; pour
régénérer les fichiers locaux :

```bash
flutterfire configure --project=dwabox-39476
```

Le fournisseur **E-mail / mot de passe** est activé par la configuration
« Auth as code » de `firebase.json` :

```bash
firebase use dwabox-39476
firebase deploy --only auth
firebase deploy --only firestore:rules,firestore:indexes
```

### Modèle de données Firestore

```text
users/{uid}                       profil privé + householdId
households/{hid}                  nom du foyer, code d'invitation, createdBy
households/{hid}/members/{uid}    rôle faisant autorité (admin/member/viewer)
households/{hid}/medicines/{id}   armoire partagée
households/{hid}/familyMembers/{id}
households/{hid}/schedules/{id}
households/{hid}/doseLogs/{id}    id déterministe = scheduleRemoteId-date
households/{hid}/schedules/{id}   aussi les rendez-vous (kind = appointment)
households/{hid}/settings/guards  pharmacies marquées de garde par l'admin
households/{hid}/settings/app     préférences partagées
householdCodes/{code}             code -> householdId (lecture connectée)
```

Les règles `firestore.rules` limitent chaque écriture au rôle autorisé. Un
membre ne peut modifier que le compteur de stock d'un médicament lors d'une
prise ; un lecteur ne peut rien écrire. Les journaux de prise utilisent un
identifiant déterministe (`scheduleRemoteId-date`) et une clé unique locale
`(scheduleId, date)`, ce qui rend l'enregistrement idempotent même si deux
appareils valident la même prise.

> Les nouveautés (rendez-vous, photos, gardes) utilisent uniquement des
> collections déjà autorisées par les règles en place : **aucun redéploiement
> Firebase n'est nécessaire**. `android/app/google-services.json` est
> facultatif : le build Android fonctionne sans lui, Firebase étant initialisé
> depuis `lib/firebase_options.dart`.

## Synchronisation et mode hors ligne

- Chaque ligne locale conserve son identifiant entier et un `remoteId` (schéma
  Drift v2) qui sert d'identifiant de document Firestore.
- Les écritures passent d'abord par SQLite, puis sont poussées vers Firestore.
  Le SDK Firestore met les écritures en file d'attente lorsque l'appareil est
  hors ligne et les rejoue au retour du réseau.
- La synchronisation descendante est **additive** : les documents distants sont
  insérés ou mis à jour localement, mais une ligne locale absente du cloud n'est
  jamais supprimée, afin de ne pas perdre de données non encore envoyées.
- Les réglages et le profil connus sont mis en cache pour permettre l'ouverture
  de l'application sans réseau.

## Qualité

```bash
flutter analyze
flutter test
```

Les tests couvrent les règles de péremption, les horaires de pilulier, les
transactions de stock (idempotence et annulation), le rendu du tableau de bord,
l'ouverture du dialogue d'ajout et le masquage des actions pour un lecteur.

## Données et confidentialité

- Les données sont d'abord stockées dans une base SQLite locale.
- Lorsqu'un compte est connecté, elles sont synchronisées avec le foyer dans
  Cloud Firestore pour être partagées entre les membres.
- Aucun service d'analyse, de crash reporting ou de publicité n'est utilisé.
- Les pharmacies fournies viennent d'OpenStreetMap ; elles peuvent être
  incomplètes ou anciennes, et ne disent pas qui est de garde aujourd'hui.
  Pour mettre à jour le fichier, relancez une requête Overpass
  `amenity=pharmacy` et importez le JSON obtenu.
- L'import JSON de pharmacies est prévu pour un fichier local vérifié par
  l'utilisateur.

## Structure

```text
lib/
  core/                 # base Drift, horloge, thème, providers Riverpod
  features/
    auth/               # modèles, dépôt Firebase Auth, écrans de connexion
    inventory/          # médicaments, péremption, filtres
    pillbox/            # membres, horaires, prises
    pharmacies/         # annuaire de garde, import JSON
    settings/           # préférences persistées
    sync/               # service Firestore + dépôts synchronisés
  main.dart             # porte d'entrée, tableau de bord, 4 onglets
assets/data/            # pharmacies OpenStreetMap (ODbL)
web/                    # assets SQLite pour le web
test/                   # tests unitaires et widget
```

## Code généré

Le fichier `lib/core/db/app_database.g.dart` est versionné pour que le projet
compile sans codegen. Après une modification du schéma Drift :

```bash
dart run build_runner build
```
