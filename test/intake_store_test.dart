// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:lubio/core/intake/intake_store.dart';
import 'package:lubio/core/storage/vault.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    Vault.platform = Vault(MemoryKeyProvider());
  });

  test('dayKey pads month and day', () {
    expect(dayKey(DateTime(2026, 3, 7, 23, 59)), '2026-03-07');
  });

  test('a day can only be validated once', () async {
    final store = IntakeStore();
    final first = IntakeRecord(
      day: '2026-11-27',
      takenAt: DateTime(2026, 11, 27, 18, 2),
      source: IntakeSource.notification,
    );
    expect(await store.addIntake(first), isTrue);
    expect(
      await store.addIntake(
        IntakeRecord(
          day: '2026-11-27',
          takenAt: DateTime(2026, 11, 27, 18, 20),
          source: IntakeSource.app,
        ),
      ),
      isFalse,
    );
    final today = await store.intakeFor('2026-11-27');
    expect(today?.source, IntakeSource.notification);
  });

  test('test intakes do not count as the day dose', () async {
    final store = IntakeStore();
    await store.addIntake(
      IntakeRecord(
        day: '2026-11-27',
        takenAt: DateTime(2026, 11, 27, 10),
        source: IntakeSource.notification,
        test: true,
      ),
    );
    expect(await store.intakeFor('2026-11-27'), isNull);
    expect(await store.intakes(), hasLength(1));
  });

  test('undo removes only the real intake', () async {
    final store = IntakeStore();
    await store.addIntake(
      IntakeRecord(day: '2026-11-27', takenAt: DateTime(2026, 11, 27, 10), source: IntakeSource.app, test: true),
    );
    await store.addIntake(
      IntakeRecord(day: '2026-11-27', takenAt: DateTime(2026, 11, 27, 18), source: IntakeSource.app),
    );
    await store.removeIntakeFor('2026-11-27');
    expect(await store.intakeFor('2026-11-27'), isNull);
    expect(await store.intakes(), hasLength(1));
  });

  test('reminder defaults to 18:00, disabled', () async {
    final store = IntakeStore();
    expect(await store.reminderMinutes(), 18 * 60);
    expect(await store.reminderEnabled(), isFalse);
  });

  test('on-demand entries: one can be moved or deleted, the others stay', () async {
    final store = IntakeStore();
    IntakeRecord prn(int hour) => IntakeRecord(
      day: '2026-11-27',
      takenAt: DateTime(2026, 11, 27, hour),
      source: IntakeSource.app,
      treatmentId: 'prn',
    );
    await store.addIntake(prn(8), allowMultiple: true);
    await store.addIntake(prn(14), allowMultiple: true);
    await store.replaceIntake(
      prn(8),
      IntakeRecord(day: '2026-11-26', takenAt: DateTime(2026, 11, 26, 22), source: IntakeSource.app, treatmentId: 'prn'),
    );
    var all = await store.intakes();
    expect(all.map((r) => r.takenAt.hour), [14, 22]);
    expect(all.last.day, '2026-11-26');
    await store.replaceIntake(prn(14), null);
    all = await store.intakes();
    expect(all.single.takenAt, DateTime(2026, 11, 26, 22));
  });
}
