#!/usr/bin/env python3
"""Checks a version before it is built, then writes its GitHub release notes.

    python tool/release_notes.py check v1.2.0
    python tool/release_notes.py write v1.2.0 --dist dist --cert <SHA-256> \\
        --repo Arubinu/Lubio > notes.md

A tag is either a release (v1.2.0) or a pre-release (v1.2.0-rc.1, -beta.1):
pubspec.yaml must say the same (version: 1.2.0-rc.1+7).

The notes start from release-notes/<version>.md, written by hand in English
(optional: without it, the draft release gets TODO lines to fill on GitHub):

    # One line saying what this version is about

    **One or two sentences for whoever only reads this.**

    > Updating from 1.1.x? ...        (optional: a default one is added)

    ### 🔔 Reminders
    - ...

Then the script adds what is the same every time: the tree hash badge, which
file to download, how to check it, the assets.
"""

import argparse
import re
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from tree_hash import tree_hash  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
APP_ID = "fr.pergens.lubio"
# The stores read these, one file per version code (500 characters at most).
CHANGELOG_LANGS = ("en-US", "fr-FR")
CHANGELOG_MAX = 500
# Flutter adds 1000 x ABI to the version code of split APKs.
VERSION_CODE_MAX = 999

TAG = re.compile(r"^v(\d+)\.(\d+)\.(\d+)(?:-(rc|beta)\.(\d+))?$")


class Problem(Exception):
    pass


def git(*args):
    result = subprocess.run(["git", *args], cwd=ROOT, capture_output=True, text=True)
    return result.stdout.strip() if result.returncode == 0 else None


def pubspec_version(rev=None):
    """(name, code) from pubspec.yaml, in the working tree or at a tag."""
    if rev:
        text = git("show", f"{rev}:pubspec.yaml") or ""
    else:
        text = (ROOT / "pubspec.yaml").read_text(encoding="utf-8")
    match = re.search(r"^version:\s*([^+\s]+)\+(\d+)\s*$", text, re.M)
    if not match:
        raise Problem("pubspec.yaml: version must look like 1.2.0+3 or 1.2.0-rc.1+3")
    return match.group(1), int(match.group(2))


def sort_key(tag):
    major, minor, patch, kind, number = TAG.match(tag).groups()
    # A pre-release comes before the release of the same number.
    stage = (0, kind == "rc", int(number)) if kind else (1, 0, 0)
    return (int(major), int(minor), int(patch), *stage)


def previous_tags(tag):
    """Version tags older than `tag`, newest first."""
    tags = [t for t in (git("tag", "--list", "v*") or "").split() if TAG.match(t)]
    return sorted((t for t in tags if sort_key(t) < sort_key(tag)), key=sort_key, reverse=True)


def notes_file(version):
    return ROOT / "release-notes" / f"{version}.md"


def check(tag):
    """Everything that would make a broken or confusing release, before building."""
    match = TAG.match(tag)
    if not match:
        raise Problem(f"{tag}: expected v1.2.0, v1.2.0-rc.1 or v1.2.0-beta.1")
    prerelease = match.group(4) is not None
    name, code = pubspec_version()
    if f"v{name}" != tag:
        raise Problem(f"tag {tag} does not match pubspec version {name}")
    shown = re.search(r"appVersion = '([^']+)'", (ROOT / "lib/app/version.dart").read_text(encoding="utf-8"))
    if not shown or shown.group(1) != name:
        raise Problem(f"lib/app/version.dart does not say {name}")
    if code > VERSION_CODE_MAX:
        raise Problem(f"version code {code} is over {VERSION_CODE_MAX} (Flutter adds 1000 x ABI)")

    # Android refuses to install a version code lower than the installed one:
    # each tag, pre-release or not, takes a higher one.
    for previous in previous_tags(tag):
        try:
            _, previous_code = pubspec_version(previous)
        except Problem:
            continue
        if code <= previous_code:
            raise Problem(f"version code {code} must be higher than {previous_code} ({previous})")
        break

    # Optional: without it, the draft gets a placeholder to fill on GitHub.
    if notes_file(name).is_file():
        headline = notes_file(name).read_text(encoding="utf-8").lstrip()
        if not headline.startswith("# "):
            raise Problem(f"{notes_file(name).name} must start with a '# ' headline")

    # F-Droid and IzzyOnDroid show these. Pre-releases reach neither.
    if not prerelease:
        for lang in CHANGELOG_LANGS:
            path = ROOT / "fastlane" / "metadata" / "android" / lang / "changelogs" / f"{code}.txt"
            if not path.is_file():
                raise Problem(f"missing {path.relative_to(ROOT)} (store changelog)")
            length = len(path.read_text(encoding="utf-8").strip())
            if length > CHANGELOG_MAX:
                raise Problem(f"{path.relative_to(ROOT)}: {length} characters, {CHANGELOG_MAX} at most")
    return name, code, prerelease


