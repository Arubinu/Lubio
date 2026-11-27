// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:lubio/core/intake/intake_store.dart';
import 'package:lubio/core/model/treatment.dart';
import 'package:lubio/core/schedule/schedule.dart';

Treatment pill({RhythmKind kind = RhythmKind.cyclic, String start = '2026-11-01'}) => Treatment(
  id: mainTreatmentId,
  name: 'Pilule',
  alias: 'Routine',
  kind: kind,
  startDate: start,
);

void main() {
  test('21/7 cycle: 21 dose days then 7 pause days, repeated', () {
    final t = pill();
    expect(isDoseDay(t, DateTime(2026, 11, 1)), isTrue); // day 1
    expect(isDoseDay(t, DateTime(2026, 11, 21)), isTrue); // day 21
    expect(isDoseDay(t, DateTime(2026, 11, 22)), isFalse); // day 22: pause
    expect(isDoseDay(t, DateTime(2026, 11, 28)), isFalse); // day 28: pause
    expect(isDoseDay(t, DateTime(2026, 11, 29)), isTrue); // new pack
    expect(periodIndex(t, DateTime(2026, 11, 29)), 0);
    expect(isDoseDay(t, DateTime(2026, 10, 31)), isFalse); // before start
  });

  test('pack position is stable across the DST change (25 Oct 2026)', () {
    final t = pill(start: '2026-10-20');
    expect(periodIndex(t, DateTime(2026, 10, 26)), 6);
    expect(daysBetween(DateTime(2026, 10, 24), DateTime(2026, 10, 26)), 2);
  });

  test('non-cyclic pack length follows the box, within 1 to 6 weeks', () {
    Treatment box(RhythmKind kind, int perBox, [int interval = 2]) => Treatment(
      id: 'x',
      name: 'x',
      alias: 'x',
      kind: kind,
      startDate: '2026-11-01',
      stockPerBox: perBox,
      intervalDays: interval,
    );
    expect(periodLength(box(RhythmKind.daily, 30)), 30);
    expect(periodLength(box(RhythmKind.daily, 14)), 14);
    expect(periodLength(box(RhythmKind.daily, 3)), 7);
    expect(periodLength(box(RhythmKind.daily, 100)), maxPackDays);
    expect(periodLength(box(RhythmKind.everyNDays, 15)), 30);
    expect(periodLength(box(RhythmKind.everyNDays, 30, 3)), maxPackDays);
    expect(periodLength(pill()), 28);
    expect(periodIndex(box(RhythmKind.daily, 30), DateTime(2026, 12, 1)), 0);
  });

  test('every other day', () {
    final t = pill(kind: RhythmKind.everyNDays);
    expect(isDoseDay(t, DateTime(2026, 11, 1)), isTrue);
    expect(isDoseDay(t, DateTime(2026, 11, 2)), isFalse);
    expect(isDoseDay(t, DateTime(2026, 11, 3)), isTrue);
  });

  test('next dose day skips the pause', () {
    final t = pill();
    expect(nextDoseDay(t, DateTime(2026, 11, 24)), DateTime(2026, 11, 29));
    expect(nextDoseDay(pill(kind: RhythmKind.prn), DateTime(2026, 11, 24)), isNull);
  });

  test('cell status: on time, late (> window), missed, today, upcoming, pause', () {
    final t = pill(); // 18:00 ± 2 h
    final now = DateTime(2026, 11, 14, 12);
    IntakeRecord rec(int day, int h, {IntakeStatus s = IntakeStatus.taken}) => IntakeRecord(
      day: dayKey(DateTime(2026, 11, day)),
      takenAt: DateTime(2026, 11, day, h),
      source: IntakeSource.app,
      status: s,
    );
    expect(cellStatus(t, DateTime(2026, 11, 3), now, rec(3, 19)), CellStatus.taken);
    expect(cellStatus(t, DateTime(2026, 11, 4), now, rec(4, 21)), CellStatus.late);
    expect(cellStatus(t, DateTime(2026, 11, 5), now, rec(5, 18, s: IntakeStatus.missed)), CellStatus.missed);
    expect(cellStatus(t, DateTime(2026, 11, 6), now, null), CellStatus.missed);
    expect(cellStatus(t, DateTime(2026, 11, 14), now, null), CellStatus.today);
    expect(cellStatus(t, DateTime(2026, 11, 15), now, null), CellStatus.upcoming);
    expect(cellStatus(t, DateTime(2026, 11, 23), now, null), CellStatus.pause);
  });

  test('adherence counts late as taken and breaks the streak on a miss', () {
    final t = pill();
    final now = DateTime(2026, 11, 14, 12);
    IntakeRecord? recordFor(String day) {
      final d = DateTime.parse(day);
      if (d.day == 5) return null; // missed
      if (d.day >= 14) return null; // today: still open
      return IntakeRecord(day: day, takenAt: DateTime(d.year, d.month, d.day, d.day == 9 ? 21 : 18), source: IntakeSource.app);
    }

    final a = adherence(t, now, recordFor);
    expect(a.ratio, closeTo(12 / 13, 1e-9));
    expect(a.streak, 8); // days 6..13
    expect(a.recent, hasLength(7));
    expect(a.recent[2], CellStatus.late); // day 9 (recent = days 7..13)
  });

  test('stock: run-out day skips the pause and counts today', () {
    final t = pill(); // 21/7 from 1 Nov
    final now = DateTime(2026, 11, 14, 12);
    // 8 pills: days 14..21 are covered, the pause needs none, run-out is
    // the first day of the next pack.
    expect(stockRunOutDay(t, now, 8, takenToday: false), DateTime(2026, 11, 29));
    // Taken today: 8 pills cover 15..21 + 29, run-out on the 30th.
    expect(stockRunOutDay(t, now, 8, takenToday: true), DateTime(2026, 11, 30));
    expect(stockRunOutDay(t, now, 0, takenToday: false), DateTime(2026, 11, 14));
    expect(stockAlertDay(t, DateTime(2026, 11, 29)), DateTime(2026, 11, 22));
  });

  test('stock left counts taken doses since the stock date only', () {
    final t = Treatment(
      id: mainTreatmentId,
      name: 'Pilule',
      alias: 'R',
      kind: RhythmKind.daily,
      startDate: '2026-11-01',
      stockCount: 10,
      stockDate: '2026-11-10',
    );
    IntakeRecord r(int day, {IntakeStatus s = IntakeStatus.taken, bool test = false}) => IntakeRecord(
      day: dayKey(DateTime(2026, 11, day)),
      takenAt: DateTime(2026, 11, day, 18),
      source: IntakeSource.app,
      status: s,
      test: test,
    );
    expect(stockLeft(t, [r(9), r(10), r(11), r(12, s: IntakeStatus.missed), r(13, test: true)]), 8);
  });

  test('prescription alert day', () {
    final t = pill().copyWith(prescriptionEnd: '2026-12-31', prescriptionAlertDays: 14);
    expect(prescriptionAlertDay(t), DateTime(2026, 12, 17));
    expect(prescriptionAlertDay(pill()), isNull);
  });

  test('history stats: window, outside, not taken, streak, median', () {
    final t = pill();
    final now = DateTime(2026, 11, 14, 12);
    IntakeRecord? recordFor(String day) {
      final d = DateTime.parse(day);
      if (d.day == 5 || d.day >= 14) return null;
      final late = d.day == 9;
      return IntakeRecord(
        day: day,
        takenAt: DateTime(d.year, d.month, d.day, late ? 21 : 18, d.day == 3 ? 20 : 0),
        source: d.day.isEven ? IntakeSource.notification : IntakeSource.app,
      );
    }

    final points = doseHistory(t, now, recordFor, days: 30);
    expect(points.first.date, DateTime(2026, 11, 1));
    expect(points.last.status, CellStatus.today);
    final st = historyStats(points);
    expect(st.planned, 13);
    expect(st.inWindow, 11);
    expect(st.outsideWindow, 1);
    expect(st.notTaken, 1);
    expect(st.longestStreak, 8); // days 6..13
    expect(st.medianOffsetMinutes, 0);
    expect(st.fromNotification, 6); // even days 2..12
  });
}
