// SPDX-License-Identifier: GPL-3.0-or-later
//
// Design tokens from the mockup (ui.html) and the light palette from
// PLAN.md § 8.2. The app follows the system theme by default.
//
// The accent colour (lime in the mockup) can be chosen in the settings or
// taken from the system (Android 12+). Cobalt (taken / pause) and mandarin
// (outside the window / alert) carry a meaning and do not change.

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/model/treatment.dart';

abstract final class LubioColors {
  static const lime = Color(0xFFC8F169);
  static const cobalt = Color(0xFF4F8BFF);
  static const mandarin = Color(0xFFFF8A4C);
  static const ink = Color(0xFF0D0E11);
}

/// An accent: a light fill (dark ink on top) and a darker variant for text
/// and icons on light backgrounds (AA contrast on white).
@immutable
class Accent {
  const Accent(this.fill, this.lightText);

  final Color fill;
  final Color lightText;

  @override
  bool operator ==(Object other) =>
      other is Accent && other.fill == fill && other.lightText == lightText;

  @override
  int get hashCode => Object.hash(fill, lightText);
}

enum AccentChoice {
  system(null),
  lime(Accent(LubioColors.lime, Color(0xFF4D7300))),
  mint(Accent(Color(0xFF7FE8CF), Color(0xFF00735A))),
  lavender(Accent(Color(0xFFC3B3FF), Color(0xFF5B3FD6))),
  rose(Accent(Color(0xFFFFA8CC), Color(0xFFB2316A))),
  amber(Accent(Color(0xFFFFD66B), Color(0xFF855D00)));

  const AccentChoice(this.preset);

  /// Label: see accentLabel() in the settings.
  final Accent? preset;

  static AccentChoice parse(String? name) =>
      values.firstWhere((v) => v.name == name, orElse: () => lime);
}

/// Semantic tokens, resolved per brightness.
@immutable
class LubioTokens extends ThemeExtension<LubioTokens> {
  const LubioTokens({
    required this.dark,
    required this.app,
    required this.card,
    required this.inner,
    required this.border,
    required this.text,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.accentText,
    required this.cobalt,
    required this.mandarin,
    required this.chip,
  });

  final bool dark;
  final Color app;
  final Color card;

  /// Recessed surfaces (pill preview, blister wells, inputs).
  final Color inner;
  final Color border;
  final Color text;
  final Color textSecondary;
  final Color textMuted;

  /// Fill colour of the accent (always with dark ink on top).
  final Color accent;

  /// Accent used for text and icons (AA contrast on the background).
  final Color accentText;
  final Color cobalt;
  final Color mandarin;

  /// Subtle neutral fill (chips, secondary buttons).
  final Color chip;

  static LubioTokens darkTokens([Accent a = const Accent(LubioColors.lime, LubioColors.lime)]) => LubioTokens(
    dark: true,
    app: const Color(0xFF0D0E11),
    card: const Color(0xFF16181D),
    inner: const Color(0xFF101216),
    border: const Color(0x14FFFFFF),
    text: const Color(0xFFF4F5F7),
    textSecondary: const Color(0xFFA1A1AA),
    textMuted: const Color(0xFF9696A0),
    accent: a.fill,
    accentText: a.fill,
    cobalt: LubioColors.cobalt,
    mandarin: LubioColors.mandarin,
    chip: const Color(0x14FFFFFF),
  );

  static LubioTokens lightTokens([Accent a = const Accent(LubioColors.lime, Color(0xFF4D7300))]) => LubioTokens(
    dark: false,
    app: const Color(0xFFF6F7F9),
    card: const Color(0xFFFFFFFF),
    inner: const Color(0xFFEEF0F3),
    border: const Color(0x140D0E11),
    text: const Color(0xFF0D0E11),
    textSecondary: const Color(0xFF5B6170),
    textMuted: const Color(0xFF636977),
    accent: a.fill,
    accentText: a.lightText,
    cobalt: const Color(0xFF2F6BE0),
    mandarin: const Color(0xFFA9481A),
    chip: const Color(0x0D0D0E11),
  );

  Color pill(PillColor c) => Color(c.argb);

  @override
  LubioTokens copyWith() => this;

  @override
  LubioTokens lerp(LubioTokens? other, double t) =>
      t < 0.5 ? this : (other ?? this);
}

extension LubioContext on BuildContext {
  LubioTokens get tokens => Theme.of(this).extension<LubioTokens>()!;
}

/// Fonts of the non-Latin writing systems (tool/make_fonts.py), used for
/// any character Inter lacks. Never the system's nor, on the web, Google's
/// for the texts of the app.
List<String> scriptFallback = _scriptsFor('');

