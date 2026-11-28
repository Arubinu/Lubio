// SPDX-License-Identifier: GPL-3.0-or-later
//
// Encrypted backup file, to move Lubio to another phone (or keep a copy).
//
// File = JSON envelope:
//   { "format": "lubio-backup", "version": 1,
//     "kdf": { "name": "pbkdf2-hmac-sha256", "iterations": n, "salt": b64 },
//     "cipher": { "name": "aes-256-gcm", "nonce": b64, "mac": b64 },
//     "data": b64 }
// The key is derived from a code chosen (or generated) at export time; the
// same code is asked at import. Without it the file cannot be read, and
// Lubio has no way to recover it.

import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';

import '../intake/intake_store.dart';
import '../model/journal.dart';
import '../model/profile.dart';
import '../model/treatment.dart';

const backupFormat = 'lubio-backup';
const backupVersion = 1;
const backupIterations = 150000;

/// Accepted at import: a crafted file cannot freeze the app with a huge
/// count, nor weaken a file with a tiny one.
const _minIterations = 100000;
const _maxIterations = 5000000;
const minBackupCodeLength = 8;
const _aad = 'lubio-backup:1';

enum BackupError { notABackup, unsupportedVersion, wrongCode }

class BackupException implements Exception {
  const BackupException(this.error);

  final BackupError error;

  @override
  String toString() => 'BackupException(${error.name})';
}

/// Everything a backup carries. The app lock is left out on purpose: it
/// belongs to a device, and a forgotten code must not follow the data.
class BackupContent {
  const BackupContent({
    required this.exportedAt,
    required this.treatments,
    required this.intakes,
    required this.journal,
    required this.settings,
    this.profiles = const [],
  });

  final DateTime exportedAt;
  final List<Treatment> treatments;
  final List<IntakeRecord> intakes;
  final List<JournalEntry> journal;
  final List<Profile> profiles;

  /// reminders, reminderMinutes, stealth, theme, accent, supplyAlerts,
  /// yesterdayCheck.
  final Map<String, Object?> settings;

  Map<String, Object?> toJson() => {
    'exportedAt': exportedAt.toIso8601String(),
    'treatments': [for (final t in treatments) t.toJson()],
    'intakes': [for (final r in intakes) r.toJson()],
    'journal': [for (final e in journal) e.toJson()],
    if (profiles.isNotEmpty) 'profiles': [for (final p in profiles) p.toJson()],
    'settings': settings,
  };

  factory BackupContent.fromJson(Map<String, Object?> j) => BackupContent(
    exportedAt: DateTime.parse(j['exportedAt']! as String),
    treatments: [for (final e in j['treatments']! as List) Treatment.fromJson(e as Map<String, Object?>)],
    intakes: [for (final e in j['intakes']! as List) IntakeRecord.fromJson(e as Map<String, Object?>)],
    journal: [for (final e in j['journal'] as List? ?? const []) JournalEntry.fromJson(e as Map<String, Object?>)],
    profiles: [for (final e in j['profiles'] as List? ?? const []) Profile.fromJson(e as Map<String, Object?>)],
    settings: Map<String, Object?>.from(j['settings'] as Map? ?? const {}),
  );

  /// Everything, or only the person [profileId]: their treatments, history
  /// and journal, as the data of a single person (no profile list).
  static Future<BackupContent> collect(IntakeStore store, {String? profileId}) async {
    var treatments = await store.treatments();
    var intakes = [for (final r in await store.intakes()) if (!r.test) r];
    var journal = await store.journal();
    var profiles = await store.profiles();
    if (profileId != null) {
      treatments = [for (final t in treatments) if (t.profile == profileId) t.copyWith(profile: defaultProfileId)];
      final ids = {for (final t in treatments) t.id};
      intakes = [for (final r in intakes) if (ids.contains(r.treatmentId)) r];
      journal = [for (final e in journal) if (e.profile == profileId) e.withProfile(defaultProfileId)];
      profiles = const [];
    }
    return BackupContent(
      exportedAt: DateTime.now(),
      treatments: treatments,
      intakes: intakes,
      journal: journal,
      profiles: profiles,
      settings: await _settings(store),
    );
  }

  static Future<Map<String, Object?>> _settings(IntakeStore store) async => {
      'reminders': await store.reminderEnabled(),
      'reminderMinutes': await store.reminderMinutes(),
      'stealth': await store.stealth(),
      'theme': await store.theme(),
      'accent': await store.accent(),
      'supplyAlerts': await store.supplyAlerts(),
      'yesterdayCheck': await store.yesterdayCheck(),
  };

