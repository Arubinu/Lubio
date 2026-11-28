# SPDX-License-Identifier: GPL-3.0-or-later
"""Compact fonts for the non-Latin writing systems of the translations:
python tool/make_fonts.py   (needs fontTools: pip install fonttools)

Inter covers Latin, Greek, Cyrillic and every symbol of the app. For Arabic,
Persian, Urdu, Hindi, Bengali, Chinese, Japanese and Korean, the Noto fonts
(SIL Open Font License) are cut down here:
- Arabic, Devanagari, Bengali, kana: the whole alphabet (small), so that
  names typed by the user show too;
- Chinese, Japanese and Korean ideographs and syllables: only the ones the
  translations use (thousands exist; a name typed with others falls back to
  the system fonts, or on the web to Google's).

Run again after a change of the translations: test/fonts_test.dart fails
until then. Writes assets/fonts/Noto*-Lubio.ttf and test/font_coverage.txt.
"""

import glob
import io
import json
import os
import re
import urllib.request

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, '.tooling', 'fonts-src')
OUT = os.path.join(ROOT, 'assets', 'fonts')
BASE = 'https://raw.githubusercontent.com/google/fonts/main/ofl/'


def block(a, b):
    return set(range(a, b + 1))


FORMAT = {0x200C, 0x200D, 0x200E, 0x200F, 0x25CC}  # joiners, direction marks, dotted circle
CJK_PUNCT = block(0x3000, 0x303F) | block(0xFF00, 0xFFEF)

# family: (source file, whole blocks kept, script test for the translated text)
FONTS = {
    'NotoSansArabic': ('notosansarabic/NotoSansArabic[wdth,wght].ttf',
                       block(0x0600, 0x06FF) | block(0x0750, 0x077F) | FORMAT, None),
    'NotoSansDevanagari': ('notosansdevanagari/NotoSansDevanagari[wdth,wght].ttf',
                           block(0x0900, 0x097F) | block(0xA8E0, 0xA8FF) | FORMAT, None),
    'NotoSansBengali': ('notosansbengali/NotoSansBengali[wdth,wght].ttf',
                        block(0x0980, 0x09FF) | FORMAT | {0x0964, 0x0965}, None),
    'NotoSansJP': ('notosansjp/NotoSansJP[wght].ttf',
                   block(0x3040, 0x30FF), lambda c, lang: lang in ('ja', 'dart') and (_han(c) or ord(c) in CJK_PUNCT)),
    'NotoSansSC': ('notosanssc/NotoSansSC[wght].ttf', set(),
                   lambda c, lang: lang in ('zh', 'dart') and (_han(c) or ord(c) in CJK_PUNCT)),
    'NotoSansKR': ('notosanskr/NotoSansKR[wght].ttf', set(),
                   lambda c, lang: 0xAC00 <= ord(c) <= 0xD7A3 or 0x1100 <= ord(c) <= 0x11FF or 0x3130 <= ord(c) <= 0x318F
                   or (lang == 'ko' and ord(c) in CJK_PUNCT)),
}


def _han(c):
    o = ord(c)
    return 0x4E00 <= o <= 0x9FFF or 0x3400 <= o <= 0x4DBF or 0xF900 <= o <= 0xFAFF


