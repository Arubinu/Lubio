// SPDX-License-Identifier: GPL-3.0-or-later
//
// CSV export: one line per planned dose, on-demand dose and journal entry.

import 'dart:convert';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lubio/core/intake/intake_store.dart';
import 'package:lubio/core/model/journal.dart';
import 'package:lubio/core/model/treatment.dart';
import 'package:lubio/features/export/csv_export.dart';
import 'package:lubio/features/export/pdf_report.dart';
import 'package:lubio/l10n/l10n.dart';

void main() {
  test('a name or a note written like a formula stays text', () {
    final l = lookupL10n(const Locale('en'));
    final t = Treatment(id: 'x', name: '=HYPERLINK("http://x","y")', alias: 'a', kind: RhythmKind.daily, startDate: '2026-11-01');
    final csv = utf8.decode(
      buildCsv(
        l,
        ReportInput(
          now: DateTime(2026, 11, 3),
          treatments: [t],
          intakes: const [],
          journal: [JournalEntry(id: 'j', day: '2026-11-02', at: DateTime(2026, 11, 2), note: '+cmd|calc')],
          tagLabel: (s) => s,
        ),
      ),
    );
    expect(csv, isNot(contains(',=HYPERLINK')));
    expect(csv, contains("'=HYPERLINK"));
    expect(csv, contains("'+cmd|calc"));
  });

  Future<List<String>> lines(String lang) async {
    final l = await l10nFor(lang);
    final bytes = buildCsv(
      l,
      ReportInput(
        now: DateTime(2026, 11, 3, 23),
        treatments: const [
          Treatment(
            id: 'd',
            name: 'Daily; "D"',
            alias: 'A',
            kind: RhythmKind.daily,
            startDate: '2026-11-01',
            minutes: 8 * 60,
            moreTimes: [20 * 60],
            doseSteps: [DoseStep(from: '2026-11-01', quantity: 0.5, strength: '5 mg')],
          ),
          Treatment(id: 'p', name: 'Prn', alias: 'B', kind: RhythmKind.prn, startDate: '2026-11-01'),
        ],
        intakes: [
          IntakeRecord(day: '2026-11-01', takenAt: DateTime(2026, 11, 1, 8, 5), source: IntakeSource.notification, treatmentId: 'd'),
          IntakeRecord(day: '2026-11-02', takenAt: DateTime(2026, 11, 2, 14), source: IntakeSource.app, treatmentId: 'p', quantity: 2),
        ],
        journal: [JournalEntry(id: 'j', day: '2026-11-02', at: DateTime(2026, 11, 2, 21), tags: const ['pain'], note: 'ligne\nsuivante')],
        tagLabel: (t) => t,
      ),
    );
    expect(bytes.sublist(0, 3), [0xEF, 0xBB, 0xBF], reason: 'UTF-8 BOM for Excel');
    return const LineSplitter().convert(utf8.decode(bytes.sublist(3)));
  }

  test('French: semicolons, decimal comma, quoted fields, sorted by date', () async {
    final l = await lines('fr');
    // Header + 6 planned doses (3 days x 2) + 1 on demand + journal (2 lines: the note has a line break).
    expect(l, hasLength(1 + 6 + 1 + 2));
    expect(l.first.split(';').first, 'Type');
    expect(l[1], startsWith('prise prévue;2026-11-01;"Daily; ""D""";08:00;pris;08:05;0,5;5 mg;notification'));
    expect(l.where((x) => x.contains('non pris')), hasLength(3)); // 1 Nov 20:00, 2 Nov 08:00 and 20:00
    expect(l.any((x) => x.startsWith('à la demande;2026-11-02;Prn;;pris;14:00;2;')), isTrue);
    expect(l.any((x) => x.startsWith('journal;2026-11-02;') && x.contains('"ligne')), isTrue);
  });

  test('English: commas and decimal point', () async {
    final l = await lines('en');
    expect(l.first.split(',').first, 'Type');
    expect(l[1], contains(',0.5,5 mg,'));
  });
}
