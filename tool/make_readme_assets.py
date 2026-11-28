# SPDX-License-Identifier: GPL-3.0-or-later
"""Images of the READMEs and of the repository, from the app itself.

- docs/assets/screens/<lang>-<screen>.webp: the screens shown by each
  README, from test/goldens/readme_<lang>_<screen>.png:
    LUBIO_SCREENSHOTS=1 ./tool/flutter.sh test test/screenshots_test.dart \
      --plain-name readme_ --update-goldens
- docs/assets/social-preview.png: 1280 x 640 card shown when the repository
  is shared (Settings -> General -> Social preview).

    python -X utf8 tool/make_readme_assets.py      (needs Pillow)
"""
import pathlib
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / 'tool'))
GOLDENS = ROOT / 'test' / 'goldens'
OUT = ROOT / 'docs' / 'assets'
SCREENS = ('focus', 'blister', 'journal', 'regularity')
WIDTH = 360

BG = (13, 14, 17)
RAISED = (30, 32, 39)
TEXT = (244, 245, 247)
MUTED = (154, 156, 166)
LIME = (200, 241, 105)


def languages():
    text = (ROOT / 'lib' / 'l10n' / 'l10n.dart').read_text(encoding='utf-8')
    line = next(l for l in text.splitlines() if l.startswith('const translatedLanguages'))
    return [c.strip(" '") for c in line.split('[')[1].split(']')[0].split(',')]


