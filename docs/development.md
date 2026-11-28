# Development

Everything needed to build, test and change Lubio. Rules for contributions are in [CONTRIBUTING.md](../CONTRIBUTING.md); publishing is in [releasing.md](releasing.md).

## Toolchain

The Flutter SDK and every cache (Dart packages, Gradle) live **inside the project**, in `.tooling/` (ignored by git). Nothing is installed system-wide.

Requirements: git, Java 17, the Android SDK (Android Studio or the command-line tools), Python 3 with Pillow and fontTools for the asset scripts.

```sh
# First install of the local Flutter SDK
git clone --depth 1 -b stable https://github.com/flutter/flutter.git .tooling/flutter

# Every command goes through the local wrapper (PowerShell: .\tool\flutter.ps1)
./tool/flutter.sh pub get
./tool/flutter.sh gen-l10n       # translations (also run by every build)
./tool/flutter.sh analyze
./tool/flutter.sh test
./tool/flutter.sh run            # Android phone plugged in (USB debugging)
./tool/flutter.sh build apk --debug
```

## Project layout

| Path | What it holds |
| --- | --- |
| `lib/core/model`, `lib/core/schedule` | Pure Dart: treatments, rhythms, the schedule of doses. No Flutter, fully unit-tested. |
| `lib/core/intake` | The store: doses, journal, settings, encrypted at rest. |
| `lib/core/storage` | Encryption: Android Keystore, and the web vault (`web/lubio_vault.js`). |
| `lib/core/notifications` | Reminders and follow-ups, scheduled a few days ahead. |
| `lib/core/backup` | Encrypted backup files (PBKDF2 + AES-256-GCM). |
| `lib/features/*` | One folder per screen. |
| `lib/l10n` | Translations (ARB files, French is the source). |
| `android/` | Android project: notification actions, widget, quick settings tile, discreet icons. |
| `web/` | Web app shell: service worker, vault, bootstrap. |
| `site/` | The presentation page published at the root of GitHub Pages. |
| `tool/` | Build and asset scripts. |
| `test/` | Unit and widget tests; `test/goldens/` holds rendered screenshots (not committed). |

## Translations

Texts are in [lib/l10n/app_fr.arb](../lib/l10n/app_fr.arb) (source) and one `app_<code>.arb` per language. To add a language:

1. copy `app_en.arb` to `app_xx.arb` and translate it;
2. add `xx` to `translatedLanguages` and `languageNames` in [lib/l10n/l10n.dart](../lib/l10n/l10n.dart);
3. add a README: copy `tool/readme/en.json` to `tool/readme/xx.json`, translate it, then run `python -X utf8 tool/make_readmes.py`.

A test checks that every language has the same keys and the same parameters. Texts stay neutral and factual: see rule 1 of [CONTRIBUTING.md](../CONTRIBUTING.md).

## Screenshots without a phone

Screens are rendered with the real fonts into `test/goldens/`:

```sh
LUBIO_SCREENSHOTS=1 ./tool/flutter.sh test test/screenshots_test.dart --update-goldens
```

From these, the scripts make the published images:

| Script | Output |
| --- | --- |
| `tool/make_readme_assets.py` | `docs/assets/screens/` (the screens of each README, from the `readme_*` goldens) and `docs/assets/social-preview.png` (*Settings → General → Social preview*) |
| `tool/make_site_assets.py` | `site/img/` and the Latin subsets of the fonts in `site/fonts/` |
| `tool/store_listing.py` | `fastlane/metadata/android/` (store listing texts and images) |
| `tool/make_icons.py` | every icon: app, discreet icons, notifications, web app |

## Web app

```sh
MSYS_NO_PATHCONV=1 ./tool/flutter.sh build web --wasm --release --no-web-resources-cdn --base-href /lubio/app/
python tool/web_fallback_fonts.py build/web   # fallback fonts (emoji…) served by the site, not by Google
python tool/web_offline.py build/web          # offline mode: version of the service worker
```

- **Offline**: [web/lubio_sw.js](../web/lubio_sw.js) keeps the files of the app; a new version is taken at the next opening. The web app can be installed from the browser ("Add to Home screen").
- **No third party**: fonts, CanvasKit and fallback fonts are served by the site itself; the Content Security Policy only allows the site's own origin.
- **Reminders** only ring while the web app is open: there is no server to wake it up.
- **Shared origin**: every GitHub Pages site of one account shares the origin `<account>.github.io`. See [SECURITY.md](../SECURITY.md).

## Testing notifications on a phone

1. Install the APK on an Android phone and open Lubio.
2. Settings → Reminders: turn them on, then complete the steps of the permission list.
3. Tap "Run the test", then **close the app** (swipe it away from recent apps).
4. One minute later the notification arrives. Tap **"Taken ✓"**.
   - A discreet "Dose recorded at HH:MM" confirmation appears.
   - The follow-ups planned at +1 and +2 min **must not** arrive.

"+15 min" postpones the reminder (1 min in test mode) and cancels the follow-ups.
