// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

bool _initialized = false;

/// Name of the phone time zone ("Europe/Paris").
String get localZoneName => tz.local.name;

/// Where reminders are computed: the phone zone, or [home] (travel option).
tz.Location scheduleLocation(String? home) {
  if (home == null) return tz.local;
  try {
    return tz.getLocation(home);
  } catch (_) {
    return tz.local;
  }
}

/// Phone zone offset minus the offset of [home], now (zero without [home]).
Duration zoneShift(String? home) {
  if (home == null) return Duration.zero;
  return tz.TZDateTime.now(tz.local).timeZoneOffset - tz.TZDateTime.now(scheduleLocation(home)).timeZoneOffset;
}

/// "Paris", "New York": last part of the IANA name, readable.
String zoneLabel(String name) => name.split('/').last.replaceAll('_', ' ');

/// Loads the IANA database and sets `tz.local` to the device time zone.
/// Safe to call several times and from the background isolate.
Future<void> setupTimezone() async {
  if (!_initialized) {
    tzdata.initializeTimeZones();
    _initialized = true;
  }
  try {
    final info = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(info.identifier));
  } catch (_) {
    // Unknown identifier: keep UTC rather than crash. Reminders would then be
    // offset, which the diagnostics screen will have to surface (V1).
    tz.setLocalLocation(tz.UTC);
  }
}
