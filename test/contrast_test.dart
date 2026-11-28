// SPDX-License-Identifier: GPL-3.0-or-later
//
// Text colours of both themes against their backgrounds: WCAG AA (4.5:1 for
// body text). Computed from the tokens, so it does not depend on how a
// screenshot is sampled.

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:lubio/app/theme.dart';
import 'package:material_ui/material_ui.dart';

double _luminance(Color c) {
  double ch(double v) => v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

double contrast(Color a, Color b) {
  final la = _luminance(a), lb = _luminance(b);
  return (max(la, lb) + 0.05) / (min(la, lb) + 0.05);
}

void main() {
  for (final k in [LubioTokens.lightTokens(), LubioTokens.darkTokens()]) {
    final mode = k.dark ? 'dark' : 'light';
    final backgrounds = {
      'app': k.app,
      'card': k.card,
      'inner': k.inner,
      'chip on card': Color.alphaBlend(k.chip, k.card),
    };
    final texts = {
      'text': k.text,
      'textSecondary': k.textSecondary,
      'textMuted': k.textMuted,
      'accentText': k.accentText,
      'mandarin': k.mandarin,
    };
    for (final bg in backgrounds.entries) {
      for (final fg in texts.entries) {
        test('$mode: ${fg.key} on ${bg.key} >= 4.5', () {
          expect(contrast(fg.value, bg.value), greaterThanOrEqualTo(4.5));
        });
      }
    }
  }
}
