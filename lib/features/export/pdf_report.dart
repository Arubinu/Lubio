// SPDX-License-Identifier: GPL-3.0-or-later
//
// "Synthèse praticien": a PDF of the last 90 days, to show to a doctor or a
// pharmacist. Facts only (what the user entered), never an interpretation.

import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/format/format.dart';
import '../../core/intake/intake_store.dart';
import '../../core/model/journal.dart';
import '../../core/model/treatment.dart';
import '../../core/schedule/schedule.dart';
import '../../l10n/l10n.dart';
import 'package:intl/intl.dart';
import 'dart:ui' show Locale;

/// Everything the report needs, so it can be built without the widget tree
/// (and tested).
class ReportInput {
  const ReportInput({
    required this.now,
    required this.treatments,
    required this.intakes,
    required this.journal,
    required this.tagLabel,
    this.days = 90,
    this.person,
  });

  final DateTime now;
  final List<Treatment> treatments;
  final List<IntakeRecord> intakes;
  final List<JournalEntry> journal;
  final String Function(String tag) tagLabel;
  final int days;

  /// Name of the person, when several are followed.
  final String? person;
}

Future<pw.Font> _font(String asset) async => pw.Font.ttf(await rootBundle.load(asset));

String _statusLabel(L10n l, CellStatus s) => switch (s) {
  CellStatus.taken => l.statusTaken,
  CellStatus.late => l.statusLate,
  CellStatus.missed => l.statusMissed,
  CellStatus.today => l.statusToday,
  CellStatus.pause => l.statusPause,
  CellStatus.skip => l.statusSkip,
  CellStatus.upcoming => l.statusUpcoming,
};

String _offset(L10n l, int minutes) {
  if (minutes == 0) return l.reportOnTime;
  return '${minutes > 0 ? '+' : '−'}${durationLabel(Duration(minutes: minutes.abs()))}';
}

String rhythmText(L10n l, Treatment t) => switch (t.kind) {
  RhythmKind.cyclic => l.rhythmCycle(t.activeDays, t.pauseDays),
  RhythmKind.daily => l.rhythmDaily,
  RhythmKind.everyNDays => l.rhythmEveryN(t.intervalDays),
  RhythmKind.prn => l.rhythmOnDemand,
};

/// Texts of the PDF: English for the scripts its fonts cannot draw.
L10n pdfL10n(L10n l) => pdfEnglishLanguages.contains(l.localeName) ? lookupL10n(const Locale('en')) : l;

/// Builds the PDF in the language of [l] (dates included).
Future<Uint8List> buildReport(L10n l, ReportInput input, {pw.Font? regular, pw.Font? display}) =>
    Intl.withLocale(l.localeName, () => _buildReport(l, input, regular: regular, display: display));

