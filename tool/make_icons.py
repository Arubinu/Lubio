# SPDX-License-Identifier: GPL-3.0-or-later
"""Draws every icon of Lubio (needs Pillow): python tool/make_icons.py

- Launcher icons: Lubio (a pill with a check: "taken"), and the discreet
  ones (agenda, notes, weather, calculator), as Android adaptive icons
  (background colour + foreground + monochrome for themed icons) and legacy
  PNGs.
- Their previews for the in-app picker (assets/launcher/).
- Notification small icons (white silhouettes): the pill, and a neutral
  bell used when the app is disguised.
- Web app icons and favicon.
"""

import os
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RES = os.path.join(ROOT, 'android', 'app', 'src', 'main', 'res')
FONT = os.path.join(ROOT, 'assets', 'fonts', 'SpaceGrotesk.ttf')
S = 1024  # drawing size of a 108 dp adaptive layer
SS = 2    # supersampling

INK = (13, 14, 17, 255)
LIME = (200, 241, 105, 255)
WHITE = (255, 255, 255, 255)


def canvas():
    return Image.new('RGBA', (S * SS, S * SS), (0, 0, 0, 0))


def p(v):
    """Coordinate on the 1024 grid -> supersampled pixels."""
    return int(v * SS)


def box(x0, y0, x1, y1):
    return [p(x0), p(y0), p(x1), p(y1)]


def finish(img):
    return img.resize((S, S), Image.LANCZOS)


# --------------------------------------------------------------- foregrounds
# The safe zone of an adaptive icon is the centre circle of 66/108 of the
# layer: drawings stay within ~ 300..724.

def fg_lubio(mono=False):
    """A scored tablet with a "taken" badge."""
    img = canvas()
    d = ImageDraw.Draw(img)
    clear = (0, 0, 0, 0)
    d.ellipse(box(300, 300, 700, 700), fill=WHITE if mono else LIME)
    if not mono:
        hl = Image.new('RGBA', img.size, (0, 0, 0, 0))
        ImageDraw.Draw(hl).ellipse(box(360, 345, 520, 455), fill=(255, 255, 255, 80))
        img = Image.alpha_composite(img, hl)
        d = ImageDraw.Draw(img)
    # Score line, tilted.
    d.line([(p(372), p(590)), (p(628), p(410))], fill=clear if mono else (150, 190, 60, 255), width=p(26))
    # Badge: ring of the background colour, then the check.
    d.ellipse(box(540, 540, 760, 760), fill=clear if mono else INK)
    d.ellipse(box(566, 566, 734, 734), fill=WHITE)
    check = [(608, 652), (640, 684), (694, 622)]
    d.line([(p(x), p(y)) for x, y in check], fill=clear if mono else INK, width=p(26), joint='curve')
    for x, y in (check[0], check[-1]):
        d.ellipse(box(x - 13, y - 13, x + 13, y + 13), fill=clear if mono else INK)
    return finish(img)


def fg_agenda(mono=False):
    img = canvas()
    d = ImageDraw.Draw(img)
    page = WHITE if not mono else WHITE
    d.rounded_rectangle(box(312, 322, 712, 712), radius=p(56), fill=page)
    if mono:
        d.rounded_rectangle(box(312, 322, 712, 430), radius=p(56), fill=WHITE)
        d.rectangle(box(352, 470, 672, 680), fill=(0, 0, 0, 0))
    else:
        d.rounded_rectangle(box(312, 322, 712, 440), radius=p(56), fill=(234, 67, 53, 255))
        d.rectangle(box(312, 400, 712, 440), fill=(234, 67, 53, 255))
        font = ImageFont.truetype(FONT, p(210))
        d.text((p(512), p(585)), '17', font=font, fill=(60, 64, 67, 255), anchor='mm')
    for x in (400, 624):
        d.rounded_rectangle(box(x - 18, 292, x + 18, 360), radius=p(18), fill=(95, 99, 104, 255) if not mono else WHITE)
    return finish(img)


def fg_notes(mono=False):
    img = canvas()
    d = ImageDraw.Draw(img)
    d.rounded_rectangle(box(330, 300, 694, 724), radius=p(40), fill=WHITE)
    line = (0, 0, 0, 0) if mono else (176, 190, 197, 255)
    for i, y in enumerate((420, 490, 560, 630)):
        d.rounded_rectangle(box(380, y - 12, 644 if i < 3 else 540, y + 12), radius=p(12), fill=line)
    return finish(img)


def fg_weather(mono=False):
    img = canvas()
    d = ImageDraw.Draw(img)
    sun = WHITE if mono else (255, 202, 40, 255)
    d.ellipse(box(470, 300, 690, 520), fill=sun)
    cloud = WHITE
    if mono:
        # One colour: the cloud alone reads better.
        d.ellipse(box(470, 300, 690, 520), fill=(0, 0, 0, 0))
    for e in ((330, 470, 530, 670), (440, 410, 660, 630), (560, 500, 720, 660)):
        d.ellipse(box(*e), fill=cloud)
    d.rounded_rectangle(box(330, 560, 720, 690), radius=p(65), fill=cloud)
    return finish(img)


def fg_calc(mono=False):
    img = canvas()
    d = ImageDraw.Draw(img)
    d.rounded_rectangle(box(342, 292, 682, 732), radius=p(48), fill=WHITE if mono else (232, 234, 237, 255))
    hole = (0, 0, 0, 0)
    d.rounded_rectangle(box(378, 330, 646, 420), radius=p(18), fill=hole if mono else (60, 64, 67, 255))
    for row in range(3):
        for col in range(3):
            x = 378 + col * 92
            y = 450 + row * 92
            orange = col == 2 and row == 2
            fill = hole if mono else ((255, 138, 76, 255) if orange else (154, 160, 166, 255))
            d.rounded_rectangle(box(x, y, x + 76, y + 76), radius=p(16), fill=fill)
    return finish(img)


