// SPDX-License-Identifier: GPL-3.0-or-later
//
// Web version of the vault: the key lives in the browser, non-extractable,
// opened as chosen by the user (web/lubio_vault.js does the cryptography).

import 'dart:js_interop';

import 'vault.dart';
import 'web_protection.dart';

@JS('lubioVault')
external _Js? get _js;

extension type _Js._(JSObject _) implements JSObject {
  external JSString mode();
  external JSBoolean ready();
  external JSPromise<JSBoolean> passkeySupported();
  external JSPromise<JSAny?> setupDevice();
  external JSPromise<JSBoolean> unlockDevice();
  external JSPromise<JSAny?> setupPassphrase(JSString phrase);
  external JSPromise<JSBoolean> unlockPassphrase(JSString phrase);
  external JSPromise<JSAny?> setupPasskey(JSString name);
  external JSPromise<JSBoolean> unlockPasskey();
  external JSPromise<JSString> seal(JSString text);
  external JSPromise<JSString> open(JSString sealed);
  external JSPromise<JSAny?> reset();
}

class WebVault extends Vault {
  WebVault() : super(MemoryKeyProvider());

  /// The script is part of the page (web/index.html).
  static bool get available => _js != null;

  _Js get _v => _js!;

  /// Null: never set up in this browser.
  WebProtection? get protection => switch (_v.mode().toDart) {
    'device' => WebProtection.device,
    'passkey' => WebProtection.passkey,
    'passphrase' => WebProtection.passphrase,
    _ => null,
  };

  bool get unlocked => _v.ready().toDart;

  Future<bool> passkeySupported() async => (await _v.passkeySupported().toDart).toDart;

  Future<bool> unlockDevice() async => (await _v.unlockDevice().toDart).toDart;

  Future<bool> unlockPasskey() async => (await _v.unlockPasskey().toDart).toDart;

  Future<bool> unlockPassphrase(String phrase) async => (await _v.unlockPassphrase(phrase.toJS).toDart).toDart;

  /// A new data key, opened the chosen way. Throws when cancelled or not
  /// possible; the current key then stays.
  Future<void> setup(WebProtection mode, {String? passphrase, String name = 'Lubio'}) async {
    switch (mode) {
      case WebProtection.device:
        await _v.setupDevice().toDart;
      case WebProtection.passkey:
        await _v.setupPasskey(name.toJS).toDart;
      case WebProtection.passphrase:
        await _v.setupPassphrase(passphrase!.toJS).toDart;
    }
  }

  Future<void> reset() async => _v.reset().toDart;

  @override
  Future<String> seal(String clear) async {
    if (!unlocked) throw const VaultLockedException();
    return (await _v.seal(clear.toJS).toDart).toDart;
  }

  @override
  Future<String> open(String sealed) async {
    if (!Vault.isSealed(sealed)) throw const VaultException('not sealed');
    if (!unlocked) throw const VaultLockedException();
    try {
      return (await _v.open(sealed.toJS).toDart).toDart;
    } on Object {
      throw const VaultException('wrong key');
    }
  }
}
