// SPDX-License-Identifier: GPL-3.0-or-later
//
// Home screen widget (Android): next dose, "Taken ✓" button and stock.
// The app computes what to show for the next days; the widget picks the
// right line itself when the day changes (HomeWidgetProvider.kt).

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:lubio_widget/lubio_widget.dart';

import '../../l10n/l10n.dart';
import '../format/format.dart';
import '../intake/intake_store.dart';
import '../model/profile.dart';
import '../model/treatment.dart';
import '../schedule/schedule.dart';

/// Days covered ahead, so that the widget stays right if the app is not
/// opened for a while.
const homeWidgetDays = 3;

/// Doses of today still without an answer, then every dose of the next
/// days, in order of their planned time.
Map<String, Object?> homeWidgetSnapshot(
  List<Treatment> treatments,
  List<IntakeRecord> intakes,
  DateTime now,
  L10n l, {
  required bool stealth,
  List<Profile> profiles = const [],
}) {
  final slots = <Map<String, Object?>>[];
  for (var d = 0; d < homeWidgetDays; d++) {
    final date = DateTime(now.year, now.month, now.day + d);
    final day = dayKey(date);
    final doses = <(Treatment, int)>[
      for (final t in treatments)
        if (t.kind != RhythmKind.prn && isDoseDay(t, date))
          for (var dose = 0; dose < t.dosesPerDay; dose++)
            if (d > 0 || !intakes.any((r) => r.day == day && r.treatmentId == t.id && r.dose == dose && !r.test)) (t, dose),
    ]..sort((a, b) => plannedAt(a.$1, date, a.$2).compareTo(plannedAt(b.$1, date, b.$2)));
    for (final (t, dose) in doses.take(12)) {
      final name = withPerson(profiles, t.profile, stealth ? t.alias : t.name);
      slots.add({
        'day': day,
        'time': minutesLabel(t.times[dose]),
        'title': t.dosesPerDay > 1 ? '$name · ${dose + 1}/${t.dosesPerDay}' : name,
        'stock': l.inStock(stockLeft(t, intakes).floor()),
      });
    }
  }
  return {
    'lang': l.localeName,
    'taken': l.notifActionTaken,
    'tomorrow': l.tomorrow,
    'nothing': l.tileNothing,
    'slots': slots,
  };
}

class HomeWidget {
  HomeWidget._();

  static bool get supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static String? _last;

  /// Sends the snapshot when it changed (cheap to call often).
  static Future<void> push(
    List<Treatment> treatments,
    List<IntakeRecord> intakes,
    List<Profile> profiles,
    L10n l, {
    required bool stealth,
  }) async {
    if (!supported) return;
    final json = jsonEncode(
      homeWidgetSnapshot(treatments, intakes, DateTime.now(), l, stealth: stealth, profiles: profiles),
    );
    if (json == _last) return;
    // Not kept while no widget is on the home screen: sent again later.
    if (await updateHomeWidget(json)) _last = json;
  }

  /// Same, from the stored data (background isolates).
  static Future<void> pushFromStore(IntakeStore store) async {
    if (!supported) return;
    await push(
      await store.treatments(),
      await store.intakes(),
      await store.profiles(),
      await l10nFor(await store.language()),
      stealth: await store.stealth() || (await store.lockMode() != 'none' && await store.widgetAliasWhenLocked()),
    );
  }
}