ICONS = [
    # name, background, foreground
    ('lubio', '#0D0E11', fg_lubio),
    ('agenda', '#F1F3F4', fg_agenda),
    ('notes', '#FFC94D', fg_notes),
    ('weather', '#3D8BFD', fg_weather),
    ('calc', '#2B2F36', fg_calc),
]

DENSITIES = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}


def hex_rgba(h):
    h = h.lstrip('#')
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


def full_icon(bg, fg, size, rounded=True):
    """Background + foreground, cropped to the visible 72/108 and masked."""
    layer = Image.new('RGBA', (S, S), hex_rgba(bg))
    layer = Image.alpha_composite(layer, fg)
    inset = int(S * 18 / 108)
    layer = layer.crop((inset, inset, S - inset, S - inset)).resize((size * 4, size * 4), Image.LANCZOS)
    mask = Image.new('L', layer.size, 0)
    md = ImageDraw.Draw(mask)
    if rounded:
        md.rounded_rectangle([0, 0, layer.size[0] - 1, layer.size[1] - 1], radius=int(layer.size[0] * 0.23), fill=255)
    else:
        md.rectangle([0, 0, layer.size[0], layer.size[1]], fill=255)
    out = Image.new('RGBA', layer.size, (0, 0, 0, 0))
    out.paste(layer, (0, 0), mask)
    return out.resize((size, size), Image.LANCZOS)


def save(img, *path):
    full = os.path.join(*path)
    os.makedirs(os.path.dirname(full), exist_ok=True)
    img.save(full, optimize=True)


def main():
    colors = ['<?xml version="1.0" encoding="utf-8"?>', '<resources>']
    for name, bg, draw in ICONS:
        fg = draw()
        mono = draw(mono=True)
        res = f'ic_launcher_{name}'
        colors.append(f'    <color name="{res}_bg">{bg}</color>')
        for dens, k in DENSITIES.items():
            layer = int(108 * k)
            save(fg.resize((layer, layer), Image.LANCZOS), RES, f'mipmap-{dens}', f'{res}_fg.png')
            save(mono.resize((layer, layer), Image.LANCZOS), RES, f'mipmap-{dens}', f'{res}_mono.png')
            save(full_icon(bg, fg, int(48 * k)), RES, f'mipmap-{dens}', f'{res}.png')
        xml = (
            '<?xml version="1.0" encoding="utf-8"?>\n'
            '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
            f'    <background android:drawable="@color/{res}_bg"/>\n'
            f'    <foreground android:drawable="@mipmap/{res}_fg"/>\n'
            f'    <monochrome android:drawable="@mipmap/{res}_mono"/>\n'
            '</adaptive-icon>\n'
        )
        os.makedirs(os.path.join(RES, 'mipmap-anydpi-v26'), exist_ok=True)
        with open(os.path.join(RES, 'mipmap-anydpi-v26', f'{res}.xml'), 'w', encoding='utf-8', newline='\n') as f:
            f.write(xml)
        # Preview for the picker in the app.
        save(full_icon(bg, fg, 192), ROOT, 'assets', 'launcher', f'{name}.png')
        if name == 'lubio':
            web = os.path.join(ROOT, 'web')
            save(full_icon(bg, fg, 192), web, 'icons', 'Icon-192.png')
            save(full_icon(bg, fg, 512), web, 'icons', 'Icon-512.png')
            save(full_icon(bg, fg, 192, rounded=False), web, 'icons', 'Icon-maskable-192.png')
            save(full_icon(bg, fg, 512, rounded=False), web, 'icons', 'Icon-maskable-512.png')
            save(full_icon(bg, fg, 48), web, 'favicon.png')
    colors.append('</resources>')
    with open(os.path.join(RES, 'values', 'launcher_colors.xml'), 'w', encoding='utf-8', newline='\n') as f:
        f.write('\n'.join(colors) + '\n')

    # Notification small icons: white on transparent, 24 dp.
    for name, draw in (('ic_stat_lubio', stat_pill), ('ic_stat_neutral', stat_bell)):
        big = draw()
        for dens, k in DENSITIES.items():
            save(big.resize((int(24 * k), int(24 * k)), Image.LANCZOS), RES, f'drawable-{dens}', f'{name}.png')

    # The default Flutter icon is replaced.
    for dens in DENSITIES:
        old = os.path.join(RES, f'mipmap-{dens}', 'ic_launcher.png')
        if os.path.exists(old):
            os.remove(old)


def stat_pill():
    img = Image.new('RGBA', (384, 384), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([32, 32, 352, 352], fill=WHITE)
    d.line([(90, 270), (294, 114)], fill=(0, 0, 0, 0), width=34)
    return img


def stat_bell():
    img = Image.new('RGBA', (384, 384), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.pieslice([82, 56, 302, 300], 180, 360, fill=WHITE)
    d.rectangle([82, 176, 302, 280], fill=WHITE)
    d.rounded_rectangle([46, 266, 338, 302], radius=18, fill=WHITE)
    d.ellipse([156, 300, 228, 352], fill=WHITE)
    d.ellipse([170, 30, 214, 74], fill=WHITE)
    return img


if __name__ == '__main__':
    main()
