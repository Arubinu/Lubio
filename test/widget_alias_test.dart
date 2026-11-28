// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter_test/flutter_test.dart';
import 'package:lubio/core/intake/intake_store.dart';
import 'package:lubio/core/storage/vault.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
    Vault.platform = Vault(MemoryKeyProvider());
  });

  test('the widget hides names while locked by default', () async {
    expect(await IntakeStore().widgetAliasWhenLocked(), isTrue);
  });

  test('the widget can follow the stealth mode only', () async {
    await IntakeStore().setWidgetAliasWhenLocked(false);
    expect(await IntakeStore().widgetAliasWhenLocked(), isFalse);
  });
}
