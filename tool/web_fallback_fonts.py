# SPDX-License-Identifier: GPL-3.0-or-later
"""Fallback fonts of the web app, served by the site itself.

When it has to draw a character missing from Lubio's fonts (an emoji, a
rare ideogram typed by the user), Flutter loads a Noto font piece, by
default from Google Fonts. This copies those pieces into the build, so
the app never contacts Google (see fontFallbackBaseUrl in
web/flutter_bootstrap.js). Each piece is only downloaded by the browser
when a character needs it.

    python tool/web_fallback_fonts.py [build/web]

The list comes from the Flutter engine of .tooling/ (or $FLUTTER_ROOT);
downloads are cached in .tooling/fallback-fonts/.
"""
import concurrent.futures
import os
import pathlib
import re
import shutil
import sys
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
out = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else 'build/web') / 'fonts'
flutter = pathlib.Path(os.environ.get('FLUTTER_ROOT') or ROOT / '.tooling' / 'flutter')
data = flutter / 'bin/cache/flutter_web_sdk/lib/_engine/engine/font_fallback_data.dart'
cache = ROOT / '.tooling' / 'fallback-fonts'
BASE = 'https://fonts.gstatic.com/s/'

files = sorted(set(re.findall(r"'([a-z0-9]+/v\d+/[A-Za-z0-9_\-.]+\.woff2)'", data.read_text(encoding='utf-8'))))
assert files, 'no fallback font found in ' + str(data)


def get(rel):
    dest = cache / rel
    if not dest.exists():
        dest.parent.mkdir(parents=True, exist_ok=True)
        req = urllib.request.Request(BASE + rel, headers={'User-Agent': 'lubio-build'})
        with urllib.request.urlopen(req, timeout=60) as r:
            body = r.read()
        tmp = dest.with_suffix('.part')
        tmp.write_bytes(body)
        tmp.replace(dest)
    target = out / rel
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(dest, target)
    return dest.stat().st_size


with concurrent.futures.ThreadPoolExecutor(8) as pool:
    total = sum(pool.map(get, files))
print(f'{len(files)} fallback font pieces, {total / 1e6:.1f} MB, in {out}')
