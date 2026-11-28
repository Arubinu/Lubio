// SPDX-License-Identifier: GPL-3.0-or-later
//
// Encryption at rest and the encrypted backup file.

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:lubio/core/backup/backup.dart';
import 'package:lubio/core/intake/intake_store.dart';
import 'package:lubio/core/model/journal.dart';
import 'package:lubio/core/model/treatment.dart';
import 'package:lubio/core/storage/vault.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

Treatment _pill() => const Treatment(
  id: mainTreatmentId,
  name: 'Pilule secrète',
  alias: 'Routine #01',
  kind: RhythmKind.cyclic,
  startDate: '2026-11-01',
);

IntakeRecord _intake(int day) => IntakeRecord(
  day: dayKey(DateTime(2026, 11, day)),
  takenAt: DateTime(2026, 11, day, 18, 5),
  source: IntakeSource.app,
);

class _SpyVault extends Vault {
  _SpyVault(super.keys, this.events);

  final List<String> events;

  @override
  Future<String> seal(String clear) {
    events.add('seal');
    return super.seal(clear);
  }
}

void main() {
  late SharedPreferencesAsync prefs;

  setUp(() {
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
    prefs = SharedPreferencesAsync();
    Vault.platform = Vault(MemoryKeyProvider());
  });

  group('vault', () {
    test('seal / open round trip, fresh nonce every time', () async {
      final v = Vault(MemoryKeyProvider());
      final a = await v.seal('bonjour');
      final b = await v.seal('bonjour');
      expect(a, isNot(b));
      expect(Vault.isSealed(a), isTrue);
      expect(await v.open(a), 'bonjour');
    });

    test('another key cannot open the data', () async {
      final sealed = await Vault(MemoryKeyProvider()).seal('x');
      final other = Vault(MemoryKeyProvider(List.filled(32, 7)));
      await expectLater(other.open(sealed), throwsA(isA<VaultException>()));
    });

    test('tampered data is rejected', () async {
      final v = Vault(MemoryKeyProvider());
      final sealed = await v.seal('valeur');
      final bytes = base64Decode(sealed.substring(5));
      bytes[bytes.length - 1] ^= 1;
      await expectLater(v.open('enc1:${base64Encode(bytes)}'), throwsA(isA<VaultException>()));
    });

    test('change of key: everything encrypted again, the old key opens nothing', () async {
      final oldKey = Vault(MemoryKeyProvider());
      final newKey = Vault(MemoryKeyProvider(List.filled(32, 5)));
      final before = IntakeStore(null, oldKey);
      await before.saveTreatments([_pill()]);
      await before.addIntake(_intake(5));

      await IntakeStore(null, newKey).sealAll(await before.openAll());
      final after = IntakeStore(null, newKey);
      expect((await after.treatments()).single.name, 'Pilule secrète');
      expect(await after.intakes(), hasLength(1));
      await expectLater(before.treatments(), throwsA(isA<VaultException>()));
    });

    test('change of key: everything is encrypted before the switch, written right after', () async {
      final oldKey = Vault(MemoryKeyProvider());
      final store = IntakeStore(null, oldKey);
      await store.saveTreatments([_pill()]);
      await store.addIntake(_intake(5));
      final clear = await store.openAll();

      final events = <String>[];
      final newKey = _SpyVault(MemoryKeyProvider(List.filled(32, 5)), events);
      await IntakeStore(null, newKey).sealAll(clear, beforeWrite: () => events.add('switch'));
      expect(events, [...List.filled(clear.length, 'seal'), 'switch']);
      expect((await IntakeStore(null, newKey).treatments()).single.name, 'Pilule secrète');
    });
  });

  group('store', () {
    test('health data is never stored in clear', () async {
      final store = IntakeStore();
      await store.saveTreatments([_pill()]);
      await store.addIntake(_intake(3));
      await store.putJournalEntry(
        JournalEntry(id: 'j', day: '2026-11-03', at: DateTime(2026, 11, 3), note: 'note privée'),
      );
      for (final key in await prefs.getKeys()) {
        final v = await prefs.getString(key);
        if (v == null) continue;
        expect(v.contains('secrète'), isFalse, reason: key);
        expect(v.contains('privée'), isFalse, reason: key);
        expect(v.contains('2026-11-03'), isFalse, reason: key);
      }
      expect((await store.treatments()).single.name, 'Pilule secrète');
      expect((await store.journal()).single.note, 'note privée');
    });

    test('journal: add, replace, remove, newest first', () async {
      final store = IntakeStore();
      await store.putJournalEntry(JournalEntry(id: 'a', day: '2026-11-01', at: DateTime(2026, 11, 1), tags: const ['pain']));
      await store.putJournalEntry(JournalEntry(id: 'b', day: '2026-11-02', at: DateTime(2026, 11, 2)));
      await store.putJournalEntry(JournalEntry(id: 'a', day: '2026-11-01', at: DateTime(2026, 11, 1), tags: const ['mood']));
      final list = await store.journal();
      expect(list.map((e) => e.id), ['b', 'a']);
      expect(list.last.tags, ['mood']);
      await store.removeJournalEntry('b');
      expect((await store.journal()).single.id, 'a');
    });
  });

  group('backup', () {
    test('generated codes: 4 groups, unambiguous characters', () {
      final code = generateBackupCode(Random(1));
      expect(code, matches(RegExp(r'^[A-Z2-9]{4}-[A-Z2-9]{4}-[A-Z2-9]{4}-[A-Z2-9]{4}$')));
      expect(code.contains(RegExp('[IO01]')), isFalse);
      expect(normalizeBackupCode(' ab-cd efgh '), 'ABCDEFGH');
      expect(isValidBackupCode('abc-def'), isFalse);
      expect(isValidBackupCode('abcd-efgh'), isTrue);
    });

    test('round trip to another device, code typed differently', () async {
      final store = IntakeStore();
      await store.saveTreatments([_pill()]);
      await store.addIntake(_intake(5));
      await store.addIntake(
        IntakeRecord(day: '2026-11-06', takenAt: DateTime(2026, 11, 6), source: IntakeSource.app, test: true),
      );
      await store.setTheme('dark');
      await store.setAccent('rose');
      await store.setLockMode('pin');
      final content = await BackupContent.collect(store);
      expect(content.intakes, hasLength(1), reason: 'test validations are not exported');

      final file = await encryptBackup(content, 'K7QF-2MXP-9RTA-WC3N', iterations: 1000);
      expect(utf8.decode(file).contains('Pilule'), isFalse);

      // "Other device": empty storage, another data key.
      SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
      final other = IntakeStore(null, Vault(MemoryKeyProvider(List.filled(32, 9))));
      final restored = await decryptBackup(file, 'k7qf 2mxp 9rta wc3n', minIterations: 1000);
      await restored.restore(other);
      expect((await other.treatments()).single.name, 'Pilule secrète');
      expect((await other.intakes()).single.day, '2026-11-05');
      expect(await other.theme(), 'dark');
      expect(await other.accent(), 'rose');
      expect(await other.onboarded(), isTrue);
      expect(await other.lockMode(), 'none', reason: 'the lock stays on its device');
    });

    test('wrong code, foreign file, newer version', () async {
      final content = BackupContent(
        exportedAt: DateTime(2026, 11, 27),
        treatments: [_pill()],
        intakes: const [],
        journal: const [],
        settings: const {},
      );
      final file = await encryptBackup(content, 'BONCODE1', iterations: 1000);
      await expectLater(
        decryptBackup(file, 'MAUVAIS1', minIterations: 1000),
        throwsA(isA<BackupException>().having((e) => e.error, 'error', BackupError.wrongCode)),
      );
      await expectLater(
        decryptBackup(Uint8List.fromList(utf8.encode('%PDF-1.7 pas une sauvegarde')), 'BONCODE1'),
        throwsA(isA<BackupException>().having((e) => e.error, 'error', BackupError.notABackup)),
      );
      final env = jsonDecode(utf8.decode(file)) as Map<String, Object?>;
      env['version'] = backupVersion + 1;
      await expectLater(
        decryptBackup(Uint8List.fromList(utf8.encode(jsonEncode(env))), 'BONCODE1'),
        throwsA(isA<BackupException>().having((e) => e.error, 'error', BackupError.unsupportedVersion)),
      );
    });

    test('a crafted file cannot freeze the app or weaken the key', () async {
      final content = BackupContent(
        exportedAt: DateTime(2026, 11, 27),
        treatments: const [],
        intakes: const [],
        journal: const [],
        settings: const {},
      );
      final file = await encryptBackup(content, 'BONCODE1', iterations: 1000);
      // Real minimum: a file with few iterations is refused.
      await expectLater(
        decryptBackup(file, 'BONCODE1'),
        throwsA(isA<BackupException>().having((e) => e.error, 'error', BackupError.notABackup)),
      );
      final env = jsonDecode(utf8.decode(file)) as Map<String, Object?>;
      (env['kdf']! as Map<String, Object?>)['iterations'] = 2000000000;
      await expectLater(
        decryptBackup(Uint8List.fromList(utf8.encode(jsonEncode(env))), 'BONCODE1'),
        throwsA(isA<BackupException>().having((e) => e.error, 'error', BackupError.notABackup)),
      );
    });

    test('the real number of iterations stays within a usable time', () async {
      final sw = Stopwatch()..start();
      await encryptBackup(
        BackupContent(exportedAt: DateTime(2026), treatments: const [], intakes: const [], journal: const [], settings: const {}),
        'ABCDEFGH',
      );
      expect(sw.elapsed, lessThan(const Duration(seconds: 20)));
    });
  });
}
