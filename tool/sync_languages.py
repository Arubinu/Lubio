# SPDX-License-Identifier: GPL-3.0-or-later
"""Lists the translated languages (lib/l10n/app_*.arb) in lib/l10n/l10n.dart:
python tool/sync_languages.py  (French and English first)."""

import os
import re

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
L10N = os.path.join(ROOT, 'lib', 'l10n')

codes = sorted(m.group(1) for f in os.listdir(L10N) if (m := re.fullmatch(r'app_(\w+)\.arb', f)))
codes = ['fr', 'en'] + [c for c in codes if c not in ('fr', 'en')]
path = os.path.join(L10N, 'l10n.dart')
s = open(path, encoding='utf-8').read()
line = 'const translatedLanguages = [' + ', '.join(f"'{c}'" for c in codes) + '];'
s = re.sub(r'const translatedLanguages = \[[^\]]*\];', line, s)
open(path, 'w', encoding='utf-8', newline='\n').write(s)
print(line)
