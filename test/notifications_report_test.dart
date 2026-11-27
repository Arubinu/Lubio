// SPDX-License-Identifier: GPL-3.0-or-later
//
// Notification ids of the multi-treatment reminders, and the PDF summary.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lubio/core/intake/intake_store.dart';
import 'package:lubio/core/model/journal.dart';
import 'package:lubio/core/model/treatment.dart';
import 'package:lubio/core/notifications/reminder_notifications.dart';
import 'package:lubio/features/export/pdf_report.dart';
import 'package:lubio/l10n/l10n.dart';
import 'package:pdf/widgets.dart' as pw;

void main() {
  group('notification ids', () {
    test('unique per treatment, day and slot', () {
      final ids = <int>{};
      for (var t = 0; t < maxTreatments; t += 7) {
        for (var day = 1; day <= 28; day++) {
          for (var slot = 0; slot <= slotSnooze; slot++) {
            ids.add(doseNotificationId(t, dayKey(DateTime(2026, 2, day)), slot));
          }
        }
      }
      expect(ids, hasLength((maxTreatments / 7).ceil() * 28 * 5));
    });

    test('stay in the dose range, below the reserved ids, for centuries', () {
      final maxId = doseNotificationId(maxTreatments - 1, '2999-12-31', slotSnooze);
      expect(isDoseNotificationId(maxId), isTrue);
      expect(maxId, lessThan(1 << 31));
      expect(doseNotificationId(0, '1970-01-01', 0), 0);
    });

    test('the slot is the last digit (snoozes are kept on reschedule)', () {
      expect(doseNotificationId(3, '2026-11-27', slotSnooze) % 10, slotSnooze);
      expect(doseNotificationId(3, '2026-11-27', slotReminder) % 10, slotReminder);
    });
  });

  group('PDF summary', () {
    Future<Uint8List> build(String lang) async {
      final l = await l10nFor(lang);
      final now = DateTime(2026, 11, 27, 12);
      return buildReport(
        l,
        ReportInput(
          now: now,
          treatments: const [
            Treatment(id: mainTreatmentId, name: 'Pilule test', alias: 'R', kind: RhythmKind.cyclic, startDate: '2026-11-01'),
            Treatment(id: 'prn', name: 'Paracétamol', alias: 'P', kind: RhythmKind.prn, startDate: '2026-11-01'),
          ],
          intakes: [
            for (var d = 1; d < 27; d++)
              if (d != 5)
                IntakeRecord(day: dayKey(DateTime(2026, 11, d)), takenAt: DateTime(2026, 11, d, 18, d), source: IntakeSource.app),
            IntakeRecord(day: '2026-11-20', takenAt: DateTime(2026, 11, 20, 14), source: IntakeSource.app, treatmentId: 'prn'),
          ],
          journal: [JournalEntry(id: 'a', day: '2026-11-03', at: DateTime(2026, 11, 3, 20), tags: const ['headache'], note: 'Note')],
          tagLabel: (t) => t,
        ),
        regular: pw.Font.ttf(ByteData.sublistView(File('assets/fonts/Inter.ttf').readAsBytesSync())),
        display: pw.Font.ttf(ByteData.sublistView(File('assets/fonts/SpaceGrotesk.ttf').readAsBytesSync())),
      );
    }

    test('is a valid PDF in both languages', () async {
      for (final lang in ['fr', 'en']) {
        final bytes = await build(lang);
        expect(latin1.decode(bytes.sublist(0, 5)), '%PDF-', reason: lang);
        expect(bytes.length, greaterThan(5000), reason: lang);
      }
      await applyLocale(const Locale('fr'));
    });
  });
}
