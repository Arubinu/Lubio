// SPDX-License-Identifier: GPL-3.0-or-later
//
// Every character of the translations is drawn by a font of the app (Inter
// or the cut-down Noto fonts), never by the system or a download.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:lubio/l10n/l10n.dart';

void main() {
  test('the bundled fonts cover every translated text', () async {
    final covered = <int>{};
    for (final line in File('test/font_coverage.txt').readAsLinesSync()) {
      if (line.startsWith('#') || line.isEmpty) continue;
      final parts = line.split('-').map((h) => int.parse(h, radix: 16)).toList();
      for (var c = parts.first; c <= parts.last; c++) {
        covered.add(c);
      }
    }
    final missing = <String>{};
    void check(String where, String text) {
      for (final rune in text.runes) {
        if (rune > 0x7F && !covered.contains(rune)) missing.add('$where U+${rune.toRadixString(16).toUpperCase()}');
      }
    }

    for (final f in Directory('lib/l10n').listSync().whereType<File>().where((f) => f.path.endsWith('.arb'))) {
      final json = jsonDecode(f.readAsStringSync()) as Map<String, Object?>;
      for (final e in json.entries) {
        if (!e.key.startsWith('@') && e.value is String) check(f.uri.pathSegments.last, e.value! as String);
      }
    }
    for (final name in languageNames.values) {
      check('languageNames', name);
    }
    // Dates written by intl: weekdays, months, patterns.
    for (final code in translatedLanguages) {
      await initializeDateFormatting(code);
      for (var i = 0; i < 12; i++) {
        final d = DateTime(2026, 1 + i, 1 + i);
        for (final f in [DateFormat.yMMMMEEEEd(code), DateFormat.MMMEd(code), DateFormat.E(code), DateFormat.Hm(code)]) {
          check('$code dates', f.format(d));
        }
      }
    }
    expect(missing, isEmpty, reason: 'run: python tool/make_fonts.py');
  });
}