def update_line(tag, name, prerelease):
    """The default '> Updating from ...?' paragraph."""
    if prerelease:
        base = name.split("-")[0]
        return (
            f"> **Pre-release**: a test version of {base}, offered by no store. Install it on purpose: "
            f"directly, or with Obtainium once *Include prereleases* is on for Lubio. "
            f"It installs over the current version and keeps your data; once {base} is out, "
            f"it is offered over this one. Android cannot go back to an older version without "
            f"uninstalling, which erases the data: export a backup first (Settings → Backup)."
        )
    stable = [t for t in previous_tags(tag) if TAG.match(t).group(4) is None]
    if not stable:
        return "> First release. Pick the APK for your phone below, or get it from a store that follows these releases."
    previous = stable[0][1:]
    return (
        f"> **Updating from {previous}?** Install it over the current version: data, reminders and "
        f"settings are kept, nothing to do by hand. Obtainium, IzzyOnDroid and F-Droid offer it on their own."
    )


def asset_lines(dist, name):
    files = sorted(p.name for p in Path(dist).iterdir()) if dist else []
    described = {
        f"lubio-{name}-arm64-v8a.apk": "most phones (64-bit, since about 2017)",
        f"lubio-{name}-armeabi-v7a.apk": "older 32-bit phones",
        f"lubio-{name}-x86_64.apk": "emulators and x86 devices",
        f"lubio-{name}-universal.apk": "any phone, if unsure (bigger)",
        f"lubio-{name}.aab": "Android App Bundle, for stores; not for installing directly",
        f"lubio-{name}-symbols.zip": "debug symbols, to read a crash report",
        "SHA256SUMS.txt": "the SHA-256 of every file above",
    }
    lines = [f"- `{f}`: {described[f]}" for f in described if f in files]
    lines += [f"- `{f}`" for f in files if f not in described]
    return lines


def write(tag, dist, cert, repo):
    name, code, prerelease = check(tag)
    if notes_file(name).is_file():
        text = notes_file(name).read_text(encoding="utf-8").strip()
    else:
        text = (
            f"# Lubio {name}\n\n"
            "**TODO: what this version brings, in one or two sentences.**\n\n"
            "### ✨ New\n\n- TODO\n\n### 🔧 Fixes\n\n- TODO"
        )
    headline, _, rest = text.partition("\n")
    full, _ = tree_hash("HEAD")
    color = "orange" if prerelease else "blue"
    badge = f"![](https://img.shields.io/badge/tree--hash-{full[:12]}-{color})"
    body = rest.strip()

    # A hand-written '> ' paragraph replaces the default one, placed after the summary.
    if not re.search(r"^> ", body, re.M):
        summary, sep, sections = body.partition("\n\n")
        if summary.startswith("#"):
            summary, sections = "", body
        body = "\n\n".join(p for p in (summary, update_line(tag, name, prerelease), sections) if p)

    fingerprint = ":".join(re.findall("..", cert.replace(":", "").upper())) if cert else "TODO"
    out = [
        f"{headline} {badge}",
        "",
        body,
        "",
        "### 📦 Assets",
        "",
        *asset_lines(dist, name),
        "",
        "### 🔏 Check a download",
        "",
        "- **Signature**: every Lubio release is signed with the same certificate. Its SHA-256, "
        "also what [AppVerifier](https://github.com/soupslurpr/AppVerifier) asks for:",
        "  ```",
        f"  {APP_ID}",
        f"  {fingerprint}",
        "  ```",
        "- **Content**: `sha256sum -c SHA256SUMS.txt --ignore-missing`.",
        "- **Origin**: each file is attested by GitHub as built by the release workflow from this tag: "
        f"`gh attestation verify lubio-{name}-universal.apk -R {repo}`.",
        f"- **Sources**: `python tool/tree_hash.py {tag}` prints `{full[:12]}`, the tree hash in the title. "
        "It covers only what goes into the app: two versions with the same tree hash ship the same app.",
        "",
        f"Version {name} (code {code}). Lubio gives no medical advice: if in doubt, ask your pharmacist or doctor.",
        "",
    ]
    sys.stdout.reconfigure(encoding="utf-8")
    sys.stdout.write("\n".join(out))


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("action", choices=("check", "write"))
    parser.add_argument("tag")
    parser.add_argument("--dist", help="folder of the release files")
    parser.add_argument("--cert", help="SHA-256 of the signing certificate")
    parser.add_argument("--repo", default="<owner>/<repo>")
    args = parser.parse_args()
    try:
        if args.action == "check":
            name, code, prerelease = check(args.tag)
            kind = "pre-release" if prerelease else "release"
            print(f"{args.tag}: {kind} {name}, version code {code}")
        else:
            write(args.tag, args.dist, args.cert, args.repo)
    except Problem as problem:
        print(f"::error::{problem}", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
