// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

bool _initialized = false;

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
