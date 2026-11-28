// SPDX-License-Identifier: GPL-3.0-or-later
//
// Accessibility of the main screens, light and dark: tap targets of 48 dp,
// a label on every button (TalkBack), and no overflow with very large fonts.
// Text contrast is checked on the colours themselves (contrast_test.dart).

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

const _tabs = ['Focus', 'Plaquette', 'Protocoles', 'Journal'];

Future<void> _pump(WidgetTester tester, Widget home, {bool dark = false, double scale = 1, double height = 844}) async {
  debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
  SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
  Vault.platform = Vault(MemoryKeyProvider());
  tester.view.physicalSize = Size(390 * 3, height * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  late AppState state;
  await tester.runAsync(() async {
    await IntakeStore().seedDemoIfEmpty();
    await IntakeStore().setLanguage('fr');
    state = AppState();
    await state.refresh();
  });
  await tester.pumpWidget(
    AppScope(
      state: state,
      child: MaterialApp(
        theme: lubioTheme(dark: dark),
        locale: state.locale,
        supportedLocales: supportedLocales,
        localizationsDelegates: const [L10n.delegate, ...GlobalMaterialLocalizations.delegates],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: home,
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _tab(WidgetTester tester, String label) async {
  await tester.tap(find.text(label).last);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _loadFont(String family, String path) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)..addFont(Future.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

void main() {
  // Real fonts: the default test font is much wider than Inter.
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

  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    for (final tab in _tabs) {
      testWidgets('$mode $tab: targets and labels', (tester) async {
        final handle = tester.ensureSemantics();
        await _pump(tester, const HomeShell(), dark: dark);
        if (tab != 'Focus') await _tab(tester, tab);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
        debugDefaultTargetPlatformOverride = null;
      });
    }

    testWidgets('$mode settings: targets and labels', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, const SettingsScreen(), dark: dark, height: 1500);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
      debugDefaultTargetPlatformOverride = null;
    });
  }

  for (final tab in _tabs) {
    testWidgets('very large font (x2): $tab without overflow', (tester) async {
      await _pump(tester, const HomeShell(), scale: 2);
      if (tab != 'Focus') await _tab(tester, tab);
      expect(tester.takeException(), isNull);
      debugDefaultTargetPlatformOverride = null;
    });
  }
}