def phone(golden, width, radius):
    """Top of a golden, cropped to a phone screen, with rounded corners."""
    im = Image.open(golden).convert('RGB')
    w, h = im.size
    im = im.crop((0, 0, w, min(h, w * 2532 // 1170)))
    im = im.resize((width, im.height * width // w), Image.LANCZOS)
    mask = Image.new('L', (im.width * 4, im.height * 4), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, mask.width - 1, mask.height - 1), radius * 4, fill=255)
    out = im.convert('RGBA')
    out.putalpha(mask.resize(im.size, Image.LANCZOS))
    # Hairline border, as on the site.
    ImageDraw.Draw(out).rounded_rectangle((0, 0, out.width - 1, out.height - 1), radius, outline=(255, 255, 255, 28))
    return out


def font(name, size, weight):
    f = ImageFont.truetype(str(ROOT / 'assets' / 'fonts' / name), size)
    try:
        axes = f.get_variation_axes()
        f.set_variation_by_axes([weight if a.get('name') in (b'Weight', 'Weight') else a['default'] for a in axes])
    except OSError:
        pass
    return f


def screens():
    dest = OUT / 'screens'
    dest.mkdir(parents=True, exist_ok=True)
    total = 0
    for code in languages():
        for screen in SCREENS:
            golden = GOLDENS / f'readme_{code}_{screen}.png'
            path = dest / f'{code}-{screen}.webp'
            phone(golden, WIDTH, 26).save(path, 'WEBP', quality=80, method=6)
            total += path.stat().st_size
    print('screens', total // 1024, 'KB')


def social_preview():
    s = 2  # drawn at twice the size, then reduced: smooth edges
    W, H = 1280 * s, 640 * s
    card = Image.new('RGBA', (W, H), BG + (255,))

    # A faint lime glow behind the phones.
    glow = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse((W * 0.52, -H * 0.25, W * 1.15, H * 1.05), fill=LIME + (34,))
    card.alpha_composite(glow.filter(ImageFilter.GaussianBlur(160 * s)))

    # Two phones: the pack behind, the main screen in front.
    def place(golden, width, x, y):
        p = phone(golden, width * s, 34 * s)
        shadow = Image.new('RGBA', (W, H), (0, 0, 0, 0))
        ImageDraw.Draw(shadow).rounded_rectangle((x, y + 30 * s, x + p.width, y + p.height), 34 * s, fill=(0, 0, 0, 150))
        card.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(30 * s)))
        card.alpha_composite(p, (x, y))

    place(GOLDENS / 'readme_en_blister.png', 280, 1000 * s, 92 * s)
    place(GOLDENS / 'readme_en_focus.png', 300, 770 * s, 52 * s)

    d = ImageDraw.Draw(card)
    grotesk = lambda size, w=600: font('SpaceGrotesk.ttf', size * s, w)
    inter = lambda size, w=400: font('Inter.ttf', size * s, w)

    # The notification, overlapping the front phone.
    nx, ny, nw, nh = 600 * s, 300 * s, 330 * s, 132 * s
    shadow = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((nx, ny + 16 * s, nx + nw, ny + nh + 10 * s), 24 * s, fill=(0, 0, 0, 170))
    card.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(22 * s)))
    d = ImageDraw.Draw(card)
    d.rounded_rectangle((nx, ny, nx + nw, ny + nh), 24 * s, fill=RAISED)
    d.rounded_rectangle((nx + 18 * s, ny + 18 * s, nx + 36 * s, ny + 36 * s), 5 * s, fill=LIME)
    d.text((nx + 46 * s, ny + 27 * s), 'Lubio  ·  now', font=inter(15, 500), fill=MUTED, anchor='lm')
    d.text((nx + 18 * s, ny + 60 * s), 'Time for: Pill', font=inter(19, 600), fill=TEXT, anchor='lm')
    bw = (nw - 18 * s * 2 - 10 * s) // 2
    by = ny + 82 * s
    d.rounded_rectangle((nx + 18 * s, by, nx + 18 * s + bw, by + 34 * s), 12 * s, fill=LIME)
    d.text((nx + 18 * s + bw // 2, by + 17 * s), 'Taken ✓', font=inter(16, 650), fill=BG, anchor='mm')
    x2 = nx + 18 * s + bw + 10 * s
    d.rounded_rectangle((x2, by, x2 + bw, by + 34 * s), 12 * s, fill=(46, 48, 56))
    d.text((x2 + bw // 2, by + 17 * s), '+15 min', font=inter(16, 650), fill=TEXT, anchor='mm')

    # Text, left.
    x = 80 * s
    icon = Image.open(ROOT / 'web' / 'icons' / 'Icon-512.png').convert('RGBA').resize((64 * s, 64 * s), Image.LANCZOS)
    card.alpha_composite(icon, (x, 82 * s))
    d.text((x + 82 * s, 114 * s), 'Lubio', font=grotesk(46, 600), fill=TEXT, anchor='lm')
    # Space Grotesk has no check mark: Inter draws it.
    head = grotesk(64, 600)
    d.text((x, 250 * s), 'Taken ', font=head, fill=TEXT, anchor='ls')
    cx = x + d.textlength('Taken ', font=head)
    d.text((cx, 250 * s), '✓', font=inter(60, 700), fill=LIME, anchor='ls')
    d.text((cx + d.textlength('✓', font=inter(60, 700)), 250 * s), ',', font=head, fill=TEXT, anchor='ls')
    d.text((x, 322 * s), 'right from the', font=grotesk(64, 600), fill=MUTED, anchor='ls')
    d.text((x, 394 * s), 'notification.', font=grotesk(64, 600), fill=MUTED, anchor='ls')
    d.text((x, 454 * s), 'Pill and treatment reminders', font=inter(26), fill=TEXT, anchor='ls')
    d.text((x, 490 * s), 'for Android and the web.', font=inter(26), fill=TEXT, anchor='ls')
    d.text((x, 566 * s), 'Free software  ·  No account  ·  No server  ·  No ads', font=inter(19, 500), fill=LIME, anchor='ls')

    OUT.mkdir(parents=True, exist_ok=True)
    out = card.resize((1280, 640), Image.LANCZOS).convert('RGB')
    path = OUT / 'social-preview.png'
    out.save(path, optimize=True)
    print('social-preview.png', path.stat().st_size // 1024, 'KB')


if __name__ == '__main__':
    screens()
    social_preview()
