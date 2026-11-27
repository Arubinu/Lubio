// SPDX-License-Identifier: GPL-3.0-or-later
//
// Translations. Texts live in lib/l10n/app_<locale>.arb (French is the
// source); `flutter gen-l10n` (run by every build) generates the L10n class.

import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:flutter/widgets.dart' show BuildContext;
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import 'gen/app_localizations.dart';

export 'gen/app_localizations.dart';

const supportedLocales = [Locale('fr'), Locale('en')];

extension L10nContext on BuildContext {
  L10n get l10n => L10n.of(this);
}

/// [setting]: 'system', 'fr' or 'en'. The system language is used when it
/// is supported, English otherwise.
Locale resolveLocale(String setting, [Locale? system]) {
  if (setting == 'fr' || setting == 'en') return Locale(setting);
  final lang = (system ?? PlatformDispatcher.instance.locale).languageCode;
  return supportedLocales.any((l) => l.languageCode == lang) ? Locale(lang) : const Locale('en');
}

/// Makes [locale] the default of the date formats (see core/format).
Future<void> applyLocale(Locale locale) async {
  await initializeDateFormatting(locale.languageCode);
  Intl.defaultLocale = locale.languageCode;
}

/// Texts outside of the widget tree (notifications, background isolate).
Future<L10n> l10nFor(String setting) async {
  final locale = resolveLocale(setting);
  await applyLocale(locale);
  return lookupL10n(locale);
}