  /// Replaces the data of this device with the backup.
  Future<void> restore(IntakeStore store) async {
    await store.saveTreatments(treatments);
    await store.saveIntakes(intakes);
    await store.saveJournal(journal);
    await store.saveProfiles(profiles);
    final s = settings;
    if (s['reminders'] is bool) await store.setReminderEnabled(s['reminders']! as bool);
    if (s['reminderMinutes'] is int) await store.setReminderMinutes(s['reminderMinutes']! as int);
    if (s['stealth'] is bool) await store.setStealth(s['stealth']! as bool);
    if (s['theme'] is String) await store.setTheme(s['theme']! as String);
    if (s['accent'] is String) await store.setAccent(s['accent']! as String);
    if (s['supplyAlerts'] is bool) await store.setSupplyAlerts(s['supplyAlerts']! as bool);
    if (s['yesterdayCheck'] is bool) await store.setYesterdayCheck(s['yesterdayCheck']! as bool);
    await store.setOnboarded(true);
  }
}

// -----------------------------------------------------------------------------
// Codes

const _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; // no I, O, 0, 1

/// 16 characters in 4 groups (80 bits), e.g. "K7QF-2MXP-9RTA-WC3N".
String generateBackupCode([Random? random]) {
  final r = random ?? Random.secure();
  final chars = List.generate(16, (_) => _alphabet[r.nextInt(_alphabet.length)]);
  return [for (var i = 0; i < 16; i += 4) chars.sublist(i, i + 4).join()].join('-');
}

/// Spaces, dashes and case are ignored, so "k7qf 2mxp…" works too.
String normalizeBackupCode(String code) =>
    code.replaceAll(RegExp(r'[\s\-]'), '').toUpperCase();

bool isValidBackupCode(String code) => normalizeBackupCode(code).length >= minBackupCodeLength;

// -----------------------------------------------------------------------------
// Encryption

Future<SecretKey> _derive(String code, List<int> salt, int iterations) => Pbkdf2(
  macAlgorithm: Hmac.sha256(),
  iterations: iterations,
  bits: 256,
).deriveKeyFromPassword(password: normalizeBackupCode(code), nonce: salt);

Future<Uint8List> encryptBackup(BackupContent content, String code, {int iterations = backupIterations}) =>
    compute(_encryptJob, [jsonEncode(content.toJson()), code, iterations]);

Future<Uint8List> _encryptJob(List<Object> args) async {
  final clear = args[0] as String, code = args[1] as String, iterations = args[2] as int;
  final r = Random.secure();
  final salt = List<int>.generate(16, (_) => r.nextInt(256));
  final key = await _derive(code, salt, iterations);
  final box = await AesGcm.with256bits().encrypt(utf8.encode(clear), secretKey: key, aad: utf8.encode(_aad));
  final envelope = {
    'format': backupFormat,
    'version': backupVersion,
    'kdf': {'name': 'pbkdf2-hmac-sha256', 'iterations': iterations, 'salt': base64Encode(salt)},
    'cipher': {'name': 'aes-256-gcm', 'nonce': base64Encode(box.nonce), 'mac': base64Encode(box.mac.bytes)},
    'data': base64Encode(box.cipherText),
  };
  return Uint8List.fromList(utf8.encode(jsonEncode(envelope)));
}

/// Throws [BackupException] for a file that is not a Lubio backup, a newer
/// format, or a wrong code.
///
/// [minIterations] is only lowered by tests (fast files).
Future<BackupContent> decryptBackup(Uint8List bytes, String code, {@visibleForTesting int minIterations = _minIterations}) async {
  final json = await compute(_decryptJob, [bytes, code, minIterations]);
  try {
    return BackupContent.fromJson(jsonDecode(json) as Map<String, Object?>);
  } on Object {
    // Readable but not the expected content.
    throw const BackupException(BackupError.notABackup);
  }
}

Future<String> _decryptJob(List<Object> args) async {
  final bytes = args[0] as Uint8List, code = args[1] as String, minIterations = args[2] as int;
  final Map<String, Object?> env;
  try {
    env = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
  } on FormatException {
    throw const BackupException(BackupError.notABackup);
  } on TypeError {
    throw const BackupException(BackupError.notABackup);
  }
  if (env['format'] != backupFormat) throw const BackupException(BackupError.notABackup);
  if (env['version'] is! int || (env['version']! as int) > backupVersion) {
    throw const BackupException(BackupError.unsupportedVersion);
  }
  try {
    final kdf = env['kdf']! as Map<String, Object?>;
    final cipher = env['cipher']! as Map<String, Object?>;
    final iterations = kdf['iterations']! as int;
    if (iterations < minIterations || iterations > _maxIterations) {
      throw const BackupException(BackupError.notABackup);
    }
    final key = await _derive(code, base64Decode(kdf['salt']! as String), iterations);
    final clear = await AesGcm.with256bits().decrypt(
      SecretBox(
        base64Decode(env['data']! as String),
        nonce: base64Decode(cipher['nonce']! as String),
        mac: Mac(base64Decode(cipher['mac']! as String)),
      ),
      secretKey: key,
      aad: utf8.encode(_aad),
    );
    return utf8.decode(clear);
  } on SecretBoxAuthenticationError {
    throw const BackupException(BackupError.wrongCode);
  } on TypeError {
    throw const BackupException(BackupError.notABackup);
  } on FormatException {
    throw const BackupException(BackupError.notABackup);
  }
}

String backupFileName(DateTime d) =>
    'lubio-sauvegarde-${dayKey(d)}.lubio';
