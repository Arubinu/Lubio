# Security

## Reporting a vulnerability

Please report it privately: on GitHub, **Security → Report a vulnerability** in this repository. Do not open a public issue. Credit in the release notes is given if you wish.

Only the latest release is supported.

## What Lubio protects, and how

| Where | Protection |
| --- | --- |
| **Android** | All data encrypted at rest with AES-256-GCM; the key is kept by the Android Keystore. Optional lock by fingerprint or code. Android cloud backup is turned off. The app has **no Internet permission**. |
| **Web app** | Data encrypted with AES-256-GCM in the browser storage ([web/lubio_vault.js](web/lubio_vault.js)). The key is opened by one of three modes: a non-extractable key kept by the browser (default), a passkey, or a passphrase (PBKDF2-SHA256). The passphrase is never stored. A strict Content Security Policy allows the site's own origin only. |
| **Backup files** | Encrypted with a code chosen or generated at export (PBKDF2-HMAC-SHA256 + AES-256-GCM). Lubio does not keep the code. |
| **Releases** | Signed APKs, GitHub build provenance attestations, SHA-256 sums and a tree hash of the sources: see [docs/releasing.md](docs/releasing.md#checking-a-download). |

### Known limits

- **Shared origin on GitHub Pages**: every Pages site of one account shares the origin `<account>.github.io`. Another site published on the same account could read Lubio's storage and use the key of the default "this browser" mode. The passkey and passphrase modes are not exposed. A custom domain (*Settings → Pages → Custom domain*) or self-hosting removes the issue.
- **Discreet icon and name**: the name "Lubio" stays visible in Android's settings and in the header of notifications.
- **An unlocked phone** gives access to the app unless the app lock is on.
