# Contributing to Lubio

Thank you for your interest! A few rules apply to every contribution: code, translations, texts, site. How to build and test is in [docs/development.md](docs/development.md).

## 1. No medical directions (absolute rule)

Lubio is a **reminder and journal** tool, not a medical device. Neither the app, nor the notifications, nor the site may:

- tell the user what to do ("take it now", "use a condom for 7 days"…);
- assess a protection or a risk ("you are protected", "risk of pregnancy");
- encode a medical rule (3 h / 12 h windows, what to do after a missed pill…).

What is allowed:

- **facts**: planned time, actual time, delay, position in the pack;
- **pointers**: the medicine's leaflet, links to official information sites, the pharmacist or doctor;
- the warning "Lubio gives no medical advice".

A contribution that breaks this rule is refused, even if its content is medically accurate.

## 2. Privacy

- No data leaves the device without an explicit action of the user.
- No advertising, tracking or third-party analytics SDK.
- No proprietary dependency (Firebase, Google Play Services…): the app must be publishable on F-Droid.
- The Android app has no Internet permission; keep it that way.

## 3. License

- The project is under **GPL-3.0-or-later**. By contributing, you agree that your contribution is published under this license.
- Every new source file starts with `// SPDX-License-Identifier: GPL-3.0-or-later`.
- Added dependencies must have a compatible license: MIT, BSD, Apache-2.0, LGPL, MPL-2.0 or GPL.

## 4. Code

- Flutter commands go through `./tool/flutter.sh` (or `.\tool\flutter.ps1`), see [docs/development.md](docs/development.md).
- Before a pull request, `./tool/flutter.sh analyze` and `./tool/flutter.sh test` pass with no error.
- Any scheduling logic (times, cycles, time zones, daylight saving time) is covered by unit tests.
- Displayed texts go through the translation files (ARB): no hard-coded text in screens.
- Code, comments, commit messages and documentation are in English.

## 5. Translations

Translations are welcome: see [Translations](docs/development.md#translations). Terms stay neutral and factual (see rule 1).

## 6. Security

Please report vulnerabilities privately, as described in [SECURITY.md](SECURITY.md), not in a public issue.
