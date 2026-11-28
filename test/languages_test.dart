// SPDX-License-Identifier: GPL-3.0-or-later
//
// Every translated language: the four tabs and the settings render without
// overflow (long German words, right-to-left Arabic, CJK...).

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lubio/app/app_state.dart';
import 'package:lubio/app/home_shell.dart';
import 'package:lubio/app/theme.dart';
import 'package:lubio/core/intake/intake_store.dart';
import 'package:lubio/core/storage/vault.dart';
import 'package:lubio/features/settings/settings_screen.dart';
import 'package:lubio/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

Future<void> _pump(WidgetTester tester, Widget home, String code, {double height = 844}) async {
  debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
  SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
  Vault.platform = Vault(MemoryKeyProvider());
  tester.view.physicalSize = Size(390 * 3, height * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  late AppState state;
  await tester.runAsync(() async {
    await IntakeStore().seedDemoIfEmpty();
    await IntakeStore().setLanguage(code);
    state = AppState();
    await state.refresh();
  });
  await tester.pumpWidget(
    AppScope(
      state: state,
      child: MaterialApp(
        theme: lubioTheme(dark: false),
        locale: state.locale,
        supportedLocales: supportedLocales,
        localizationsDelegates: const [L10n.delegate, ...GlobalMaterialLocalizations.delegates],
        home: home,
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _loadFont(String family, String path) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)..addFont(Future.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

void main() {
  setUpAll(() async {
    await _loadFont('Inter', 'assets/fonts/Inter.ttf');
    await _loadFont('SpaceGrotesk', 'assets/fonts/SpaceGrotesk.ttf');
    for (final f in const ['NotoSansArabic', 'NotoSansDevanagari', 'NotoSansBengali', 'NotoSansJP', 'NotoSansSC', 'NotoSansKR']) {
      await _loadFont(f, 'assets/fonts/$f-Lubio.ttf');
    }
    final root = Platform.environment['FLUTTER_ROOT'] ?? '.tooling/flutter';
    await _loadFont('MaterialIcons', '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  for (final code in translatedLanguages) {
    testWidgets('$code: tabs without overflow', (tester) async {
      final l = lookupL10n(Locale(code));
      await _pump(tester, const HomeShell(), code);
      expect(tester.takeException(), isNull, reason: '$code ${l.tabFocus}');
      for (final tab in [l.tabBlister, l.tabTreatments, l.tabJournal]) {
        await tester.tap(find.text(tab).last);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull, reason: '$code $tab');
      }
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('$code: settings without overflow', (tester) async {
      await _pump(tester, const SettingsScreen(), code, height: 1500);
      expect(tester.takeException(), isNull);
      debugDefaultTargetPlatformOverride = null;
    });
  }
}
