// SPDX-License-Identifier: GPL-3.0-or-later
//
// Optional app lock: either the phone's own lock (fingerprint, face, PIN,
// pattern, through the system prompt) or a code specific to Lubio.
//
// This is a privacy screen, not encryption: it keeps people who pick up the
// phone from opening the app. The code is stored as a salted, stretched
// SHA-256 hash, never in clear.

import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';

enum LockMode {
  none,

  /// The phone's lock: biometrics, or its PIN / pattern / password.
  device,

  /// A code of 4 to 6 digits, only for Lubio.
  pin;

  static LockMode parse(String v) =>
      values.firstWhere((m) => m.name == v, orElse: () => none);
}

/// Delays before the app locks again once in the background.
const lockDelays = <int>[0, 60, 300, 900];

class AppLock {
  AppLock._();

  static final _auth = LocalAuthentication();

  static bool get _android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// True when the phone has a lock screen the app can use.
  static Future<bool> deviceLockAvailable() async {
    if (!_android) return false;
    try {
      return await _auth.isDeviceSupported();
    } on Exception {
      return false;
    }
  }

  /// Shows the system prompt. Returns false when cancelled or failed.
  static Future<bool> authenticateWithDevice(String reason) async {
    if (!_android) return false;
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        persistAcrossBackgrounding: true,
      );
    } on LocalAuthException {
      return false;
    } on Exception {
      return false;
    }
  }

  static const _rounds = 20000;

  static String hashPin(String pin, String salt) {
    var bytes = utf8.encode('$salt:$pin');
    for (var i = 0; i < _rounds; i++) {
      bytes = Uint8List.fromList(sha256.convert(bytes).bytes);
    }
    return base64Encode(bytes);
  }

  static String newSalt() {
    final r = Random.secure();
    return base64Encode(List<int>.generate(16, (_) => r.nextInt(256)));
  }
}
