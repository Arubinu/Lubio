// SPDX-License-Identifier: GPL-3.0-or-later
//
// Outside the web: no browser vault (Android uses the Keystore).

import 'vault.dart';
import 'web_protection.dart';

class WebVault extends Vault {
  WebVault() : super(MemoryKeyProvider());

  static bool get available => false;

  WebProtection? get protection => null;

  bool get unlocked => false;

  Future<bool> passkeySupported() async => false;

  Future<bool> unlockDevice() async => false;

  Future<bool> unlockPasskey() async => false;

  Future<bool> unlockPassphrase(String phrase) async => false;

  Future<void> prepare(WebProtection mode, {String? passphrase, String name = 'Lubio'}) =>
      throw UnsupportedError('web only');

  Vault get next => throw UnsupportedError('web only');

  void commit() {}

  void cancel() {}

  Future<void> setup(WebProtection mode, {String? passphrase}) => throw UnsupportedError('web only');

  Future<void> reset() async {}
}
