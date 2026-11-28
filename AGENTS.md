# AGENTS.md

Guidance for AI coding agents working on Lubio. Humans: the same content is in [CONTRIBUTING.md](CONTRIBUTING.md) and [docs/](docs/).

## Project

Lubio is a Flutter app of pill and treatment reminders, for Android and an offline web app (GitHub Pages). It is local only: no account, no server, no analytics. License GPL-3.0-or-later.

## Hard rules

- **No medical directions**, anywhere (code, texts, notifications, docs, site): no advice on what to do, no assessment of protection or risk, no medical rule encoded. Only facts (times, delays, position in the pack) and pointers (leaflet, pharmacist, doctor). See [CONTRIBUTING.md](CONTRIBUTING.md#1-no-medical-directions-absolute-rule).
- **No network**: the Android app has no Internet permission; the web app talks to its own origin only (see the CSP in `web/index.html`). No tracking, analytics, Firebase or Google Play Services.
- **No secrets**: never read, print or commit `keys/` or `android/key.properties`. Both are ignored by git and must stay out of any Docker build context.
- **Toolchain inside the project**: use `./tool/flutter.sh` (`.\tool\flutter.ps1` on Windows), never a system Flutter. Nothing is installed system-wide; caches live in `.tooling/`.
- **English** for code, comments, commit messages and docs. User-facing texts go through `lib/l10n/app_*.arb` (French is the source), never hard-coded.
- New source files start with `// SPDX-License-Identifier: GPL-3.0-or-later`.

## Commands

```sh
./tool/flutter.sh pub get
./tool/flutter.sh gen-l10n
./tool/flutter.sh analyze          # must be clean
./tool/flutter.sh test             # must pass
LUBIO_SCREENSHOTS=1 ./tool/flutter.sh test test/screenshots_test.dart --update-goldens   # renders screens to test/goldens/
python tool/release_notes.py check vX.Y.Z    # before tagging
```

## Where things are

- Scheduling and models: `lib/core/schedule`, `lib/core/model` (pure Dart, unit-tested; any change needs tests, including time zones and DST).
- Storage and encryption: `lib/core/intake`, `lib/core/storage`, `web/lubio_vault.js`.
- Notifications: `lib/core/notifications`, Android side in `android/app/src/main/kotlin/fr/pergens/lubio/`.
- Screens: `lib/features/<screen>`.
- Build, release and asset scripts: `tool/` (see [docs/development.md](docs/development.md) and [docs/releasing.md](docs/releasing.md)).

## READMEs

`README.md` and `README.<lang>.md` are generated: edit `tool/readme/template.md` or `tool/readme/<lang>.json`, then run `python -X utf8 tool/make_readmes.py`. Never edit the generated files by hand.
