#!/usr/bin/env python3
"""Tree hash of the sources an APK is built from, as shown in the release notes.

    python tool/tree_hash.py            # HEAD
    python tool/tree_hash.py v1.2.0     # any tag or commit

Same idea as a commit id, but blind to everything that does not go into the
app (docs, site, tests, CI): two tags with the same tree hash ship the same
app, and a checkout can be checked against a release without trusting git
history. Files are read from git objects, so line endings of the checkout
(Windows or not) never change the result.

Digest: SHA-256 over, for each file in path order, its path, a NUL byte and
the SHA-256 of its content.
"""

import hashlib
import subprocess
import sys

# What the build reads. Everything else (site/, test/, docs, CI) is left out.
APP_PATHS = (
    "android",
    "assets",
    "lib",
    "packages",
    "web",
    "l10n.yaml",
    "pubspec.lock",
    "pubspec.yaml",
)


def _git(*args, data=None):
    return subprocess.run(
        ["git", *args], input=data, capture_output=True, check=True
    ).stdout


def tree_hash(rev="HEAD"):
    """(full hex digest, number of files) of the app sources at `rev`."""
    listing = _git("ls-tree", "-r", "-z", "--full-tree", rev, "--", *APP_PATHS)
    entries = []
    for record in listing.split(b"\0"):
        if not record:
            continue
        meta, path = record.split(b"\t", 1)
        mode, kind, obj = meta.split(b" ")
        if kind == b"blob":
            entries.append((path, obj))
    entries.sort()

    # One git process for every blob: `cat-file --batch` prints
    # "<sha> blob <size>\n<content>\n" for each requested object.
    out = _git("cat-file", "--batch", data=b"".join(o + b"\n" for _, o in entries))
    digest = hashlib.sha256()
    pos = 0
    for path, _ in entries:
        end = out.index(b"\n", pos)
        size = int(out[pos:end].split(b" ")[2])
        content = out[end + 1 : end + 1 + size]
        pos = end + 1 + size + 1
        digest.update(path)
        digest.update(b"\0")
        digest.update(hashlib.sha256(content).digest())
    return digest.hexdigest(), len(entries)


if __name__ == "__main__":
    full, count = tree_hash(sys.argv[1] if len(sys.argv) > 1 else "HEAD")
    print(f"{full[:12]}  {full}  ({count} files)")
