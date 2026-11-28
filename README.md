# Lubio

> *Lubio* est l'anagramme d'« oubli ».

Application libre de rappels de prise de pilule et de traitements : locale, discrète, sans compte ni publicité. En français et en anglais.

- **Android** : rappels avec bouton « Pris ✓ » directement sur la notification, même app fermée.
- **Web** (GitHub Pages) : webapp hors ligne. Sans serveur, elle ne peut pas envoyer de rappels quand elle est fermée.
- **iOS** : prévu plus tard.

⚠️ **Lubio ne fournit aucun avis médical.** En cas de doute, consultez la notice de votre médicament, votre pharmacien ou votre médecin.

## Fonctionnalités

- **Focus** : la prise du jour (glisser pour valider, +15 min, annuler), le stock, la régularité, les alertes.
- **Plaquette** : jumeau numérique de la plaquette ; un appui sur un jour corrige l'heure ou indique « non pris ».
- **Protocoles** : plusieurs traitements (cyclique, quotidien, 1 jour sur N, à la demande), une ou plusieurs prises par jour, chacune avec son rappel ; quantité et dosage modifiables à partir d'une date, sans réécrire l'historique.
- **Journal** : notes datées et repères (maux de tête, fatigue…), sans aucune interprétation.
- **Rappels** : rappel puis relances à +15, +30 et +60 min tant que la prise n'est pas validée, pour chaque traitement.
- **Stock et ordonnance** : alerte avant la rupture (jours de pause compris) et avant la fin de l'ordonnance.
- **Synthèse praticien** : PDF des 90 derniers jours (prises, écarts, journal).
- **Confidentialité** : données chiffrées sur le téléphone (AES-256-GCM, clé dans le Keystore Android), verrouillage par empreinte ou code, mode discret, icône discrète au choix (Agenda, Notes, Météo, Calculatrice), pas de sauvegarde cloud Android.
- **Sauvegarde** : fichier chiffré par un code (PBKDF2 + AES-256-GCM) à importer sur un autre téléphone, y compris dès le premier lancement.
- **Apparence** : thème clair / sombre / système, couleur d'accent (dont celle du fond d'écran sur Android 12+), langue.

Voir [PLAN.md](PLAN.md) pour la feuille de route et [ui.html](ui.html) pour la maquette d'origine.

## Développement

Le SDK Flutter et tous les caches (paquets Dart, Gradle) sont installés **dans le projet**, dans `.tooling/` (ignoré par git). Rien n'est installé dans le système.

Prérequis : git, Java 17, SDK Android (Android Studio ou outils en ligne de commande).

```sh
# Première installation du SDK Flutter local
git clone --depth 1 -b stable https://github.com/flutter/flutter.git .tooling/flutter

# Toutes les commandes passent par le script local
./tool/flutter.sh pub get        # PowerShell : .\tool\flutter.ps1 pub get
./tool/flutter.sh gen-l10n       # génère les traductions (aussi fait par chaque build)
./tool/flutter.sh analyze
./tool/flutter.sh test
./tool/flutter.sh run            # téléphone Android branché (débogage USB)
./tool/flutter.sh build apk --debug
MSYS_NO_PATHCONV=1 ./tool/flutter.sh build web --wasm --release --no-web-resources-cdn --base-href /lubio/app/
python tool/web_fallback_fonts.py build/web   # polices de secours (emoji…) servies par le site, pas par Google
python tool/web_offline.py build/web   # mode hors ligne : version du service worker
```

Captures d'écran sans téléphone (rendu avec les vraies polices, dans `test/goldens/`) :

```sh
LUBIO_SCREENSHOTS=1 ./tool/flutter.sh test test/screenshots_test.dart --update-goldens
```

### Traductions

Les textes sont dans [lib/l10n/app_fr.arb](lib/l10n/app_fr.arb) (source) et [lib/l10n/app_en.arb](lib/l10n/app_en.arb). Pour ajouter une langue : copier `app_en.arb` en `app_xx.arb`, traduire, puis ajouter `Locale('xx')` à `supportedLocales` dans [lib/l10n/l10n.dart](lib/l10n/l10n.dart). Un test vérifie que toutes les langues ont les mêmes clés et les mêmes paramètres.

### Publication

- **CI** ([.github/workflows/ci.yml](.github/workflows/ci.yml)) : analyse, tests, APK de débogage en artefact, à chaque push.
- **GitHub Pages** ([.github/workflows/pages.yml](.github/workflows/pages.yml)) : page de présentation ([site/](site/)) à la racine et webapp dans `/app/`, à chaque push sur `main`. À activer une fois : *Settings → Pages → Source : GitHub Actions*.
  - La webapp s'installe depuis le navigateur (« Ajouter à l'écran d'accueil ») et fonctionne ensuite hors ligne : [web/lubio_sw.js](web/lubio_sw.js) garde ses fichiers, une nouvelle version est prise à l'ouverture suivante.
  - **Adresse partagée** : toutes les pages GitHub d'un même compte ont la même origine (`<compte>.github.io`). Une autre page publiée sur ce compte pourrait lire le stockage de Lubio et utiliser la clé « Ce navigateur ». Tant que Lubio est la seule page du compte, rien à faire. Sinon, lui donner un domaine à elle (*Settings → Pages → Custom domain*) ; la clé d'accès et la phrase secrète, elles, ne sont jamais stockées.
