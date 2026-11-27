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
- **Protocoles** : plusieurs traitements (cyclique, quotidien, 1 jour sur N, à la demande), chacun avec son heure et ses rappels.
- **Journal** : notes datées et repères (maux de tête, fatigue…), sans aucune interprétation.
- **Rappels** : rappel puis relances à +15, +30 et +60 min tant que la prise n'est pas validée, pour chaque traitement.
- **Stock et ordonnance** : alerte avant la rupture (jours de pause compris) et avant la fin de l'ordonnance.
- **Synthèse praticien** : PDF des 90 derniers jours (prises, écarts, journal).
- **Confidentialité** : données chiffrées sur le téléphone (AES-256-GCM, clé dans le Keystore Android), verrouillage par empreinte ou code, mode discret, pas de sauvegarde cloud Android.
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
MSYS_NO_PATHCONV=1 ./tool/flutter.sh build web --base-href /lubio/app/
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
- **APK signé** : à mettre en place (clé de signature hors du dépôt, `android/key.properties` est ignoré par git).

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
