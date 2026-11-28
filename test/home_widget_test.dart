// SPDX-License-Identifier: GPL-3.0-or-later
//
// Home screen widget: what the app sends for the next days.

import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lubio/core/intake/intake_store.dart';
import 'package:lubio/core/model/treatment.dart';
import 'package:lubio/core/platform/home_widget.dart';
import 'package:lubio/l10n/l10n.dart';

Treatment daily(String id, int hour, {List<int> more = const []}) => Treatment(
  id: id,
  name: 'Name $id',
  alias: 'Alias $id',
  kind: RhythmKind.daily,
  startDate: '2026-11-01',
  minutes: hour * 60,
  moreTimes: [for (final h in more) h * 60],
  stockCount: 30,
  stockDate: '2026-11-28',
);

void main() {
  final now = DateTime(2026, 11, 28, 12);
  final l = lookupL10n(const Locale('en'));

  List<Map<String, Object?>> slots(Map<String, Object?> s) => (s['slots']! as List).cast<Map<String, Object?>>();

  test('doses of today still to confirm, then the next days, in order', () {
    final taken = IntakeRecord(day: '2026-11-28', takenAt: now, source: IntakeSource.app, treatmentId: 'x');
    final s = homeWidgetSnapshot([daily('x', 8, more: [20]), daily('y', 9)], [taken], now, l, stealth: false);
    final list = slots(s);
    expect([for (final e in list.take(4)) '${e['day']} ${e['time']} ${e['title']}'], [
      '2026-11-28 09:00 Name y',
      '2026-11-28 20:00 Name x · 2/2',
      '2026-11-29 08:00 Name x · 1/2',
      '2026-11-29 09:00 Name y',
    ]);
    expect(list.last['day'], '2026-11-30');
    expect(list.first['stock'], l.inStock(30));
    expect(s['taken'], l.notifActionTaken);
  });

  test('discreet mode: the alias; on demand: never shown', () {
    final prn = Treatment(id: 'p', name: 'P', alias: 'P', kind: RhythmKind.prn, startDate: '2026-11-01');
    final s = homeWidgetSnapshot([daily('x', 8), prn], const [], now, l, stealth: true);
    expect(slots(s).map((e) => e['title']).toSet(), {'Alias x'});
  });
}
