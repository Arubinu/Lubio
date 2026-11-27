// SPDX-License-Identifier: GPL-3.0-or-later
//
// The backup code field at import works with password managers: a password
// field paired with an invisible username in the app language.

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lubio/app/app_state.dart';
import 'package:lubio/app/theme.dart';
import 'package:lubio/core/intake/intake_store.dart';
import 'package:lubio/core/storage/vault.dart';
import 'package:lubio/features/backup/backup_screens.dart';
import 'package:lubio/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

Future<void> _pump(WidgetTester tester, String language) async {
  debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
  SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
  Vault.platform = Vault(MemoryKeyProvider());
  late AppState state;
  await tester.runAsync(() async {
    await IntakeStore().setLanguage(language);
    state = AppState();
    await state.refresh();
  });
  await tester.pumpWidget(
    AppScope(
      state: state,
      child: MaterialApp(
        theme: lubioTheme(dark: true),
        locale: state.locale,
        supportedLocales: supportedLocales,
        localizationsDelegates: const [L10n.delegate, ...GlobalMaterialLocalizations.delegates],
        home: ImportBackupScreen(initialFile: ('lubio.lubio', Uint8List.fromList([1, 2, 3]))),
      ),
    ),
  );
  await tester.pump();
  debugDefaultTargetPlatformOverride = null;
}

TextField _field(WidgetTester tester, String hint) => tester
    .widgetList<TextField>(find.byType(TextField))
    .singleWhere((f) => f.autofillHints?.contains(hint) ?? false);

void main() {
  for (final (lang, username) in [('fr', 'Sauvegarde Lubio'), ('en', 'Lubio backup')]) {
    testWidgets('$lang: password field + invisible username "$username"', (tester) async {
      await _pump(tester, lang);

      final password = _field(tester, AutofillHints.password);
      final user = _field(tester, AutofillHints.username);
      expect(user.controller!.text, username);

      // Both in the same autofill group, so managers see the pair.
      final group = find.byType(AutofillGroup);
      expect(find.descendant(of: group, matching: find.byWidget(password)), findsOneWidget);
      expect(find.descendant(of: group, matching: find.byWidget(user)), findsOneWidget);

      // The username is invisible and not read by screen readers.
      final userFinder = find.byWidget(user);
      expect(
        tester.widget<Opacity>(find.ancestor(of: userFinder, matching: find.byType(Opacity)).first).opacity,
        0,
      );
      expect(find.ancestor(of: userFinder, matching: find.byType(ExcludeSemantics)), findsWidgets);
      expect(tester.getSize(userFinder).height, lessThanOrEqualTo(1));

      // A value written into it by a manager is put back.
      user.onChanged!('autre chose');
      expect(user.controller!.text, username);
    });
  }
}
