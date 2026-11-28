// SPDX-License-Identifier: GPL-3.0-or-later
//
// Several doses a day, dose changes that never rewrite the past, custom
// pill colours.

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lubio/core/format/format.dart';
import 'package:lubio/core/intake/intake_store.dart';
import 'package:lubio/core/model/treatment.dart';
import 'package:lubio/core/notifications/reminder_notifications.dart';
import 'package:lubio/core/schedule/schedule.dart';
import 'package:lubio/core/storage/vault.dart';
import 'package:lubio/l10n/l10n.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

Treatment twice() => const Treatment(
  id: 'x',
  name: 'X',
  alias: 'X',
  kind: RhythmKind.daily,
  startDate: '2026-11-01',
  minutes: 8 * 60,
  moreTimes: [20 * 60],
  stockCount: 10,
  stockDate: '2026-11-01',
);

IntakeRecord rec(int day, int dose, {int hour = 8, double? quantity, IntakeStatus status = IntakeStatus.taken}) =>
    IntakeRecord(
      day: dayKey(DateTime(2026, 11, day)),
      takenAt: DateTime(2026, 11, day, hour),
      source: IntakeSource.app,
      treatmentId: 'x',
      dose: dose,
      quantity: quantity,
      status: status,
    );

void main() {
  group('several doses a day', () {
    test('times are sorted and deduplicated, each dose has its planned time', () {
      final t = twice().withTimes([20 * 60, 8 * 60, 13 * 60, 8 * 60]);
      expect(t.times, [8 * 60, 13 * 60, 20 * 60]);
      expect(t.dosesPerDay, 3);
      expect(plannedAt(t, DateTime(2026, 11, 5), 2), DateTime(2026, 11, 5, 20));
      expect(twice().withTimes(List.generate(10, (i) => i * 60)).dosesPerDay, maxDosesPerDay);
      // A box of 28 at two doses a day lasts 14 days.
      expect(periodLength(twice()), 14);
    });

    test('a day is taken only when every dose is', () {
      final t = twice();
      final now = DateTime(2026, 11, 10, 12);
      CellStatus day(int d, List<IntakeRecord?> records) =>
          dayStatus(t, DateTime(2026, 11, d), now, (dose) => records[dose]);
      expect(day(3, [rec(3, 0), rec(3, 1, hour: 20)]), CellStatus.taken);
      expect(day(3, [rec(3, 0), null]), CellStatus.missed);
      expect(day(3, [rec(3, 0), rec(3, 1, hour: 23)]), CellStatus.late);
      expect(day(10, [rec(10, 0), null]), CellStatus.today);
      expect(day(11, [null, null]), CellStatus.upcoming);
    });

    test('adherence and history count each dose', () {
      final t = twice();
      final now = DateTime(2026, 11, 3, 23);
      final records = {for (final r in [rec(1, 0), rec(1, 1, hour: 20), rec(2, 0)]) '${r.day}/${r.dose}': r};
      final a = adherence(t, now, (day, dose) => records['$day/$dose'], days: 3);
      // Nov 1: 2/2, Nov 2: 1/2, Nov 3: still open.
      expect(a.ratio, closeTo(3 / 4, 1e-9));
      final points = doseHistory(t, now, (day, dose) => records['$day/$dose'], days: 3);
      expect(points.map((p) => p.dose), [0, 1, 0, 1, 0, 1]);
    });

    test('stock runs out twice as fast, today\'s recorded doses excluded', () {
      final t = twice();
      final now = DateTime(2026, 11, 10, 12);
      expect(stockRunOutDay(t, now, 4), DateTime(2026, 11, 12));
      expect(stockRunOutDay(t, now, 4, recordedToday: 1), DateTime(2026, 11, 12));
      expect(stockRunOutDay(t, now, 3, recordedToday: 1), DateTime(2026, 11, 12));
      expect(stockRunOutDay(t, now, 2, recordedToday: 1), DateTime(2026, 11, 11));
    });
  });

  group('dose changes', () {
    test('each day uses the step in force, before the first step: the first', () {
      final t = twice()
          .withDoseStep(const DoseStep(from: '2026-11-05', quantity: 0.5, strength: '10 mg'))
          .withDoseStep(const DoseStep(from: '2026-11-20', quantity: 2));
      expect(t.doseOn('2026-11-01').quantity, 0.5);
      expect(t.doseOn('2026-11-19').strength, '10 mg');
      expect(t.doseOn('2026-11-20').quantity, 2);
      // Same day again: replaced, not added.
      expect(t.withDoseStep(const DoseStep(from: '2026-11-20', quantity: 3)).doseSteps, hasLength(2));
    });

    test('stock uses the quantity kept with each record', () {
      final t = twice().withDoseStep(const DoseStep(from: '2026-11-01', quantity: 2));
      // Old record without quantity: today's step (2); others keep theirs.
      expect(stockLeft(t, [rec(2, 0, quantity: 0.5), rec(2, 1, quantity: 1), rec(3, 0)]), 10 - 0.5 - 1 - 2);
      expect(stockLeft(t, [rec(2, 0, status: IntakeStatus.missed)]), 10);
    });

    test('a record keeps its dose when the treatment changes', () async {
      SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
      Vault.platform = Vault(MemoryKeyProvider());
      final store = IntakeStore();
      final t = twice().withDoseStep(const DoseStep(from: '2026-11-01', quantity: 1, strength: '5 mg'));
      await store.saveTreatments([t]);
      // Not Android: only the record, no notification plugin.
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await ReminderNotifications.markTaken('2026-11-02', IntakeSource.app, treatmentId: 'x', dose: 1);
      debugDefaultTargetPlatformOverride = null;
      await store.saveTreatments([t.withDoseStep(const DoseStep(from: '2026-11-01', quantity: 2, strength: '10 mg'))]);
      final r = await store.intakeFor('2026-11-02', treatmentId: 'x', dose: 1);
      expect(r!.quantity, 1);
      expect(r.strength, '5 mg');
      expect(await store.intakeFor('2026-11-02', treatmentId: 'x'), isNull, reason: 'dose 0 is another entry');
    });

    test('labels', () async {
      final fr = await l10nFor('fr');
      final en = await l10nFor('en');
      expect(doseLabel(fr, const DoseStep(from: '')), '1 comprimé');
      expect(doseLabel(fr, const DoseStep(from: '', quantity: 0.5, strength: '20 µg')), '½ comprimé · 20 µg');
      expect(doseLabel(fr, const DoseStep(from: '', quantity: 2)), '2 comprimés');
      expect(doseLabel(en, const DoseStep(from: '', quantity: 1.5)), '1.5 tablets');
      expect(timesLabel(twice()), '08:00, 20:00');
    });
  });

  group('storage', () {
    test('times, dose history and colours survive JSON', () {
      final t = twice()
          .withDoseStep(const DoseStep(from: '2026-11-05', quantity: 0.25, strength: '1 mg'))
          .copyWith(color: const PillColor(0xFF12AB34));
      final back = Treatment.fromJson(t.toJson());
      expect(back.times, t.times);
      expect(back.doseSteps, t.doseSteps);
      expect(back.color, const PillColor(0xFF12AB34));
      expect(back.color.isCustom, isTrue);
      expect(Treatment.fromJson(twice().copyWith(color: PillColor.cobalt).toJson()).color, PillColor.cobalt);
      expect(PillColor.fromJson('unknown'), PillColor.lime);
    });

    test('old records and treatments still load', () {
      final r = IntakeRecord.fromJson({'day': '2026-11-01', 'takenAt': '2026-11-01T08:00:00.000', 'source': 'app'});
      expect(r.dose, 0);
      expect(r.quantity, isNull);
      final t = Treatment.fromJson({
        'id': 'main',
        'name': 'P',
        'alias': 'A',
        'kind': 'cyclic',
        'startDate': '2026-11-01',
        'color': 'mandarin',
        'stockCount': 21,
      });
      expect(t.times, [18 * 60]);
      expect(t.doseOn('2026-11-02').quantity, 1);
      expect(t.color, PillColor.mandarin);
    });
  });

  test('notification ids are unique per dose of the day', () {
    final ids = {
      for (var dose = 0; dose < maxDosesPerDay; dose++)
        for (var slot = 0; slot <= slotSnooze; slot++) doseNotificationId(2, '2026-11-27', slot, dose: dose),
    };
    expect(ids, hasLength(maxDosesPerDay * (slotSnooze + 1)));
    expect(doseNotificationId(2, '2026-11-27', slotSnooze, dose: 3) % 10, slotSnooze);
  });

  group('suspensions and packs', () {
    test('suspended days are neither planned nor missed, and use no stock', () {
      final t = twice().withSuspension(const Suspension(from: '2026-11-04', to: '2026-11-06'));
      final now = DateTime(2026, 11, 10, 23);
      expect(isDoseDay(t, DateTime(2026, 11, 5)), isFalse);
      expect(cellStatus(t, DateTime(2026, 11, 5), now, null), CellStatus.skip);
      final a = adherence(t, now, (day, dose) => null, days: 10);
      expect(a.ratio, 0); // 7 planned days x 2, none taken, suspension excluded
      expect(doseHistory(t, now, (day, dose) => null, days: 10), hasLength((10 - 3) * 2));
      // 4 units from Nov 3: 2 on the 3rd, the 4th-6th suspended, 2 on the 7th.
      expect(stockRunOutDay(t, DateTime(2026, 11, 3, 6), 4), DateTime(2026, 11, 8));
      expect(nextDoseDay(t, DateTime(2026, 11, 4)), DateTime(2026, 11, 7));
      expect(t.withoutSuspension(t.suspensions.single).suspensions, isEmpty);
    });

    test('next pack start', () {
      const pill = Treatment(id: 'p', name: 'P', alias: 'P', kind: RhythmKind.cyclic, startDate: '2026-11-01');
      expect(nextPackStart(pill, DateTime(2026, 11, 14)), DateTime(2026, 11, 29));
      expect(nextPackStart(pill.copyWith(), DateTime(2026, 11, 28)), DateTime(2026, 11, 29));
      expect(nextPackStart(const Treatment(id: 'x', name: 'X', alias: 'X', kind: RhythmKind.prn, startDate: '2026-11-01'), DateTime(2026, 11, 5)), isNull);
    });

    test('suspensions and pack alert survive JSON', () {
      final t = twice().withSuspension(const Suspension(from: '2026-12-01', to: '2026-12-03')).copyWith(packAlert: true);
      final back = Treatment.fromJson(t.toJson());
      expect(back.suspensions, t.suspensions);
      expect(back.packAlert, isTrue);
    });
  });
}
