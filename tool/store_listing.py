# SPDX-License-Identifier: GPL-3.0-or-later
"""Images of the store listing (F-Droid, IzzyOnDroid): python tool/store_listing.py

Copies the screenshots from test/goldens/ (refresh them first with
`LUBIO_SCREENSHOTS=1 ./tool/flutter.sh test test/screenshots_test.dart
--update-goldens`), the icon, and draws the feature graphic. The texts are
in fastlane/metadata/android/<locale>/*.txt and are edited by hand.
"""

import os
import shutil
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
META = os.path.join(ROOT, 'fastlane', 'metadata', 'android')
GOLDENS = os.path.join(ROOT, 'test', 'goldens')

SCREENSHOTS = {
    'fr-FR': ['dark_focus', 'dark_plaquette', 'light_focus', 'dark_protocol_details', 'dark_regularity', 'light_journal_editor', 'dark_privacy'],
    'en-US': ['en_dark_focus', 'en_dark_blister', 'en_light_focus', 'en_dark_protocols', 'en_dark_regularity', 'en_dark_journal', 'en_light_settings'],
}


def feature_graphic(path):
    """1024 x 500: icon and name on the app background."""
    img = Image.new('RGB', (1024, 500), (13, 14, 17))
    d = ImageDraw.Draw(img)
    # Soft lime glow, as on the Focus card.
    glow = Image.new('L', (1024, 500), 0)
    ImageDraw.Draw(glow).ellipse([-150, -250, 620, 450], fill=46)
    glow = glow.filter(ImageFilter.GaussianBlur(90))
    img.paste((200, 241, 105), (0, 0), glow)
    icon = Image.open(os.path.join(ROOT, 'assets', 'launcher', 'lubio.png')).convert('RGBA').resize((220, 220), Image.LANCZOS)
    img.paste(icon, (130, 140), icon)
    font = ImageFont.truetype(os.path.join(ROOT, 'assets', 'fonts', 'SpaceGrotesk.ttf'), 150)
    try:
        font.set_variation_by_name('Bold')
    except (OSError, ValueError):
        pass  # not a variable font
    d.text((400, 250), 'Lubio', font=font, fill=(244, 245, 247), anchor='lm')
    img.save(path, optimize=True)


def main():
    for locale, names in SCREENSHOTS.items():
        images = os.path.join(META, locale, 'images')
        shots = os.path.join(images, 'phoneScreenshots')
        if os.path.isdir(shots):
            shutil.rmtree(shots)
        os.makedirs(shots)
        for i, name in enumerate(names, 1):
            shutil.copyfile(os.path.join(GOLDENS, f'{name}.png'), os.path.join(shots, f'{i}.png'))
        shutil.copyfile(os.path.join(ROOT, 'web', 'icons', 'Icon-512.png'), os.path.join(images, 'icon.png'))
        feature_graphic(os.path.join(images, 'featureGraphic.png'))
    print('ok')


if __name__ == '__main__':
    main()
