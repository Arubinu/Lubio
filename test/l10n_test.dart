// SPDX-License-Identifier: GPL-3.0-or-later
//
// Translations and locale-aware formatting.

import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lubio/core/format/format.dart';
import 'package:lubio/core/model/journal.dart';
import 'package:lubio/features/journal/journal_view.dart';
import 'package:lubio/l10n/l10n.dart';

Map<String, Object?> _arb(String locale) =>
    jsonDecode(File('lib/l10n/app_$locale.arb').readAsStringSync()) as Map<String, Object?>;

/// Placeholders of a message; the branches of a plural (`=1{…}`,
/// `few{…}`…) are not placeholders.
Set<String> _placeholders(String text) => {
  for (final m in RegExp(r'(?<!=\d|=\d\d|zero|one|two|few|many|other)\{(\w+)[,}]').allMatches(text)) m.group(1)!,
};

void main() {
  group('ARB files', () {
    final fr = _arb('fr');
    final en = _arb('en');
    final keys = fr.keys.where((k) => !k.startsWith('@')).toSet();

    final files = {
      for (final f in Directory('lib/l10n').listSync())
        if (RegExp(r'app_(\w+)\.arb$').firstMatch(f.path) case final m?) m.group(1)!,
    };

    test('the list of languages matches the ARB files, each has a name', () {
      expect(translatedLanguages.toSet(), files);
      for (final code in files) {
        expect(languageNames[code], isNotNull, reason: code);
      }
    });

    for (final code in files.difference({'fr'})) {
      test('$code: exactly the French keys, no empty text, same placeholders', () {
        final t = _arb(code);
        expect(t['@@locale'], code);
        expect(t.keys.where((k) => !k.startsWith('@')).toSet(), keys);
        for (final k in keys) {
          final f = fr[k]! as String, x = t[k]! as String;
          expect(x.trim(), isNotEmpty, reason: '$code $k');
          expect(_placeholders(x), _placeholders(f), reason: '$code $k');
        }
      });
    }

    test('English texts are translated (no French left)', () {
      final french = RegExp(r"[éèàùç]|\b(le|la|les|des|une|pour|avec|votre)\b");
      const allowed = {'@@locale', 'appTitle'};
      for (final k in keys.difference(allowed)) {
        expect(french.hasMatch(en[k]! as String), isFalse, reason: '$k: ${en[k]}');
      }
    });

    test('every journal tag has a label in both languages', () {
      for (final locale in supportedLocales) {
        final l = lookupL10n(locale);
        for (final tag in journalTags) {
          expect(journalTagLabel(l, tag), isNot(tag), reason: '$locale $tag');
        }
      }
    });
  });

  group('locale', () {
    test('system language when supported, English otherwise', () {
      expect(resolveLocale('system', const Locale('fr', 'BE')), const Locale('fr'));
      expect(resolveLocale('system', const Locale('xx')), const Locale('en'));
      expect(resolveLocale('fr', const Locale('en')), const Locale('fr'));
      expect(resolveLocale('en', const Locale('fr')), const Locale('en'));
    });

    test('plurals', () {
      final fr = lookupL10n(const Locale('fr'));
      final en = lookupL10n(const Locale('en'));
      expect(fr.coversDays(1), 'Couvre 1 jour');
      expect(fr.coversDays(5), 'Couvre 5 jours');
      expect(en.coversDays(1), 'Covers 1 day');
      expect(en.coversDays(5), 'Covers 5 days');
    });
  });

  group('format', () {
    final d = DateTime(2026, 12, 1, 9, 5); // a Tuesday

    test('French', () async {
      await applyLocale(const Locale('fr'));
      expect(longDate(d), 'Mardi 1 déc.');
      expect(inlineDate(d), 'mardi 1 déc.');
      expect(weekdayInitial(d), 'M');
      expect(monthName(d), 'décembre');
      expect(decimal(92.34), '92,3');
    });

    test('English', () async {
      await applyLocale(const Locale('en'));
      expect(longDate(d), 'Tuesday, Dec 1');
      expect(inlineDate(d), 'Tuesday, Dec 1');
      expect(weekdayInitial(d), 'T');
      expect(monthName(d), 'December');
      expect(decimal(92.34), '92.3');
    });

    test('times and durations are the same in both languages', () {
      expect(hhmm(d), '09:05');
      expect(minutesLabel(18 * 60 + 30), '18:30');
      expect(durationLabel(const Duration(minutes: 45)), '45 min');
      expect(durationLabel(const Duration(minutes: 120)), '2 h');
      expect(durationLabel(const Duration(minutes: 165)), '2 h 45');
    });
  });
}
