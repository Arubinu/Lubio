// SPDX-License-Identifier: GPL-3.0-or-later
//
// History as a CSV file for a spreadsheet: one line per planned dose (with
// its status), per on-demand dose and per journal entry. Facts only.

import 'dart:convert';
import 'dart:typed_data';

import '../../core/format/format.dart';
import '../../core/intake/intake_store.dart';
import '../../core/model/treatment.dart';
import '../../core/schedule/schedule.dart';
import '../../l10n/l10n.dart';
import 'pdf_report.dart';

String _status(L10n l, CellStatus s) => switch (s) {
  CellStatus.taken => l.statusTaken,
  CellStatus.late => l.statusLate,
  CellStatus.missed => l.statusMissed,
  CellStatus.today => l.statusToday,
  CellStatus.pause => l.statusPause,
  CellStatus.skip => l.statusSkip,
  CellStatus.upcoming => l.statusUpcoming,
};

/// French spreadsheets expect ";" and a decimal comma; others "," and ".".
Uint8List buildCsv(L10n l, ReportInput input) {
  final fr = l.localeName.startsWith('fr');
  final sep = fr ? ';' : ',';
  String num(double v) {
    final s = v == v.roundToDouble() ? v.round().toString() : v.toString();
    return fr ? s.replaceAll('.', ',') : s;
  }

  String cell(String v) {
    // Text starting like a formula ("=HYPERLINK(…)") is kept as text.
    if (RegExp(r'^[=+\-@\t\r]').hasMatch(v) && double.tryParse(v.replaceAll(',', '.')) == null) v = "'$v";
    return v.contains(sep) || v.contains('"') || v.contains('\n') || v.contains('\r') ? '"${v.replaceAll('"', '""')}"' : v;
  }
  final rows = <List<String>>[
    [
      l.csvType,
      l.reportColDate,
      l.csvTreatment,
      l.reportColPlanned,
      l.reportColStatus,
      l.reportColTime,
      l.csvQuantity,
      l.strengthLabel,
      l.csvSource,
      l.reportColTags,
      l.reportColNote,
    ],
  ];

  String dateOf(DateTime d) => dayKey(d);
  String source(IntakeRecord? r) => r == null
      ? ''
      : r.source == IntakeSource.notification
      ? l.csvSourceNotification
      : l.csvSourceApp;

  final today = dateOnly(input.now);
  for (final t in input.treatments) {
    if (t.kind == RhythmKind.prn) continue;
    // From the start of the treatment, two years at most.
    final start = parseDay(t.startDate);
    final days = (daysBetween(start, today) + 1).clamp(1, 731);
    IntakeRecord? recordFor(String day, int dose) {
      for (final r in input.intakes) {
        if (r.treatmentId == t.id && r.day == day && r.dose == dose && !r.test) return r;
      }
      return null;
    }

    for (final p in doseHistory(t, input.now, recordFor, days: days)) {
      final r = p.record;
      final step = r?.quantity != null ? DoseStep(from: r!.day, quantity: r.quantity!, strength: r.strength) : t.doseOn(dayKey(p.date));
      final taken = p.status == CellStatus.taken || p.status == CellStatus.late;
      rows.add([
        l.csvTypeDose,
        dateOf(p.date),
        t.name,
        minutesLabel(t.times[p.dose.clamp(0, t.dosesPerDay - 1)]),
        _status(l, p.status),
        taken ? hhmm(r!.takenAt) : '',
        num(step.quantity),
        step.strength ?? '',
        taken ? source(r) : '',
        '',
        '',
      ]);
    }
  }

  for (final r in input.intakes) {
    if (r.test) continue;
    final t = input.treatments.where((x) => x.id == r.treatmentId && x.kind == RhythmKind.prn).firstOrNull;
    if (t == null) continue;
    final step = r.quantity != null ? DoseStep(from: r.day, quantity: r.quantity!, strength: r.strength) : t.doseOn(r.day);
    rows.add([
      l.csvTypeOnDemand,
      r.day,
      t.name,
      '',
      l.statusTaken,
      hhmm(r.takenAt),
      num(step.quantity),
      step.strength ?? '',
      source(r),
      '',
      '',
    ]);
  }

  for (final e in input.journal) {
    rows.add([l.csvTypeJournal, e.day, '', '', '', hhmm(e.at), '', '', '', e.tags.map(input.tagLabel).join(', '), e.note]);
  }

  final header = rows.removeAt(0);
  // By day, then planned time (or time taken for unplanned lines).
  String key(List<String> r) => '${r[1]} ${r[3].isNotEmpty ? r[3] : r[5]}';
  rows.sort((a, b) => key(a).compareTo(key(b)));
  final text = [header, ...rows].map((r) => r.map(cell).join(sep)).join('\r\n');
  // BOM: lets Excel read the file as UTF-8 (accents).
  return Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode('$text\r\n')]);
}
