// SPDX-License-Identifier: GPL-3.0-or-later
//
// Date and time formatting in the current language (Intl.defaultLocale,
// set by applyLocale() in lib/l10n/l10n.dart). Times are always 24 h.

import 'package:intl/intl.dart';

String get _lang => Intl.getCurrentLocale().split(RegExp('[_-]')).first;

bool get _fr => _lang == 'fr';

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// "Mercredi" / "Wednesday"
String weekdayName(DateTime d) => _cap(DateFormat.EEEE(_lang).format(d));

/// One-letter initial (L M M J V S D / M T W T F S S).
String weekdayInitial(DateTime d) => weekdayName(d)[0];

/// "Mercredi 25 nov." / "Wednesday, Nov 25"
String longDate(DateTime d) => _cap(
  _fr ? DateFormat('EEEE d MMM', 'fr').format(d) : DateFormat('EEEE, MMM d', _lang).format(d),
);

/// "25 novembre 2026" / "November 25, 2026"
String fullDate(DateTime d) => DateFormat.yMMMMd(_lang).format(d);

/// "novembre" / "November"
String monthName(DateTime d) => DateFormat.MMMM(_lang).format(d);

String hhmm(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

String minutesLabel(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

/// "3 h 40" / "45 min"
String durationLabel(Duration d) {
  final h = d.inHours, m = d.inMinutes % 60;
  if (h == 0) return '$m min';
  return m == 0 ? '$h h' : '$h h ${m.toString().padLeft(2, '0')}';
}

/// "18,5" / "18.5"
String decimal(double v, {int digits = 1}) =>
    NumberFormat.decimalPatternDigits(locale: _lang, decimalDigits: digits).format(v);

/// Date inside a sentence: lower case in French ("jusqu'au mardi 1 dec."),
/// unchanged in English ("until Tuesday, Dec 1").
String inlineDate(DateTime d) => _fr ? longDate(d).toLowerCase() : longDate(d);

/// Weekday inside a sentence.
String inlineWeekday(DateTime d) => _fr ? weekdayName(d).toLowerCase() : weekdayName(d);
