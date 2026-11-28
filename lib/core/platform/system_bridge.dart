// SPDX-License-Identifier: GPL-3.0-or-later
//
// Dart side of the "fr.pergens.lubio/system" channel (see MainActivity.kt).
// Every call degrades gracefully on the web, in tests and on old Android.

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class SystemBridge {
  SystemBridge._();

  static const _channel = MethodChannel('fr.pergens.lubio/system');

  static bool get _android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// System accent as (fill, text on light background), Android 12+ only.
  static Future<(int, int)?> accentColors() async {
    if (!_android) return null;
    try {
      final list = await _channel.invokeListMethod<int>('accentColors');
      if (list == null || list.length < 2) return null;
      return (list[0], list[1]);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  static Future<bool> isIgnoringBatteryOptimizations() async {
    if (!_android) return true;
    try {
      return await _channel.invokeMethod<bool>('isIgnoringBatteryOptimizations') ?? false;
    } on Exception {
      return false;
    }
  }

  static Future<void> requestIgnoreBatteryOptimizations() async {
    if (!_android) return;
    try {
      await _channel.invokeMethod<bool>('requestIgnoreBatteryOptimizations');
    } on Exception {
      // Nothing else to try.
    }
  }

  /// Icon of the app on the home screen can be changed (Android only).
  static bool get canChangeLauncherIcon => _android;

  /// 'lubio' | 'agenda' | 'notes' | 'weather' | 'calc'
  static Future<String?> launcherIcon() async {
    if (!_android) return null;
    try {
      return await _channel.invokeMethod<String>('launcherIcon');
    } on Exception {
      return null;
    }
  }

  static Future<bool> setLauncherIcon(String name) async {
    if (!_android) return false;
    try {
      return await _channel.invokeMethod<bool>('setLauncherIcon', name) ?? false;
    } on Exception {
      return false;
    }
  }

  /// "Taken ✓" tile of the Quick Settings (Android only).
  static bool get hasQuickTile => _android;

  /// Translated label and icon of the tile (neutral: disguised or discreet).
  static Future<void> setQuickTile(String label, {required bool neutral}) async {
    if (!_android) return;
    try {
      await _channel.invokeMethod<bool>('setQuickTile', {'label': label, 'neutral': neutral});
    } on Exception {
      // Old build of the native side: the default label stays.
    }
  }

  /// Asks the system to add the tile (Android 13+). False: add it by hand.
  static Future<bool> addQuickTile(String label) async {
    if (!_android) return false;
    try {
      return await _channel.invokeMethod<bool>('addQuickTile', {'label': label}) ?? false;
    } on Exception {
      return false;
    }
  }

  /// Copies a secret (backup code): hidden from the clipboard preview and
  /// from keyboard suggestions on Android 13+.
  static Future<void> copySecret(String text) async {
    if (_android) {
      try {
        if (await _channel.invokeMethod<bool>('copySecret', text) ?? false) return;
      } on Exception {
        // Old build of the native side.
      }
    }
    await Clipboard.setData(ClipboardData(text: text));
  }

  /// Asks the launcher to place the home screen widget (Android 8+).
  /// False: add it by hand.
  static Future<bool> addHomeWidget() async {
    if (!_android) return false;
    try {
      return await _channel.invokeMethod<bool>('addHomeWidget') ?? false;
    } on Exception {
      return false;
    }
  }

  /// Whether a saved file can be opened in another app (Android only).
  static bool get canOpenDocuments => _android;

  /// Saves [bytes] where the user chooses (system dialog) and returns the
  /// file's content:// URI, for [openDocument]; null if cancelled. Android only.
  static Future<String?> saveDocument(String name, String mimeType, Uint8List bytes) =>
      _channel.invokeMethod<String>('saveDocument', {'name': name, 'mime': mimeType, 'bytes': bytes});

  /// Opens a saved file (content:// URI) in the app chosen by the user.
  static Future<bool> openDocument(String uri, String mimeType) async {
    if (!_android) return false;
    try {
      return await _channel.invokeMethod<bool>('openDocument', {'uri': uri, 'mime': mimeType}) ?? false;
    } on Exception {
      return false;
    }
  }

  /// Hides the app content in the recent apps screen (FLAG_SECURE).
  static Future<void> setSecure(bool on) async {
    if (!_android) return;
    try {
      await _channel.invokeMethod<bool>('setSecure', on);
    } on Exception {
      // Not critical.
    }
  }

  /// Used when the notification permission was refused for good: Android no
  /// longer shows the prompt, the user has to switch it on in the settings.
  static Future<void> openNotificationSettings() async {
    if (!_android) return;
    try {
      await _channel.invokeMethod<bool>('openNotificationSettings');
    } on Exception {
      // Nothing else to try.
    }
  }
}