- **Version signée** ([.github/workflows/release.yml](.github/workflows/release.yml)) : à chaque tag `vX.Y.Z` (identique à `version:` de `pubspec.yaml`), la CI construit, vérifie et joint à une *release* GitHub en brouillon :
  - `lubio-X.Y.Z-arm64-v8a.apk` (la plupart des téléphones), `-armeabi-v7a.apk` (anciens), `-x86_64.apk` (émulateurs) et `-universal.apk` (tous, plus lourd) ;
  - `lubio-X.Y.Z.aab` pour un futur Play Store, les symboles de débogage et `SHA256SUMS.txt`.

  Les APK servent à l'installation directe et aux stores alternatifs qui lisent les *releases* GitHub (Obtainium, IzzyOnDroid). F-Droid recompile lui-même depuis les sources.

  **Release ou pré-release** :
  - `v1.2.0` (`version: 1.2.0+N` dans `pubspec.yaml`) est une release. Elle est marquée comme la dernière, et Obtainium, IzzyOnDroid et F-Droid la proposent.
  - `v1.2.0-rc.1` ou `-beta.1` (`version: 1.2.0-rc.1+N`) est une pré-release. Aucun store ne la propose, sauf Obtainium avec « Include prereleases ».
  - Chaque tag doit avoir un `+N` plus grand que le précédent, car Android refuse d'installer un numéro plus petit.

  **Note de release** : en anglais. Elle part de `release-notes/<version>.md` s'il existe, sinon de lignes `TODO` à compléter dans le brouillon. La CI y ajoute :
  - le badge *tree-hash* ;
  - le paragraphe de mise à jour, remplaçable par un `> …` écrit à la main ;
  - la liste des fichiers ;
  - l'empreinte du certificat ;
  - les commandes de vérification.

  Pour une release, il faut aussi `fastlane/metadata/android/{en-US,fr-FR}/changelogs/<N>.txt` (500 caractères au plus), que lisent F-Droid et IzzyOnDroid. `python tool/release_notes.py check vX.Y.Z` vérifie tout cela avant de tagger.

  **Tree hash** : `python tool/tree_hash.py [tag]` calcule une empreinte des seules sources de l'app (`lib/`, `android/`, `assets/`, `web/`, `pubspec.*`…). Deux versions qui ont le même tree hash livrent la même app.

  Vérifier un fichier téléchargé :
  - **empreinte** : GitHub affiche le `sha256:` de chaque fichier de la *release*, et `SHA256SUMS.txt` les reprend tous (`sha256sum -c SHA256SUMS.txt --ignore-missing`) ;
  - **provenance** : chaque fichier a une attestation signée par GitHub, qui prouve qu'il a été construit par ce workflow, depuis ce commit : `gh attestation verify lubio-X.Y.Z-universal.apk -R <propriétaire>/<dépôt>`.

  Les actions GitHub sont fixées par leur commit (`@<sha> # vX.Y.Z`), et non par une étiquette déplaçable ; Dependabot ([.github/dependabot.yml](.github/dependabot.yml)) propose leurs mises à jour une fois par mois.

### Clé de signature (une seule fois)

La clé se range dans `keys/` : ce dossier est ignoré par git et se sauvegarde avec le projet. Elle ne doit **jamais** être dans le dépôt (ni dans une image Docker), et doit être **sauvegardée** avec ses mots de passe : sans elle, impossible de publier une mise à jour installable par-dessus la version existante.

```sh
keytool -genkeypair -v -keystore keys/lubio-release.jks -alias lubio -keyalg RSA -keysize 4096 -validity 10000
```

- **En local** : créer `android/key.properties` (ignoré par git ; chemin relatif au dossier `android/`) :
  ```properties
  storeFile=../keys/lubio-release.jks
  storePassword=...
  keyAlias=lubio
  keyPassword=...
  ```
- **Sur GitHub** (*Settings → Secrets and variables → Actions*) : `LUBIO_KEYSTORE_BASE64` (sortie de `base64 -w0 lubio-release.jks`), `LUBIO_KEYSTORE_PASSWORD`, `LUBIO_KEY_ALIAS`, `LUBIO_KEY_PASSWORD`.

Sans clé, les builds *release* locaux sont signés avec la clé de débogage.

### F-Droid et builds reproductibles

Deux builds des mêmes sources, avec la même version de Flutter, **dans le même dossier** et avec **la même commande**, donnent des APK identiques à la signature près (vérifiable avec `python tool/compare_apks.py a.apk b.apk`). Le code Dart compilé contient en effet le chemin du projet.

La CI construit donc dans le dossier qu'utilise F-Droid (`/home/vagrant/build/app.lubio`). Un brouillon de recette F-Droid est dans [fdroid/app.lubio.yml](fdroid/app.lubio.yml) : si le build de F-Droid est identique à celui de la release GitHub, F-Droid publie l'APK avec notre signature, et on passe de l'un à l'autre sans désinstaller. La fiche du store (textes, captures) est dans [fastlane/metadata/android](fastlane/metadata/android), régénérée par `python tool/store_listing.py`.

### Icônes

Toutes les icônes (application, icônes discrètes, notifications, webapp) sont dessinées par [tool/make_icons.py](tool/make_icons.py) (`python tool/make_icons.py`, nécessite Pillow).

## Tester les notifications

1. Installer l'APK sur un téléphone Android et ouvrir Lubio.
2. Réglages → Rappels : activer, puis valider les étapes de la liste des autorisations.
3. Appuyer sur « Lancer le test », puis **fermer l'app** (la retirer des apps récentes).
4. Une minute plus tard, la notification arrive. Appuyer sur **« Pris ✓ »**.
   - Une confirmation discrète « Prise enregistrée à HH:MM » apparaît.
   - Les relances prévues à +1 et +2 min **ne doivent pas** arriver.

Le bouton « +15 min » reporte le rappel (1 min en mode test) et annule les relances.

## Licence

[GPL-3.0-or-later](LICENSE). Contributions bienvenues, voir [CONTRIBUTING.md](CONTRIBUTING.md).