Future<Uint8List> _buildReport(L10n l, ReportInput input, {pw.Font? regular, pw.Font? display}) async {
  final base = regular ?? await _font('assets/fonts/Inter.ttf');
  // The title font has no Cyrillic nor Greek letters.
  final head = pdfPlainTitleLanguages.contains(l.localeName)
      ? base
      : display ?? await _font('assets/fonts/SpaceGrotesk.ttf');
  final theme = pw.ThemeData.withFont(base: base, bold: base);
  final today = dateOnly(input.now);
  final from = DateTime(today.year, today.month, today.day - input.days + 1);

  IntakeRecord? recordFor(Treatment t, String day, int dose) {
    for (final r in input.intakes) {
      if (r.treatmentId == t.id && r.day == day && r.dose == dose && !r.test) return r;
    }
    return null;
  }

  // The dose kept with the record, else the one planned that day.
  String doseOf(Treatment t, String day, IntakeRecord? r) => doseLabel(
    l,
    r?.quantity != null ? DoseStep(from: day, quantity: r!.quantity!, strength: r.strength) : t.doseOn(day),
  );

  pw.Widget h1(String text) => pw.Text(text, style: pw.TextStyle(font: head, fontSize: 20));
  pw.Widget h2(String text) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 14, bottom: 4),
    child: pw.Text(text, style: pw.TextStyle(font: head, fontSize: 14)),
  );
  pw.Widget small(String text, {PdfColor color = PdfColors.grey700}) =>
      pw.Text(text, style: pw.TextStyle(fontSize: 9, color: color));

  pw.Widget table(List<String> headers, List<List<String>> rows) => pw.TableHelper.fromTextArray(
    headers: headers,
    data: rows,
    headerStyle: const pw.TextStyle(fontSize: 9, color: PdfColors.grey800),
    headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
    cellStyle: const pw.TextStyle(fontSize: 9),
    cellPadding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2),
    border: const pw.TableBorder(horizontalInside: pw.BorderSide(color: PdfColors.grey300, width: 0.5)),
  );

  final content = <pw.Widget>[
    h1('Lubio • ${l.reportTitle}'),
    if (input.person != null) pw.Text(input.person!, style: pw.TextStyle(font: head, fontSize: 13)),
    pw.SizedBox(height: 2),
    pw.Text(l.reportPeriod(fullDate(from), fullDate(today))),
    small(l.reportDisclaimer),
  ];

  for (final t in input.treatments.where((t) => t.kind != RhythmKind.prn)) {
    final points = doseHistory(t, input.now, (day, dose) => recordFor(t, day, dose), days: input.days);
    final st = historyStats(points);
    final multi = t.dosesPerDay > 1;
    content
      ..add(h2('${t.name} • ${rhythmText(l, t)}'))
      ..add(small(l.reportPlannedAt(timesLabel(t), durationLabel(Duration(minutes: t.toleranceMinutes)))))
      ..add(small(
        l.reportStats(
          st.inWindow + st.outsideWindow,
          st.planned,
          decimal(st.ratio * 100),
          st.inWindow,
          st.outsideWindow,
          st.notTaken,
        ),
        color: PdfColors.black,
      ))
      ..addAll([
        for (final s in t.doseSteps.reversed)
          if (!parseDay(s.from).isAfter(today))
            small(l.doseSince(longDate(parseDay(s.from)), doseLabel(l, s)), color: PdfColors.black),
      ])
      ..add(pw.SizedBox(height: 4))
      ..add(table(
        [
          l.reportColDate,
          if (multi) l.reportColPlanned,
          l.reportColStatus,
          l.reportColDose,
          l.reportColTime,
          l.reportColOffset,
        ],
        [
          for (final p in points.reversed)
            [
              longDate(p.date),
              if (multi) minutesLabel(t.times[p.dose.clamp(0, t.dosesPerDay - 1)]),
              _statusLabel(l, p.status),
              doseOf(t, dayKey(p.date), p.record),
              p.record != null && p.offsetMinutes != null ? hhmm(p.record!.takenAt) : '',
              p.offsetMinutes == null ? '' : _offset(l, p.offsetMinutes!),
            ],
        ],
      ));
  }

  final prn = input.treatments.where((t) => t.kind == RhythmKind.prn).toList();
  if (prn.isNotEmpty) {
    content.add(h2(l.reportOnDemand));
    final rows = [
      for (final r in input.intakes)
        if (!r.test && prn.any((t) => t.id == r.treatmentId) && !parseDay(r.day).isBefore(from))
          [
            longDate(r.takenAt),
            prn.firstWhere((t) => t.id == r.treatmentId).name,
            doseOf(prn.firstWhere((t) => t.id == r.treatmentId), r.day, r),
            hhmm(r.takenAt),
          ],
    ];
    content.add(rows.isEmpty
        ? small(l.reportNoOnDemand)
        : table([l.reportColDate, '', l.reportColDose, l.reportColTime], rows));
  }

  content.add(h2(l.reportJournal));
  final notes = [
    for (final e in input.journal)
      if (!parseDay(e.day).isBefore(from)) [longDate(parseDay(e.day)), e.tags.map(input.tagLabel).join(', '), e.note],
  ];
  content.add(notes.isEmpty ? small(l.reportNoJournal) : table([l.reportColDate, l.reportColTags, l.reportColNote], notes));

  final doc = pw.Document(title: 'Lubio • ${l.reportTitle}', creator: 'Lubio');
  doc.addPage(
    pw.MultiPage(
      theme: theme,
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      footer: (ctx) => pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          small(l.reportGenerated(fullDate(input.now))),
          small('${ctx.pageNumber} / ${ctx.pagesCount}'),
        ],
      ),
      build: (_) => content,
    ),
  );
  return doc.save();
}
