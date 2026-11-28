// SPDX-License-Identifier: GPL-3.0-or-later
//
// Quick Settings tile: which dose of today it confirms.

import 'package:flutter_test/flutter_test.dart';
import 'package:lubio/core/intake/intake_store.dart';
import 'package:lubio/core/model/treatment.dart';
import 'package:lubio/core/schedule/schedule.dart';

Treatment daily(String id, int hour, {List<int> more = const [], RhythmKind kind = RhythmKind.daily}) => Treatment(
  id: id,
  name: id,
  alias: id,
  kind: kind,
  startDate: '2026-11-01',
  minutes: hour * 60,
  moreTimes: [for (final h in more) h * 60],
  stockCount: 30,
  stockDate: '2026-11-01',
);

IntakeRecord rec(String id, int dose, {IntakeStatus status = IntakeStatus.taken, bool test = false}) => IntakeRecord(
  day: '2026-11-28',
  takenAt: DateTime(2026, 11, 28, 9),
  source: IntakeSource.app,
  treatmentId: id,
  dose: dose,
  status: status,
  test: test,
);

void main() {
  final now = DateTime(2026, 11, 28, 12);

  test('earliest planned dose first, all treatments together', () {
    final list = [daily('pill', 20), daily('vit', 9)];
    final (t, dose) = pendingDoseToday(list, const [], now)!;
    expect((t.id, dose), ('vit', 0));
  });

  test('doses of a treatment are confirmed in order', () {
    final list = [daily('x', 8, more: [13, 20])];
    expect(pendingDoseToday(list, [rec('x', 0)], now)!.$2, 1);
    expect(pendingDoseToday(list, [rec('x', 0), rec('x', 1)], now)!.$2, 2);
  });

  test('"not taken" answers a dose; test entries do not', () {
    final list = [daily('x', 8)];
    expect(pendingDoseToday(list, [rec('x', 0, status: IntakeStatus.missed)], now), isNull);
    expect(pendingDoseToday(list, [rec('x', 0, test: true)], now), isNotNull);
  });

  test('nothing left, on demand, suspended or break day: nothing to confirm', () {
    expect(pendingDoseToday([daily('x', 8)], [rec('x', 0)], now), isNull);
    expect(pendingDoseToday([daily('p', 8, kind: RhythmKind.prn)], const [], now), isNull);
    final suspended = daily('s', 8).withSuspension(const Suspension(from: '2026-11-27', to: '2026-11-30'));
    expect(pendingDoseToday([suspended], const [], now), isNull);
  });

  group('next morning question', () {
    final day = DateTime(2026, 11, 28);

    test('doses without an answer, in order of their time', () {
      final list = [daily('pill', 20), daily('vit', 9, more: [21])];
      final missing = unansweredDoses(list, [rec('vit', 0)], day);
      expect([for (final (t, d) in missing) '${t.id}$d'], ['pill0', 'vit1']);
    });

    test('"not taken" is an answer; no question without reminders', () {
      expect(unansweredDoses([daily('x', 8)], [rec('x', 0, status: IntakeStatus.missed)], day), isEmpty);
      expect(unansweredDoses([daily('x', 8).copyWith(reminders: false)], const [], day), isEmpty);
      expect(unansweredDoses([daily('p', 8, kind: RhythmKind.prn)], const [], day), isEmpty);
    });
  });
}
