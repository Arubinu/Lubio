// SPDX-License-Identifier: GPL-3.0-or-later
//
// Travel option: reminders keep the time of a home time zone.

import 'package:flutter_test/flutter_test.dart';
import 'package:lubio/core/intake/intake_store.dart';
import 'package:lubio/core/model/treatment.dart';
import 'package:lubio/core/schedule/schedule.dart';
import 'package:lubio/core/time/timezone_setup.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

void main() {
  setUpAll(tzdata.initializeTimeZones);
  tearDown(() => plannedShift = Duration.zero);

  test('shift between the phone zone and the home zone', () {
    tz.setLocalLocation(tz.getLocation('America/New_York'));
    // November: Paris UTC+1, New York UTC-5.
    expect(zoneShift('Europe/Paris'), const Duration(hours: -6));
    expect(zoneShift(null), Duration.zero);
    expect(zoneShift('Not/AZone'), Duration.zero, reason: 'unknown zone: phone time');
    expect(zoneLabel('America/New_York'), 'New York');
  });

  test('planned times and statuses follow the shift', () {
    const t = Treatment(id: 'x', name: 'X', alias: 'X', kind: RhythmKind.daily, startDate: '2026-11-01', minutes: 20 * 60);
    final day = DateTime(2026, 11, 10);
    expect(plannedAt(t, day), DateTime(2026, 11, 10, 20));
    plannedShift = const Duration(hours: -6);
    expect(plannedAt(t, day), DateTime(2026, 11, 10, 14));
    // Taken at 14:30 New York time = 20:30 in Paris: on time.
    final r = IntakeRecord(day: '2026-11-10', takenAt: DateTime(2026, 11, 10, 14, 30), source: IntakeSource.app, treatmentId: 'x');
    expect(cellStatus(t, day, DateTime(2026, 11, 11), r), CellStatus.taken);
  });
}