List<String> _scriptsFor(String language) => [
  'NotoSansArabic',
  'NotoSansDevanagari',
  'NotoSansBengali',
  // Chinese and Japanese share ideographs drawn differently: the language
  // of the app goes first.
  if (language == 'zh') ...['NotoSansSC', 'NotoSansJP'] else ...['NotoSansJP', 'NotoSansSC'],
  'NotoSansKR',
];

/// Called when the language of the app changes.
void setScriptFallback(String language) => scriptFallback = _scriptsFor(language);

const _scriptFontFiles = {
  'NotoSansArabic': 'assets/fonts/NotoSansArabic-Lubio.ttf',
  'NotoSansDevanagari': 'assets/fonts/NotoSansDevanagari-Lubio.ttf',
  'NotoSansBengali': 'assets/fonts/NotoSansBengali-Lubio.ttf',
  'NotoSansJP': 'assets/fonts/NotoSansJP-Lubio.ttf',
  'NotoSansSC': 'assets/fonts/NotoSansSC-Lubio.ttf',
  'NotoSansKR': 'assets/fonts/NotoSansKR-Lubio.ttf',
};

/// Fonts of the writing system of [language] (null: all of them, for the
/// list of languages, each written in its own script).
List<String> scriptFontsFor(String? language) => switch (language) {
  null => _scriptFontFiles.keys.toList(),
  'ar' || 'fa' || 'ur' => ['NotoSansArabic'],
  'hi' => ['NotoSansDevanagari'],
  'bn' => ['NotoSansBengali'],
  'ja' => ['NotoSansJP'],
  'zh' => ['NotoSansSC'],
  'ko' => ['NotoSansKR'],
  _ => const [],
};

final _scriptFontsLoaded = <String, Future<void>>{};

/// Loads the Noto fonts of [language] once (null: all). Until then, a
/// character they cover is drawn by the system (Android) or by a piece of
/// font served by the site (web, tool/web_fallback_fonts.py).
Future<void> loadScriptFonts(String? language) => Future.wait([
  for (final family in scriptFontsFor(language))
    _scriptFontsLoaded[family] ??= (FontLoader(family)..addFont(rootBundle.load(_scriptFontFiles[family]!)))
        .load()
        .catchError((Object _) {
          _scriptFontsLoaded.remove(family);
        }),
]);

/// Text style using the embedded variable fonts. The weight is applied to the
/// `wght` axis explicitly so variable fonts render the right weight.
TextStyle lubioText(
  double size, {
  FontWeight weight = FontWeight.w400,
  Color? color,
  bool display = false,
  double? letterSpacing,
  double? height,
  bool tabular = false,
}) => TextStyle(
  fontFamily: display ? 'SpaceGrotesk' : 'Inter',
  // Space Grotesk has no ✓: taken from Inter, never from the system or,
  // on the web, from Google's font servers.
  fontFamilyFallback: [if (display) 'Inter', ...scriptFallback],
  fontSize: size,
  fontWeight: weight,
  fontVariations: [FontVariation('wght', weight.value.toDouble())],
  fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
  color: color,
  letterSpacing: letterSpacing,
  height: height,
);

ThemeData _build(LubioTokens k) {
  final brightness = k.dark ? Brightness.dark : Brightness.light;
  final scheme = ColorScheme.fromSeed(
    seedColor: k.accent,
    brightness: brightness,
  ).copyWith(
    primary: k.accentText,
    onPrimary: k.dark ? LubioColors.ink : Colors.white,
    secondary: k.cobalt,
    tertiary: k.mandarin,
    surface: k.app,
    surfaceContainer: k.card,
    surfaceContainerLow: k.card,
    surfaceContainerHigh: k.card,
    onSurface: k.text,
  );
  return ThemeData(
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: 'Inter',
    fontFamilyFallback: scriptFallback,
    scaffoldBackgroundColor: k.app,
    extensions: [k],
    cardTheme: CardThemeData(
      color: k.card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: k.border),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: k.dark ? const Color(0xFF1C1F26) : LubioColors.ink,
      contentTextStyle: lubioText(13, weight: FontWeight.w500, color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: k.card,
      showDragHandle: true,
      dragHandleColor: k.textMuted.withValues(alpha: 0.5),
    ),
  );
}

final _cache = <(bool, Accent), ThemeData>{};

/// Theme for a brightness and an accent (cached).
ThemeData lubioTheme({required bool dark, Accent? accent}) {
  final a = accent ?? AccentChoice.lime.preset!;
  return _cache.putIfAbsent(
    (dark, a),
    () => _build(dark ? LubioTokens.darkTokens(a) : LubioTokens.lightTokens(a)),
  );
}

final lubioLightTheme = lubioTheme(dark: false);
final lubioDarkTheme = lubioTheme(dark: true);
