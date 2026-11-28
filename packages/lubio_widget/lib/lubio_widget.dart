// SPDX-License-Identifier: GPL-3.0-or-later
//
// Data of the home screen widget, written from any isolate (app, notification
// action, Quick Settings tile). Android only; does nothing elsewhere.

import 'package:flutter/services.dart';

const _channel = MethodChannel('fr.pergens.lubio/widget');

/// Stores [json] for the widget and redraws it. Returns false when nothing
/// was stored: no widget on the home screen (the data is then erased, so no
/// treatment name lies outside the encrypted storage), or no widget support
/// (web, tests, old build).
Future<bool> updateHomeWidget(String json) async {
  try {
    return await _channel.invokeMethod<bool>('update', json) ?? false;
  } on Exception {
    return false;
  } on Error {
    return false;
  }
}
