// SPDX-License-Identifier: GPL-3.0-or-later
//
// Lubio — rappels de prise de pilule et de traitements.
// Copyright (C) 2026 Lubio contributors
//
// This program is free software: you can redistribute it and/or modify it
// under the terms of the GNU General Public License as published by the Free
// Software Foundation, either version 3 of the License, or (at your option)
// any later version. See the LICENSE file.

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app_state.dart';
import 'app/home_shell.dart';
import 'app/theme.dart';
import 'core/notifications/reminder_notifications.dart';
import 'core/storage/vault.dart';
import 'core/storage/web_protection.dart';
import 'core/time/timezone_setup.dart';
import 'features/backup/backup_screens.dart';
import 'features/lock/lock_screen.dart';
import 'features/lock/web_unlock_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'l10n/l10n.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  await setupTimezone();
  // Web: the key of this browser (before anything reads the data).
  Vault.platform = await initWebVault();
  final state = AppState();
  await ReminderNotifications.init(onChanged: state.refresh);
  await state.start();
  runApp(AppScope(state: state, child: const LubioApp()));
}

/// Run by TimezoneReceiver.kt when the time zone or the clock changes, app
/// closed or not: rebuilds the reminders at the right instants.
@pragma('vm:entry-point')
Future<void> timezoneChanged() async {
  WidgetsFlutterBinding.ensureInitialized();
  await setupTimezone();
  await ReminderNotifications.init();
  await ReminderNotifications.rescheduleWindow();
}

/// Run by QuickTileService.kt when the "Taken ✓" tile of the Quick Settings
/// is tapped: confirms the next dose of today, app closed or not.
@pragma('vm:entry-point')
Future<void> quickTileTapped() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await setupTimezone();
    await ReminderNotifications.init();
    await ReminderNotifications.takeFromTile();
  } finally {
    // Lets the service release this short-lived engine.
    await const MethodChannel('fr.pergens.lubio/tile').invokeMethod<void>('done').catchError((_) {});
  }
}

class LubioApp extends StatelessWidget {
  const LubioApp({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return MaterialApp(
      title: 'Lubio',
      debugShowCheckedModeBanner: false,
      theme: lubioTheme(dark: false, accent: s.accent),
      darkTheme: lubioTheme(dark: true, accent: s.accent),
      themeMode: s.themeMode,
      // French or English: the system language when supported, or the one
      // chosen in the settings. System widgets (pickers…) follow.
      locale: s.locale,
      supportedLocales: supportedLocales,
      localizationsDelegates: const [L10n.delegate, ...GlobalMaterialLocalizations.delegates],
      // The lock screen covers everything, sheets and dialogs included, and
      // hides the app from screen readers while it is shown.
      builder: (context, child) => Stack(
        children: [
          ExcludeSemantics(excluding: s.locked, child: child!),
          if (s.locked) const Positioned.fill(child: LockScreen()),
        ],
      ),
      home: !s.loaded
          ? const SizedBox()
          : s.vaultLocked
          ? const WebUnlockScreen()
          : s.dataError
          ? const DataErrorScreen()
          : s.onboarded
          ? const HomeShell()
          : const OnboardingScreen(),
    );
  }
}
