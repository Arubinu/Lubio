# SPDX-License-Identifier: GPL-3.0-or-later
"""Compares two APKs, signatures aside: python tool/compare_apks.py a.apk b.apk

Used to check that a build is reproducible (same sources, same Flutter,
another folder or machine => same content). Exit code 1 if they differ.
"""

import hashlib
import sys
import zipfile


def entries(path):
    out = {}
    with zipfile.ZipFile(path) as z:
        for i in z.infolist():
            name = i.filename
            # Signature files (v1) differ by design.
            if name.startswith('META-INF/') and name.rsplit('.', 1)[-1] in ('SF', 'RSA', 'EC', 'DSA', 'MF'):
                continue
            out[name] = hashlib.sha256(z.read(name)).hexdigest()
    return out


def main(a, b):
    ea, eb = entries(a), entries(b)
    diff = sorted(
        [n for n in ea.keys() & eb.keys() if ea[n] != eb[n]]
        + [f'only in first: {n}' for n in ea.keys() - eb.keys()]
        + [f'only in second: {n}' for n in eb.keys() - ea.keys()]
    )
    for d in diff:
        print(d)
    print(f'{len(ea)} entries, {len(diff)} differences')
    return 1 if diff else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1], sys.argv[2]))
