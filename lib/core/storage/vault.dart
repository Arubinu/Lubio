// SPDX-License-Identifier: GPL-3.0-or-later
//
// Encryption at rest of the health data (treatments, intakes, journal).
//
// A random 256-bit key is created on first use and kept by the system's
// secure storage (Android Keystore). Each value is sealed with AES-256-GCM
// and a fresh nonce: "enc1:" + base64(nonce | ciphertext | mac).
// Settings that say nothing about health (theme, accent…) stay in clear.
//
// The key never leaves the device and is not part of Android backups, which
// is why cloud backup is disabled in the manifest: restored data would be
// unreadable without it. Moving to a new phone goes through the encrypted
// export instead (see backup.dart).

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The stored data cannot be decrypted (key lost, e.g. after a system
/// restore). Only an import or a reset can recover from it.
class VaultException implements Exception {
  const VaultException(this.message);

  final String message;

  @override
  String toString() => 'VaultException: $message';
}

/// Web app protected by a passkey or a passphrase, not unlocked yet.
class VaultLockedException extends VaultException {
  const VaultLockedException() : super('locked');
}

abstract class KeyProvider {
  Future<List<int>> loadOrCreate();
}

/// Key kept in the platform secure storage (Android Keystore).
class SecureStorageKeyProvider implements KeyProvider {
  static const _name = 'lubio.dataKey.v1';
  static const _storage = FlutterSecureStorage();

  @override
  Future<List<int>> loadOrCreate() async {
    final existing = await _storage.read(key: _name);
    if (existing != null) return base64Decode(existing);
    final r = Random.secure();
    final key = List<int>.generate(32, (_) => r.nextInt(256));
    await _storage.write(key: _name, value: base64Encode(key));
    return key;
  }

  /// Erases the key (web: once the data has moved to the browser vault).
  static Future<void> forget() => _storage.delete(key: _name);
}

/// Fixed key, for tests.
class MemoryKeyProvider implements KeyProvider {
  MemoryKeyProvider([List<int>? key]) : key = key ?? List<int>.generate(32, (i) => i);

  final List<int> key;

  @override
  Future<List<int>> loadOrCreate() async => key;
}

class Vault {
  Vault(this._keys);

  final KeyProvider _keys;
  static final _aes = AesGcm.with256bits();
  static const _prefix = 'enc1:';

  /// One key per isolate, read once (the secure storage is slow).
  SecretKey? _key;

  /// Shared instance using the platform secure storage.
  static Vault platform = Vault(SecureStorageKeyProvider());

  Future<SecretKey> _secret() async => _key ??= SecretKey(await _keys.loadOrCreate());

  static bool isSealed(String value) => value.startsWith(_prefix);

  Future<String> seal(String clear) async {
    final box = await _aes.encrypt(utf8.encode(clear), secretKey: await _secret());
    return _prefix + base64Encode(box.concatenation());
  }

  Future<String> open(String sealed) async {
    if (!isSealed(sealed)) throw const VaultException('not sealed');
    try {
      final bytes = base64Decode(sealed.substring(_prefix.length));
      final box = SecretBox.fromConcatenation(
        Uint8List.fromList(bytes),
        nonceLength: _aes.nonceLength,
        macLength: _aes.macAlgorithm.macLength,
      );
      return utf8.decode(await _aes.decrypt(box, secretKey: await _secret()));
    } on SecretBoxAuthenticationError {
      throw const VaultException('wrong key');
    } on FormatException {
      throw const VaultException('corrupted');
    }
  }
}
