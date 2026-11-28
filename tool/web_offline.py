# SPDX-License-Identifier: GPL-3.0-or-later
"""After `flutter build web`: fills the version and the start-up files of
build/web/lubio_sw.js (offline mode). The version is a hash of every file,
so each new build is picked up by the browsers that installed Lubio.

    python tool/web_offline.py [build/web]
"""
import hashlib
import json
import pathlib
import sys

out = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else 'build/web')
sw = out / 'lubio_sw.js'

h = hashlib.sha256()
for f in sorted(p for p in out.rglob('*') if p.is_file() and p != sw):
    h.update(f.relative_to(out).as_posix().encode())
    h.update(hashlib.sha256(f.read_bytes()).digest())
version = h.hexdigest()[:16]

# The app itself (main.dart.wasm or main.dart.js, depending on the browser)
# and its engine are kept once loaded (lubio_offline.js).
shell = ['./', 'index.html', 'flutter_bootstrap.js', 'flutter.js', 'manifest.json',
         'favicon.png', 'lubio_vault.js', 'lubio_offline.js', 'icons/Icon-192.png', 'icons/Icon-512.png',
         'assets/FontManifest.json', 'assets/AssetManifest.bin', 'assets/AssetManifest.bin.json',
         'assets/fonts/MaterialIcons-Regular.otf']
# Script fonts (Noto) only when a language needs them: kept once used.
shell += sorted(p.relative_to(out).as_posix() for p in (out / 'assets' / 'assets').rglob('*')
                if p.is_file() and not p.name.startswith('Noto'))
shell = [s for s in shell if s == './' or (out / s).is_file()]

text = sw.read_text(encoding='utf-8')
assert '__VERSION__' in text and '__SHELL__' in text, 'lubio_sw.js already filled'
text = text.replace('__VERSION__', version).replace('__SHELL__', json.dumps(shell, indent=2))
sw.write_text(text, encoding='utf-8', newline='\n')
print(f'lubio_sw.js: version {version}, {len(shell)} start-up files')
