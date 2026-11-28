# Releasing

How a version is built, signed, described and checked. Building and testing are in [development.md](development.md).

## Workflows

| Workflow | When | What |
| --- | --- | --- |
| [ci.yml](../.github/workflows/ci.yml) | every push | analysis, tests, debug APK as an artifact |
| [pages.yml](../.github/workflows/pages.yml) | every push to `main` | presentation page ([site/](../site/)) at the root of GitHub Pages, web app in `/app/`. To turn on once: *Settings → Pages → Source: GitHub Actions*. |
| [release.yml](../.github/workflows/release.yml) | every version tag | signed APKs and bundle, attached to a **draft** release |

Actions are pinned to a commit (`@<sha> # vX.Y.Z`), not to a tag that can move; Dependabot ([.github/dependabot.yml](../.github/dependabot.yml)) proposes their updates once a month.

## Release or pre-release

| Tag | `version:` in `pubspec.yaml` | Becomes |
| --- | --- | --- |
| `v1.2.0` | `1.2.0+N` | a release, marked *Latest*: Obtainium, IzzyOnDroid and F-Droid offer it |
| `v1.2.0-rc.1`, `v1.2.0-beta.1` | `1.2.0-rc.1+N` | a pre-release, never *Latest*: offered by no store, except Obtainium with *Include prereleases* on |

`N`, the version code, must be higher at every tag, pre-releases included: Android refuses to install a lower one. Flutter adds 1000 × ABI to it, so it stays under 1000.

### Steps

1. Set `version:` in `pubspec.yaml`.
2. For a release: write the store changelogs, `fastlane/metadata/android/en-US/changelogs/<N>.txt` and `fr-FR/…` (500 characters at most). F-Droid and IzzyOnDroid show them.
3. Optionally, write `release-notes/<version>.md` (English, see below). Without it, the draft gets `TODO` lines to fill on GitHub.
4. Check: `python tool/release_notes.py check v1.2.0`.
5. Tag and push: `git tag v1.2.0 && git push origin v1.2.0`.
6. On GitHub, open the draft release, complete the notes if needed, then *Publish release*.

## Release notes

[tool/release_notes.py](../tool/release_notes.py) writes the notes of the draft from `release-notes/<version>.md`:

```markdown
# One line saying what this version is about

**One or two sentences for whoever only reads this.**

> Updating from 1.1.x? ...      (optional: a default paragraph is added)

### 🔔 Reminders
- ...
```

It adds:

- the **tree hash** badge in the title;
- the update paragraph, which differs for a first release, a release and a pre-release;
- the files and what each is for;
- the SHA-256 of the signing certificate, in the format of [AppVerifier](https://github.com/soupslurpr/AppVerifier);
- the verification commands.

## Files of a release

- `lubio-X.Y.Z-arm64-v8a.apk`: most phones.
- `lubio-X.Y.Z-armeabi-v7a.apk`: older phones.
- `lubio-X.Y.Z-x86_64.apk`: emulators.
- `lubio-X.Y.Z-universal.apk`: every phone, bigger.
- `lubio-X.Y.Z.aab`: for a later Play Store release.
- `lubio-X.Y.Z-symbols.zip`: debug symbols.
- `SHA256SUMS.txt`.

The APKs are for direct install and for the alternative stores that read GitHub releases (Obtainium, IzzyOnDroid). F-Droid builds from the sources itself.

## Checking a download

- **Content**: GitHub shows the `sha256:` of every file of a release, and `SHA256SUMS.txt` lists them all: `sha256sum -c SHA256SUMS.txt --ignore-missing`.
- **Origin**: every file has a provenance attestation signed by GitHub, proving it was built by the release workflow from that commit: `gh attestation verify lubio-X.Y.Z-universal.apk -R <owner>/<repo>`.
- **Signature**: the certificate SHA-256 in the notes is the same for every release: `apksigner verify --print-certs <apk>`.
- **Sources**: `python tool/tree_hash.py vX.Y.Z` prints the tree hash of the title. It is the SHA-256 of what goes into the app only: `lib/`, `android/`, `assets/`, `web/`, `packages/`, `pubspec.*` and `l10n.yaml`. It is read from git objects, so line endings of the checkout do not matter. Two versions with the same tree hash ship the same app.

## Signing key (once)

The key lives in `keys/`, ignored by git, so it is backed up with the project folder. It must **never** be in the repository (nor in a Docker image), and must be **backed up** with its passwords: without it, no update can be installed over the existing version.

```sh
keytool -genkeypair -v -keystore keys/lubio-release.jks -alias lubio -keyalg RSA -keysize 4096 -validity 10000
```

The certificate's name fields are readable by anyone in every APK: use a pseudonym rather than a real name and city.

- **Locally**: create `android/key.properties` (ignored by git; paths relative to `android/`):
  ```properties
  storeFile=../keys/lubio-release.jks
  storePassword=...
  keyAlias=lubio
  keyPassword=...
  ```
- **On GitHub** (*Settings → Secrets and variables → Actions*): `LUBIO_KEYSTORE_BASE64` (output of `base64 -w0 lubio-release.jks`), `LUBIO_KEYSTORE_PASSWORD`, `LUBIO_KEY_ALIAS`, `LUBIO_KEY_PASSWORD`.

Without a key, local release builds are signed with the debug key.

## F-Droid and reproducible builds

Two builds of the same sources, with the same Flutter version, **in the same folder** and with **the same command**, give identical APKs apart from the signature. `python tool/compare_apks.py a.apk b.apk` checks it. The compiled Dart code contains the path of the project.

The release workflow therefore builds in the folder F-Droid uses (`/home/vagrant/build/fr.pergens.lubio`). A draft F-Droid recipe is in [fdroid/fr.pergens.lubio.yml](../fdroid/fr.pergens.lubio.yml). It follows release tags only, and needs `AllowedAPKSigningKeys` once the key is final. If F-Droid's build matches the GitHub release, F-Droid ships it with our signature, and users can switch between the two without reinstalling.

The store listing (texts, screenshots) is in [fastlane/metadata/android](../fastlane/metadata/android), regenerated by `python tool/store_listing.py`.
