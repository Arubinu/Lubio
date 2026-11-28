// SPDX-License-Identifier: GPL-3.0-or-later
//
// Date and time formatting in the current language (Intl.defaultLocale,
// set by applyLocale() in lib/l10n/l10n.dart). Times are always 24 h.

import 'package:intl/intl.dart';
import '../model/treatment.dart';
import '../../l10n/gen/app_localizations.dart';

String get _lang => Intl.getCurrentLocale().split(RegExp('[_-]')).first;

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// "Mercredi" / "Wednesday"
String weekdayName(DateTime d) => _cap(DateFormat.EEEE(_lang).format(d));

/// One-letter initial (L M M J V S D / M T W T F S S); the narrow form of
/// the language elsewhere (一 二 三… in Chinese).
String weekdayInitial(DateTime d) =>
    _lang == 'fr' || _lang == 'en' ? weekdayName(d)[0] : _cap(DateFormat('EEEEE', _lang).format(d));

String _longRaw(DateTime d) => switch (_lang) {
  'fr' => DateFormat('EEEE d MMM', 'fr').format(d),
  'en' => DateFormat('EEEE, MMM d', 'en').format(d),
  _ => DateFormat.MMMMEEEEd(_lang).format(d),
};

/// "Mercredi 25 nov." / "Wednesday, Nov 25"
String longDate(DateTime d) => _cap(_longRaw(d));

/// "25 novembre 2026" / "November 25, 2026"
String fullDate(DateTime d) => DateFormat.yMMMMd(_lang).format(d);

/// "novembre" / "November"
String monthName(DateTime d) => DateFormat.MMMM(_lang).format(d);

String hhmm(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

String minutesLabel(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

/// Every planned time of [t], "08:00, 20:00".
String timesLabel(Treatment t) => t.times.map(minutesLabel).join(', ');

/// "1 comprimé", "½ comprimé", "2 comprimés · 20 µg".
String doseLabel(L10n l, DoseStep step) {
  final q = step.quantity;
  final whole = q == q.roundToDouble();
  final qty = switch (q) {
    0.25 => '¼',
    0.5 => '½',
    0.75 => '¾',
    _ => whole ? q.round().toString() : decimal(q, digits: 2).replaceAll(RegExp(r'[,.]?0+$'), ''),
  };
  // Whole numbers follow the plural rules of the language; for fractions,
  // French uses the singular below 2 ("1,5 comprimé"), others the plural.
  final n = whole ? q.round() : (l.localeName.startsWith('fr') && q < 2 ? 1 : 2);
  final dose = l.doseQuantity(qty, n);
  final strength = step.strength?.trim() ?? '';
  return strength.isEmpty ? dose : l.doseWithStrength(dose, strength);
}

/// "3 h 40" / "45 min"
String durationLabel(Duration d) {
  final h = d.inHours, m = d.inMinutes % 60;
  if (h == 0) return '$m min';
  return m == 0 ? '$h h' : '$h h ${m.toString().padLeft(2, '0')}';
}

/// "18,5" / "18.5"
String decimal(double v, {int digits = 1}) =>
    NumberFormat.decimalPatternDigits(locale: _lang, decimalDigits: digits).format(v);

/// Date inside a sentence, as the language writes it: lower case in French
/// ("jusqu'au mardi 1 dec."), capitalised in English ("until Tuesday, Dec 1").
String inlineDate(DateTime d) => _longRaw(d);

/// Weekday inside a sentence.
String inlineWeekday(DateTime d) => DateFormat.EEEE(_lang).format(d);
