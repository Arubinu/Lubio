# SPDX-License-Identifier: GPL-3.0-or-later
"""Images and fonts of the presentation page (site/), from the app itself.

- Screenshots: test/goldens (LUBIO_SCREENSHOTS=1 flutter test
  test/screenshots_test.dart --update-goldens), cropped to a phone screen
  and saved as WebP.
- Fonts: Inter and Space Grotesk of the app, reduced to Latin, as WOFF.

    python -X utf8 tool/make_site_assets.py      (needs Pillow and fontTools)
"""
import io
import pathlib

from fontTools import subset
from fontTools.ttLib import TTFont
from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parent.parent
GOLDENS = ROOT / 'test' / 'goldens'
IMG = ROOT / 'site' / 'img'
FONTS = ROOT / 'site' / 'fonts'
WIDTH = 600

SHOTS = {
    'fr-focus': 'dark_focus',
    'fr-blister': 'dark_plaquette',
    'fr-regularity': 'dark_regularity',
    'fr-journal': 'dark_journal',
    'en-focus': 'en_dark_focus',
    'en-blister': 'en_dark_blister',
    'en-regularity': 'en_dark_regularity',
    'en-journal': 'en_dark_journal',
}

IMG.mkdir(parents=True, exist_ok=True)
for name, golden in SHOTS.items():
    im = Image.open(GOLDENS / f'{golden}.png').convert('RGB')
    w, h = im.size
    im = im.crop((0, 0, w, min(h, w * 2532 // 1170)))
    im = im.resize((WIDTH, im.height * WIDTH // w), Image.LANCZOS)
    im.save(IMG / f'{name}.webp', 'WEBP', quality=82, method=6)
    print(name, (IMG / f'{name}.webp').stat().st_size // 1024, 'KB')

LATIN = list(range(0x20, 0x7F)) + list(range(0xA0, 0x180)) + [
    0x2013, 0x2014, 0x2018, 0x2019, 0x201C, 0x201D, 0x2026, 0x2022, 0x2039, 0x203A,
    0x20AC, 0x2192, 0x2713, 0x22EE, 0x00B7, 0x202F,
]
FONTS.mkdir(parents=True, exist_ok=True)
for src, dest in [('Inter.ttf', 'inter.woff'), ('SpaceGrotesk.ttf', 'space-grotesk.woff')]:
    font = TTFont(ROOT / 'assets' / 'fonts' / src)
    opts = subset.Options()
    opts.flavor = 'woff'
    opts.layout_features = ['kern', 'liga', 'calt', 'tnum', 'ss01', 'cv11']
    opts.name_IDs = ['*']
    sub = subset.Subsetter(opts)
    sub.populate(unicodes=LATIN)
    sub.subset(font)
    buf = io.BytesIO()
    subset.save_font(font, buf, opts)
    (FONTS / dest).write_bytes(buf.getvalue())
    print(dest, len(buf.getvalue()) // 1024, 'KB')