def used_chars():
    """Characters of each translation (language code) and of the Dart
    strings ('dart', e.g. the names of the languages)."""
    out = {}
    for p in glob.glob(os.path.join(ROOT, 'lib', 'l10n', 'app_*.arb')):
        lang = os.path.basename(p)[4:-4]
        for k, v in json.load(open(p, encoding='utf-8')).items():
            if isinstance(v, str) and not k.startswith('@'):
                out.setdefault(lang, set()).update(c for c in v if ord(c) > 0x7F)
    for p in glob.glob(os.path.join(ROOT, 'lib', '**', '*.dart'), recursive=True):
        if os.sep + 'gen' + os.sep in p:
            continue
        for m in re.findall(r"'(?:[^'\\\n]|\\.)*'|\"(?:[^\"\\\n]|\\.)*\"", open(p, encoding='utf-8').read()):
            out.setdefault('dart', set()).update(c for c in m if ord(c) > 0x7F)
    # Dates are written by intl (weekdays, months, "年", "曜日"…).
    langs = set(out) - {'dart'}
    for path in glob.glob(os.path.join(ROOT, '.tooling', 'pub-cache', 'hosted', 'pub.dev', 'intl-*', 'lib')):
        for name in ('date_symbol_data_local.dart', 'date_time_patterns.dart'):
            text = open(os.path.join(path, name), encoding='utf-8').read()
            # Sections start with  "xx": new DateSymbols(  or  'xx': const {
            parts = re.split(r'''\n\s*["']([a-z]{2,3}(?:_[A-Za-z]+)?)["']:\s*(?:new DateSymbols\(|const \{)''', text)
            for i in range(1, len(parts), 2):
                lang = parts[i].split('_')[0]
                if lang in langs:
                    out[lang].update(c for c in parts[i + 1] if ord(c) > 0x7F)
    return out


def source(path):
    local = os.path.join(SRC, os.path.basename(path))
    if not os.path.exists(local):
        os.makedirs(SRC, exist_ok=True)
        url = BASE + path.replace('[', '%5B').replace(']', '%5D')
        print('download', url)
        urllib.request.urlretrieve(url, local)
    return local


def main():
    by_lang = used_chars()
    chars = set().union(*by_lang.values())
    covered = set(TTFont(os.path.join(OUT, 'Inter.ttf')).getBestCmap())
    for family, (path, blocks, picks) in FONTS.items():
        font = TTFont(source(path))
        # One width only (the regular one); the weight axis stays.
        # The weights of the app only (400 to 700): less data to vary.
        if 'fvar' in font:
            limits = {'wght': (400, 700)}
            if any(a.axisTag == 'wdth' for a in font['fvar'].axes):
                limits['wdth'] = 100
            font = instancer.instantiateVariableFont(font, limits)
            # Reloaded: the subsetter wants consistent tables.
            buf = io.BytesIO()
            font.save(buf)
            buf.seek(0)
            font = TTFont(buf)
        cmap = set(font.getBestCmap())
        picked = {ord(c) for lang, cs in by_lang.items() for c in cs if picks and picks(c, lang)}
        wanted = (blocks | picked) & cmap
        options = subset.Options()
        options.layout_features = ['*']  # shaping of Arabic and Indic scripts
        options.name_IDs = ['*']
        options.notdef_outline = True
        options.glyph_names = False
        sub = subset.Subsetter(options)
        sub.populate(unicodes=wanted)
        sub.subset(font)
        target = os.path.join(OUT, f'{family}-Lubio.ttf')
        font.save(target)
        covered |= set(font.getBestCmap())
        print(f'{family}: {len(wanted)} characters, {os.path.getsize(target) // 1024} KB')
    # License of the Noto fonts, next to the others.
    lic = os.path.join(OUT, 'OFL-Noto.txt')
    if not os.path.exists(lic):
        urllib.request.urlretrieve(BASE + 'notosansarabic/OFL.txt', lic)
    missing = sorted(c for c in chars if ord(c) not in covered and ord(c) not in FORMAT)
    if missing:
        print('not covered:', ' '.join(f'U+{ord(c):04X}' for c in missing))
    # Ranges of every character the bundled fonts can draw (for the test).
    ranges, start, prev = [], None, None
    for cp in sorted(covered):
        if start is None:
            start = prev = cp
        elif cp == prev + 1:
            prev = cp
        else:
            ranges.append((start, prev))
            start = prev = cp
    ranges.append((start, prev))
    with open(os.path.join(ROOT, 'test', 'font_coverage.txt'), 'w', encoding='utf-8', newline='\n') as f:
        f.write('# Generated by tool/make_fonts.py: characters drawn by the bundled fonts.\n')
        for a, b in ranges:
            f.write(f'{a:X}-{b:X}\n' if a != b else f'{a:X}\n')


if __name__ == '__main__':
    main()
