# SPDX-License-Identifier: GPL-3.0-or-later
"""Writes README.md (English) and README.<lang>.md for every language of the app.

    python -X utf8 tool/make_readmes.py

Sources:
- tool/readme/template.md: the layout, shared by every language;
- tool/readme/<lang>.json: the texts of the README;
- lib/l10n/app_<lang>.arb: the app's own words ({arb:key}), so the README
  speaks like the app.
The screens come from tool/make_readme_assets.py.
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
README = ROOT / 'tool' / 'readme'
# Address of the GitHub Pages site (presentation page, web app in /app/).
SITE = 'https://arubinu.github.io/lubio/'
RTL = {'ar', 'fa', 'ur'}
DEFAULT = 'en'
# End of sentence, where it is not '.'.
FULL_STOP = {'ja': '。', 'zh': '。', 'hi': '।', 'bn': '।', 'ur': '۔'}


def languages():
    """(code, native name) in the order of the app's language list."""
    text = (ROOT / 'lib' / 'l10n' / 'l10n.dart').read_text(encoding='utf-8')
    names = dict(re.findall(r"^  '(\w+)': '([^']+)',$", text, re.M))
    line = next(l for l in text.splitlines() if l.startswith('const translatedLanguages'))
    codes = re.findall(r"'(\w+)'", line)
    # English first: it is README.md, the one GitHub shows.
    codes = ['en'] + [c for c in codes if c != 'en']
    return [(c, names[c]) for c in codes]


def filename(code):
    return 'README.md' if code == DEFAULT else f'README.{code}.md'


def main():
    langs = languages()
    template = (README / 'template.md').read_text(encoding='utf-8')
    english = json.loads((README / 'en.json').read_text(encoding='utf-8'))
    missing = []
    for code, _ in langs:
        path = README / f'{code}.json'
        if not path.is_file():
            missing.append(code)
            continue
        texts = json.loads(path.read_text(encoding='utf-8'))
        absent = sorted(set(english) - set(texts))
        if absent:
            sys.exit(f'{path.name}: missing {", ".join(absent)}')
        targets = sorted(re.findall(r'\]\(([^)]+)\)', ''.join(texts.values())))
        if targets != sorted(re.findall(r'\]\(([^)]+)\)', ''.join(english.values()))):
            sys.exit(f'{path.name}: links differ from en.json')
        # Text after "Title: " starts with a capital, like the app's own sentences.
        for key in texts:
            if key.startswith(('f_', 'i_')):
                texts[key] = texts[key][:1].upper() + texts[key][1:]
        arb = json.loads((ROOT / 'lib' / 'l10n' / f'app_{code}.arb').read_text(encoding='utf-8'))
        stop = FULL_STOP.get(code, '.')
        supply = arb['supplyAlertsTitle'].rstrip()
        if not supply.endswith(('.', stop)):
            supply += stop
        links = ' · '.join(
            f'**{name}**' if c == code else f'[{name}]({filename(c)})' for c, name in langs
        )
        values = {
            **texts,
            'code': code,
            'dir': 'rtl' if code in RTL else 'ltr',
            'language_links': links,
            'languages_count': str(len(langs)),
            'webapp': SITE + 'app/',
            'site': SITE,
            'supply': supply,
        }

        def fill(match):
            key = match.group(1)
            if key.startswith('arb:'):
                return arb[key[4:]]
            return values[key]

        # Texts may hold {webapp} and the like: two passes.
        out = re.sub(r'\{([a-z_]+|arb:\w+)\}', fill, template)
        out = re.sub(r'\{([a-z_]+)\}', fill, out)
        if stop == '。':
            # No space between sentences in Chinese and Japanese.
            out = out.replace('。 ', '。')
        (ROOT / filename(code)).write_text(out, encoding='utf-8', newline='\n')
    if missing:
        sys.exit(f'no README text for: {", ".join(missing)} (copy tool/readme/en.json)')
    print(len(langs), 'READMEs')


if __name__ == '__main__':
    main()
