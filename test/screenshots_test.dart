// SPDX-License-Identifier: GPL-3.0-or-later
//
// Renders the main screens with the real fonts to PNG files, to review the
// UI without a device:
//   LUBIO_SCREENSHOTS=1 ./tool/flutter.sh test test/screenshots_test.dart --update-goldens
// Output: test/goldens/*.png (not committed, see .gitignore).

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lubio/app/app_state.dart';
import 'package:lubio/app/home_shell.dart';
import 'package:lubio/app/theme.dart';
import 'package:lubio/core/intake/intake_store.dart';
import 'package:lubio/core/model/profile.dart';
import 'package:lubio/core/model/treatment.dart';
import 'package:lubio/core/lock/app_lock.dart';
import 'package:lubio/core/storage/vault.dart';
import 'package:lubio/features/lock/lock_screen.dart';
import 'package:lubio/features/onboarding/onboarding_screen.dart';
import 'package:lubio/features/regularity/regularity_screen.dart';
import 'package:lubio/features/settings/settings_screen.dart';
import 'package:lubio/features/backup/backup_screens.dart';
import 'package:lubio/features/journal/journal_view.dart';
import 'package:lubio/features/profiles/profiles.dart';
import 'package:lubio/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

Future<void> _loadFont(String family, String path) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)..addFont(Future.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

final _skip = !Platform.environment.containsKey('LUBIO_SCREENSHOTS');

/// Pumps [home] with the demo data, then runs [then] (taps…) and saves
/// the golden. [height] in logical pixels (taller for long screens).
void shot(
  String name, {
  required Widget Function() home,
  bool dark = true,
  bool demo = true,
  AccentChoice accent = AccentChoice.lime,
  double height = 844,
  Future<void> Function(WidgetTester)? then,
  Future<void> Function(IntakeStore)? prepare,
  String language = 'fr',
}) {
  testWidgets(name, skip: _skip, (tester) async {
    // Not Android: keeps the notification plugin out of the test.
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
    Vault.platform = Vault(MemoryKeyProvider());
    tester.view.physicalSize = Size(390 * 3, height * 3);
    tester.view.devicePixelRatio = 3;

    late AppState state;
    await tester.runAsync(() async {
      final store = IntakeStore();
      if (demo) await store.seedDemoIfEmpty(l10n: lookupL10n(Locale(language)));
      await store.setAccent(accent.name);
      await store.setLanguage(language);
      if (prepare != null) await prepare(store);
      state = AppState();
      await state.refresh();
    });

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: lubioTheme(dark: dark, accent: state.accent),
          locale: state.locale,
          supportedLocales: supportedLocales,
          localizationsDelegates: const [L10n.delegate, ...GlobalMaterialLocalizations.delegates],
          home: home(),
        ),
      ),
    );
    await tester.pump();
    if (then != null) await then(tester);
    await tester.pump(const Duration(milliseconds: 400));
    // Asset images are decoded outside the fake clock.
    await tester.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await tester.pump();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
    debugDefaultTargetPlatformOverride = null;
    addTearDown(tester.view.reset);
  });
}

