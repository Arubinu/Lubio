// SPDX-License-Identifier: GPL-3.0-or-later
//
// Protection of the data in a browser (web app only), chosen in
// Settings > Privacy:
// - device: the key is kept by the browser, non-extractable (default);
// - passkey: fingerprint, face or device code at each opening;
// - passphrase: a phrase at each opening.
// In every case the data is encrypted; the choice is what opens the key.

import 'package:flutter/foundation.dart';

import '../intake/intake_store.dart';
import 'vault.dart';
import 'web_vault_stub.dart' if (dart.library.js_interop) 'web_vault_js.dart';

export 'web_vault_stub.dart' if (dart.library.js_interop) 'web_vault_js.dart';

enum WebProtection { device, passkey, passphrase }

/// Shortest passphrase accepted.
const minPassphraseLength = 12;

/// At startup on the web: the vault of this browser. The first time, data
/// sealed with the former key (kept in clear by the browser storage) moves
/// to the new non-extractable key. With a passkey or a passphrase, the
/// vault stays locked until the unlock screen.
Future<Vault> initWebVault() async {
  if (!kIsWeb || !WebVault.available) return Vault.platform;
  final v = WebVault();
  switch (v.protection) {
    case null:
      final legacy = IntakeStore(null, Vault(SecureStorageKeyProvider()));
      var clear = <String, String>{};
      try {
        clear = await legacy.openAll();
      } on Object {
        // Nothing readable: nothing to move.
      }
      await v.prepare(WebProtection.device);
      await IntakeStore(null, v.next).sealAll(clear, beforeWrite: v.commit);
      await SecureStorageKeyProvider.forget();
    case WebProtection.device:
      // Key gone (site data partly cleared): a new one; the old data then
      // shows the "cannot be read" screen (erase or import a backup).
      if (!await v.unlockDevice()) await v.setup(WebProtection.device);
    case WebProtection.passkey || WebProtection.passphrase:
      break;
  }
  return v;
}
