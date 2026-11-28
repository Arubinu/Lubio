// SPDX-License-Identifier: GPL-3.0-or-later
//
// People followed: nothing changes with one person; with two, each sees
// their own treatments and journal, and removing one keeps the others.

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lubio/app/app_state.dart';
import 'package:lubio/app/home_shell.dart';
import 'package:lubio/app/theme.dart';
import 'package:lubio/core/backup/backup.dart';
import 'package:lubio/core/intake/intake_store.dart';
import 'package:lubio/core/model/journal.dart';
import 'package:lubio/core/model/profile.dart';
import 'package:lubio/core/model/treatment.dart';
import 'package:lubio/core/storage/vault.dart';
import 'package:lubio/features/profiles/profiles.dart';
import 'package:lubio/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

Treatment _vitamin(String id) => Treatment(
  id: id,
  name: 'Vitamin $id',
  alias: 'A $id',
  kind: RhythmKind.daily,
  startDate: '2026-11-01',
);

Future<AppState> _state() async {
  // No notification plugin in tests.
  debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
  SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
  Vault.platform = Vault(MemoryKeyProvider());
  await IntakeStore().seedDemoIfEmpty();
  await IntakeStore().setOnboarded(true);
  final s = AppState();
  await s.refresh();
  return s;
}

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('one person: no profile, everything shown, as before', () async {
    final s = await _state();
    expect(s.multiProfile, isFalse);
    expect(s.profiles, isEmpty);
    expect(s.treatments.length, s.allTreatments.length);
    expect(withPerson(s.profiles, defaultProfileId, 'Pill'), 'Pill');
  });

  test('two people: each their own treatments and journal', () async {
    final s = await _state();
    final mine = s.treatments.length;
    await s.addProfile('Léa', meName: 'Me');
    expect(s.multiProfile, isTrue);
    expect(s.profiles.map((p) => p.name), ['Me', 'Léa']);
    // The new person is shown, with nothing yet.
    expect(s.profile!.name, 'Léa');
    expect(s.treatments, isEmpty);
    expect(s.main, isNull);

    await s.addTreatment(_vitamin('lea1'));
    await s.putJournalEntry(JournalEntry(id: 'j1', day: '2026-11-28', at: DateTime(2026, 11, 28), note: 'x', profile: s.profileId));
    expect(s.treatments.map((t) => t.id), ['lea1']);
    // Her first scheduled treatment takes the hero card.
    expect(s.main!.id, 'lea1');
    expect(s.journal.map((e) => e.id), ['j1']);

    await s.setProfile(defaultProfileId);
    expect(s.treatments.length, mine);
    expect(s.journal.where((e) => e.id == 'j1'), isEmpty);
    expect(s.allTreatments.length, mine + 1);
    expect(withPerson(s.profiles, s.byId('main')?.profile ?? defaultProfileId, 'Pill'), 'Me · Pill');
  });

  test('removing a person removes their data only; backups keep everyone', () async {
    final s = await _state();
    final mine = s.allTreatments.length;
    await s.addProfile('Léa', meName: 'Me');
    await s.addTreatment(_vitamin('lea1'));
    await s.takeToday(s.byId('lea1')!);
    expect(s.allIntakes.where((r) => r.treatmentId == 'lea1'), isNotEmpty);

    final backup = await BackupContent.collect(IntakeStore());
    expect(backup.profiles.length, 2);
    expect(BackupContent.fromJson(backup.toJson()).treatments.firstWhere((t) => t.id == 'lea1').profile, s.profileId);

    await s.removeProfile(s.profile!);
    expect(s.multiProfile, isFalse);
    expect(s.allTreatments.length, mine);
    expect(s.allIntakes.where((r) => r.treatmentId == 'lea1'), isEmpty);
    expect(s.treatments.length, mine);
  });

  test('backup of one person: their data only, as a single person', () async {
    final s = await _state();
    await s.addProfile('Léa', meName: 'Me');
    final lea = s.profileId;
    await s.addTreatment(_vitamin('lea1'));
    // Through AppState's store (the notification code keeps its own).
    await s.setCell(s.byId('lea1')!, DateTime.now(), takenAt: DateTime.now());
    await s.putJournalEntry(JournalEntry(id: 'j1', day: '2026-11-28', at: DateTime(2026, 11, 28), note: 'x', profile: lea));

    final only = await BackupContent.collect(IntakeStore(), profileId: lea);
    expect(only.treatments.map((t) => t.id), ['lea1']);
    expect(only.treatments.single.profile, defaultProfileId);
    expect(only.intakes.map((r) => r.treatmentId).toSet(), {'lea1'});
    expect(only.journal.single.profile, defaultProfileId);
    expect(only.profiles, isEmpty);
  });

  test('data of a person missing from the list is shown, not lost', () async {
    final s = await _state();
    await s.addProfile('Léa', meName: 'Me');
    await IntakeStore().saveTreatments([...s.allTreatments, _vitamin('orphan').copyWith(profile: 'gone')]);
    await s.setProfile(defaultProfileId);
    expect(s.treatments.map((t) => t.id), contains('orphan'));
  });

  testWidgets('names above the tabs only from two people on', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    late AppState s;
    await tester.runAsync(() async => s = await _state());
    Future<void> pump() async {
      await tester.pumpWidget(
        AppScope(
          state: s,
          child: MaterialApp(
            theme: lubioTheme(dark: false),
            locale: const Locale('en'),
            supportedLocales: supportedLocales,
            localizationsDelegates: const [L10n.delegate, ...GlobalMaterialLocalizations.delegates],
            home: const HomeShell(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
    }

    await pump();
    expect(find.byType(ChoiceChip), findsNothing);
    await tester.runAsync(() => s.addProfile('Léa', meName: 'Me'));
    await pump();
    expect(find.widgetWithText(ChoiceChip, 'Léa'), findsWidgets);
    expect(find.widgetWithText(ChoiceChip, 'Me'), findsWidgets);
    expect(find.byType(ProfileBar), findsWidgets);
    debugDefaultTargetPlatformOverride = null;
  });
}