Future<void> Function(WidgetTester) _tab(String label) => (tester) async {
  await tester.tap(find.text(label));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
};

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

  for (final dark in [true, false]) {
    final m = dark ? 'dark' : 'light';
    shot('${m}_focus', dark: dark, home: () => const HomeShell());
    shot('${m}_plaquette', dark: dark, home: () => const HomeShell(), then: _tab('Plaquette'));
    shot('${m}_protocoles', dark: dark, home: () => const HomeShell(), then: _tab('Protocoles'));
    shot('${m}_settings', dark: dark, height: 1500, home: () => const SettingsScreen());
    shot('${m}_regularity', dark: dark, height: 1250, home: () => RegularityScreen(treatmentId: mainTreatmentId));
  }

  shot('light_focus_lavender', dark: false, accent: AccentChoice.lavender, home: () => const HomeShell());
  shot('dark_focus_mint', accent: AccentChoice.mint, home: () => const HomeShell());

  shot('dark_supply_sheet', home: () => const HomeShell(), then: (tester) async {
    await tester.tap(find.text('Stock boîte'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  });

  shot('dark_blister_sheet', home: () => const HomeShell(), then: (tester) async {
    await _tab('Plaquette')(tester);
    await tester.tap(find.text('14').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  });

  shot('dark_focus_pill_only', home: () => const HomeShell(), prepare: (store) async {
    await store.saveTreatments([for (final t in await store.treatments()) if (t.isMain) t]);
  });

  // Vitamin twice a day, half a tablet since a few days: details sheet.
  Future<void> twiceADay(IntakeStore store) async {
    final now = DateTime.now();
    final list = await store.treatments();
    await store.saveTreatments([
      for (final t in list)
        t.id == 'vitd'
            ? t
                .withTimes([9 * 60, 21 * 60])
                .withDoseStep(DoseStep(from: dayKey(DateTime(now.year, now.month, now.day - 20)), strength: '1000 UI'))
                .withDoseStep(DoseStep(from: dayKey(DateTime(now.year, now.month, now.day - 3)), quantity: 0.5, strength: '1000 UI'))
                .withSuspension(Suspension(from: dayKey(DateTime(now.year, now.month, now.day + 10)), to: dayKey(DateTime(now.year, now.month, now.day + 14))))
                .copyWith(color: const PillColor(0xFFB06BFF), packAlert: true)
            : t,
    ]);
  }

  shot('dark_protocol_details', height: 1100, home: () => const HomeShell(), prepare: twiceADay, then: (tester) async {
    await _tab('Protocoles')(tester);
    await tester.tap(find.text('Vitamine D3 2000 UI'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  });

  shot('dark_protocol_pauses', home: () => const HomeShell(), prepare: twiceADay, then: (tester) async {
    await _tab('Protocoles')(tester);
    await tester.tap(find.text('Vitamine D3 2000 UI'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Suspensions'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  });

  shot('dark_plaquette_twice', home: () => const HomeShell(), prepare: twiceADay, then: (tester) async {
    await _tab('Plaquette')(tester);
    await tester.tap(find.textContaining('Vitamine'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  });

  shot('dark_on_demand_sheet', home: () => const HomeShell(), then: (tester) async {
    await tester.tap(find.byIcon(Icons.history_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  });

  shot('dark_reminders_zone', height: 1700, home: () => const RemindersSettingsPage(), prepare: (store) async {
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('America/New_York'));
    await store.setHomeZone('Europe/Paris');
  });

  shot('dark_data_settings', height: 1400, home: () => const DataSettingsPage());

  shot('dark_plaquette_vitd', home: () => const HomeShell(), then: (tester) async {
    await _tab('Plaquette')(tester);
    await tester.tap(find.textContaining('Vitamine'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  });

  shot('dark_add_protocol', height: 1100, home: () => const HomeShell(), then: (tester) async {
    await _tab('Protocoles')(tester);
    await tester.tap(find.text('+ Nouveau'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  });

  for (var page = 0; page < 5; page++) {
    shot('onboarding_$page', demo: false, home: () => const OnboardingScreen(), then: (tester) async {
      for (var i = 0; i < page; i++) {
        await tester.tap(find.text(i == 0 ? 'Configurer mon traitement' : 'Continuer'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
      }
    });
  }
  shot('light_onboarding_1', dark: false, demo: false, home: () => const OnboardingScreen(), then: (tester) async {
    await tester.tap(find.text('Configurer mon traitement'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  });

  shot('dark_privacy', height: 1500, home: () => const PrivacySettingsPage(), prepare: (store) async {
    await store.setLockMode('pin');
    await store.setLockDelay(60);
  });
  shot('light_privacy', dark: false, home: () => const PrivacySettingsPage());
  shot('dark_pin_setup', home: () => const PinSetupScreen());
  shot('dark_lock_pin', home: () => const LockScreen(), prepare: (store) async {
    const salt = 'test-salt';
    await store.setPin(AppLock.hashPin('1234', salt), salt, 4);
    await store.setLockMode('pin');
  }, then: (tester) async {
    await tester.tap(find.text('1'));
    await tester.tap(find.text('2'));
    await tester.pump();
  });
  shot('light_lock_pin', dark: false, home: () => const LockScreen(), prepare: (store) async {
    const salt = 'test-salt';
    await store.setPin(AppLock.hashPin('1234', salt), salt, 4);
    await store.setLockMode('pin');
  });

  shot('dark_journal', home: () => const HomeShell(), then: _tab('Journal'));
  shot('light_journal_editor', dark: false, home: () => const Scaffold(body: SizedBox()), then: (tester) async {
    final ctx = tester.element(find.byType(SizedBox).last);
    showJournalEditor(ctx);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  });
  shot('dark_export_backup', height: 1100, home: () => const ExportBackupScreen());
  shot('dark_import_backup', home: () => const ImportBackupScreen());
  shot('dark_import_code', home: () => ImportBackupScreen(initialFile: ('lubio-sauvegarde-2026-11-27.lubio', Uint8List(3))));
  shot('en_dark_focus', language: 'en', home: () => const HomeShell());
  shot('en_light_settings', language: 'en', dark: false, height: 1100, home: () => const SettingsScreen());
  shot('en_dark_regularity', language: 'en', height: 1250, home: () => RegularityScreen(treatmentId: mainTreatmentId));
  shot('en_onboarding_1', language: 'en', demo: false, home: () => const OnboardingScreen(), then: (tester) async {
    await tester.tap(find.text('Set up my treatment'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  });
  shot('en_dark_blister', language: 'en', home: () => const HomeShell(), then: _tab('Pack'));
  shot('en_light_focus', language: 'en', dark: false, home: () => const HomeShell());
  shot('en_dark_protocols', language: 'en', home: () => const HomeShell(), then: _tab('Treatments'));
  shot('en_dark_journal', language: 'en', home: () => const HomeShell(), then: _tab('Journal'));

  // A long-word language and a right-to-left one.
  shot('de_dark_focus', language: 'de', home: () => const HomeShell());
  shot('de_dark_protocols', language: 'de', home: () => const HomeShell(), then: _tab('Behandlungen'));
  shot('ar_dark_focus', language: 'ar', home: () => const HomeShell());
  shot('ja_dark_focus', language: 'ja', home: () => const HomeShell());
  shot('hi_light_focus', language: 'hi', dark: false, home: () => const HomeShell());
  shot('ar_dark_blister', language: 'ar', home: () => const HomeShell(), then: _tab('الشريط'));

  // Two people followed: names above the tabs, "Léa" shown.
  Future<void> twoPeople(IntakeStore store) async {
    await store.saveProfiles(const [Profile(id: defaultProfileId, name: 'Moi'), Profile(id: 'lea', name: 'Léa')]);
    await store.setCurrentProfile('lea');
    await store.saveTreatments([
      ...await store.treatments(),
      Treatment(
        id: 'lea-vitd',
        name: 'Vitamine D (gouttes)',
        alias: 'Routine #04',
        kind: RhythmKind.daily,
        startDate: dayKey(DateTime.now().subtract(const Duration(days: 10))),
        minutes: 8 * 60,
        color: PillColor.mandarin,
        stockCount: 20,
        stockDate: dayKey(DateTime.now()),
        profile: 'lea',
      ),
    ]);
  }

  shot('fr_dark_profiles_focus', home: () => const HomeShell(), prepare: twoPeople);
  shot('fr_light_profiles_page', dark: false, home: () => const ProfilesPage(), prepare: twoPeople);

  // The screens of the README of every language (tool/make_readme_assets.py):
  //   LUBIO_SCREENSHOTS=1 ./tool/flutter.sh test test/screenshots_test.dart --plain-name readme_ --update-goldens
  for (final code in translatedLanguages) {
    final t = lookupL10n(Locale(code));
    // The tab bar is the last match: a screen title can carry the same word.
    Future<void> Function(WidgetTester) tab(String label) => (tester) async {
      await tester.tap(find.text(label).last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    };
    shot('readme_${code}_focus', language: code, home: () => const HomeShell());
    shot('readme_${code}_blister', language: code, home: () => const HomeShell(), then: tab(t.tabBlister));
    shot('readme_${code}_journal', language: code, home: () => const HomeShell(), then: tab(t.tabJournal));
    shot('readme_${code}_regularity', language: code, height: 1250, home: () => RegularityScreen(treatmentId: mainTreatmentId));
  }
}
