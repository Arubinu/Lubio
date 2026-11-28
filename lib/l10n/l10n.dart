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

/// Languages of the app, each named in its own language.
const languageNames = {
  'fr': 'Français',
  'en': 'English',
  'ar': 'العربية',
  'bg': 'Български',
  'bn': 'বাংলা',
  'ca': 'Català',
  'cs': 'Čeština',
  'da': 'Dansk',
  'de': 'Deutsch',
  'el': 'Ελληνικά',
  'es': 'Español',
  'et': 'Eesti',
  'fa': 'فارسی',
  'fi': 'Suomi',
  'ga': 'Gaeilge',
  'hi': 'हिन्दी',
  'hr': 'Hrvatski',
  'hu': 'Magyar',
  'id': 'Bahasa Indonesia',
  'it': 'Italiano',
  'ja': '日本語',
  'ko': '한국어',
  'lt': 'Lietuvių',
  'lv': 'Latviešu',
  'nb': 'Norsk bokmål',
  'nl': 'Nederlands',
  'pl': 'Polski',
  'pt': 'Português',
  'ro': 'Română',
  'ru': 'Русский',
  'sk': 'Slovenčina',
  'sl': 'Slovenščina',
  'sv': 'Svenska',
  'tr': 'Türkçe',
  'uk': 'Українська',
  'ur': 'اردو',
  'vi': 'Tiếng Việt',
  'zh': '中文（简体）',
};

/// Languages that have a translation (an ARB file). Kept in sync with
/// lib/l10n/app_*.arb by test/l10n_test.dart.
const translatedLanguages = ['fr', 'en', 'ar', 'bg', 'bn', 'ca', 'cs', 'da', 'de', 'el', 'es', 'et', 'fa', 'fi', 'ga', 'hi', 'hr', 'hu', 'id', 'it', 'ja', 'ko', 'lt', 'lv', 'nb', 'nl', 'pl', 'pt', 'ro', 'ru', 'sk', 'sl', 'sv', 'tr', 'uk', 'ur', 'vi', 'zh'];

final supportedLocales = [for (final code in translatedLanguages) Locale(code)];

/// Scripts the PDF fonts cannot draw: the summary is made in English.
const pdfEnglishLanguages = {'ar', 'fa', 'ur', 'hi', 'bn', 'zh', 'ja', 'ko'};

/// Scripts the title font of the PDF lacks (Cyrillic, Greek): body font.
const pdfPlainTitleLanguages = {'ru', 'uk', 'bg', 'el'};

extension L10nContext on BuildContext {
  L10n get l10n => L10n.of(this);
}

/// [setting]: 'system' or a language code. The system language is used when
/// it is translated, English otherwise.
Locale resolveLocale(String setting, [Locale? system]) {
  if (translatedLanguages.contains(setting)) return Locale(setting);
  var lang = (system ?? PlatformDispatcher.instance.locale).languageCode;
  if (lang == 'no' || lang == 'nn') lang = 'nb'; // Norwegian: Bokmål
  return translatedLanguages.contains(lang) ? Locale(lang) : const Locale('en');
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
