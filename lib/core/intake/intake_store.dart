// SPDX-License-Identifier: GPL-3.0-or-later
//
// Storage of treatments, intakes, journal and settings, encrypted by Vault.
// Uses SharedPreferencesAsync (no in-memory cache) because the notification
// action handler runs in a separate background isolate: both isolates must
// always read the latest values from disk.

import 'dart:convert';
import 'dart:ui' show Locale;

import 'package:shared_preferences/shared_preferences.dart';

import '../model/journal.dart';
import '../model/profile.dart';
import '../model/treatment.dart';
import '../../l10n/l10n.dart';
import '../storage/vault.dart';

/// Where a dose validation came from.
enum IntakeSource { notification, app }

enum IntakeStatus { taken, missed }

class IntakeRecord {
  const IntakeRecord({
    required this.day,
    required this.takenAt,
    required this.source,
    this.treatmentId = mainTreatmentId,
    this.status = IntakeStatus.taken,
    this.test = false,
    this.dose = 0,
    this.quantity,
    this.strength,
  });

  /// Local calendar day of the planned dose, `yyyy-MM-dd`.
  final String day;
  final DateTime takenAt;
  final IntakeSource source;
  final String treatmentId;
  final IntakeStatus status;

  /// Validations of the "test notification" do not count as the day's dose.
  final bool test;

  /// Index of the dose in the day (several doses a day), 0 for the first.
  final int dose;

  /// Quantity and strength at the time of the record: later changes of the
  /// treatment do not rewrite the history. Null for old records.
  final double? quantity;
  final String? strength;

  Map<String, Object?> toJson() => {
    'day': day,
    'takenAt': takenAt.toIso8601String(),
    'source': source.name,
    'treatmentId': treatmentId,
    'status': status.name,
    'test': test,
    if (dose != 0) 'dose': dose,
    if (quantity != null) 'quantity': quantity,
    if (strength != null) 'strength': strength,
  };

  factory IntakeRecord.fromJson(Map<String, Object?> json) => IntakeRecord(
    day: json['day']! as String,
    takenAt: DateTime.parse(json['takenAt']! as String),
    source: IntakeSource.values.byName(json['source']! as String),
    treatmentId: json['treatmentId'] as String? ?? mainTreatmentId,
    status: IntakeStatus.values.byName(json['status'] as String? ?? 'taken'),
    test: json['test'] as bool? ?? false,
    dose: json['dose'] as int? ?? 0,
    quantity: (json['quantity'] as num?)?.toDouble(),
    strength: json['strength'] as String?,
  );
}

/// `yyyy-MM-dd` key of a local date.
String dayKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

class IntakeStore {
  IntakeStore([SharedPreferencesAsync? prefs, Vault? vault])
    : _prefs = prefs ?? SharedPreferencesAsync(),
      _vault = vault ?? Vault.platform;

  final SharedPreferencesAsync _prefs;
  final Vault _vault;

  // Health data, encrypted (see vault.dart).
  static const _kIntakesSealed = 'intakes.enc';
  static const _kTreatmentsSealed = 'treatments.enc';
  static const _kJournalSealed = 'journal.enc';
  static const _kProfilesSealed = 'profiles.enc';

  static const _kReminderEnabled = 'reminder.enabled';
  static const _kReminderMinutes = 'reminder.minutes';
  static const _kStealth = 'ui.stealth';
  static const _kTheme = 'ui.theme';
  static const _kAccent = 'ui.accent';
  static const _kOnboarded = 'ui.onboarded';
  static const _kSupplyAlerts = 'alerts.supply';

  /// Default reminder time: 18:00 (as in the UI mockup).
  static const defaultReminderMinutes = 18 * 60;

  Future<String?> _readSealed(String key) async {
    final v = await _prefs.getString(key);
    return v == null ? null : _vault.open(v);
  }

  Future<void> _writeSealed(String key, String clear) async =>
      _prefs.setString(key, await _vault.seal(clear));

  static const _sealedKeys = [_kIntakesSealed, _kTreatmentsSealed, _kJournalSealed, _kProfilesSealed];

  /// Every encrypted value, decrypted (to encrypt it again with a new key).
  Future<Map<String, String>> openAll() async => {
    for (final k in _sealedKeys) k: ?await _readSealed(k),
  };

  /// Writes back what [openAll] returned, encrypted with this store's vault.
  /// Everything is encrypted first, then [beforeWrite] runs (switch of key)
  /// and the values are written right after it, with no pause in between.
  Future<void> sealAll(Map<String, String> clear, {void Function()? beforeWrite}) async {
    final sealed = {for (final e in clear.entries) e.key: await _vault.seal(e.value)};
    beforeWrite?.call();
    for (final e in sealed.entries) {
      await _prefs.setString(e.key, e.value);
    }
  }

  // ---------------------------------------------------------------------------
  // Intakes

  Future<List<IntakeRecord>> intakes() async {
    final sealed = await _readSealed(_kIntakesSealed);
    if (sealed == null) return [];
    final list = [
      for (final e in jsonDecode(sealed) as List) IntakeRecord.fromJson(e as Map<String, Object?>),
    ];
    list.sort((a, b) => b.takenAt.compareTo(a.takenAt));
    return list;
  }

  Future<void> saveIntakes(List<IntakeRecord> all) => _writeSealed(
    _kIntakesSealed,
    jsonEncode([for (final r in all) r.toJson()]),
  );

  Future<void> _save(List<IntakeRecord> all) => saveIntakes(all);

  /// The real (non-test) record of [treatmentId] for [day] and [dose].
  Future<IntakeRecord?> intakeFor(
    String day, {
    String treatmentId = mainTreatmentId,
    int dose = 0,
  }) async {
    for (final r in await intakes()) {
      if (r.day == day && r.treatmentId == treatmentId && r.dose == dose && !r.test) return r;
    }
    return null;
  }

  /// Records an intake. Returns false if the day was already recorded
  /// (avoids double counting when two notifications are acted on).
  /// [allowMultiple] is used for on-demand treatments.
  Future<bool> addIntake(IntakeRecord record, {bool allowMultiple = false}) async {
    final all = await intakes();
    if (!record.test &&
        !allowMultiple &&
        all.any((r) => r.day == record.day && r.treatmentId == record.treatmentId && r.dose == record.dose && !r.test)) {
      return false;
    }
    all.add(record);
    await _save(all);
    return true;
  }

  /// Replaces the record of the record's day (edit from the blister).
  Future<void> setIntake(IntakeRecord record) async {
    final all = await intakes()
      ..removeWhere((r) => r.day == record.day && r.treatmentId == record.treatmentId && r.dose == record.dose && !r.test);
    all.add(record);
    await _save(all);
  }

  /// Replaces one record (same treatment, day and time) by [updated], or
  /// removes it when [updated] is null. Used for on-demand doses, which can
  /// have several records a day.
  Future<void> replaceIntake(IntakeRecord old, IntakeRecord? updated) async {
    final all = await intakes();
    final i = all.indexWhere(
      (r) => r.treatmentId == old.treatmentId && r.day == old.day && r.takenAt == old.takenAt && r.test == old.test,
    );
    if (i < 0) return;
    if (updated == null) {
      all.removeAt(i);
    } else {
      all[i] = updated;
    }
    await _save(all);
  }

  /// Removes the real record of [day] and [dose] (the "Annuler" button).
  Future<void> removeIntakeFor(String day, {String treatmentId = mainTreatmentId, int dose = 0}) async {
    final all = await intakes()
      ..removeWhere((r) => r.day == day && r.treatmentId == treatmentId && r.dose == dose && !r.test);
    await _save(all);
  }

  // ---------------------------------------------------------------------------
  // Treatments

  Future<List<Treatment>> treatments() async {
    final raw = await _readSealed(_kTreatmentsSealed);
    if (raw == null) return [];
    return [
      for (final e in jsonDecode(raw) as List) Treatment.fromJson(e as Map<String, Object?>),
    ];
  }

  Future<void> saveTreatments(List<Treatment> list) => _writeSealed(
    _kTreatmentsSealed,
    jsonEncode([for (final t in list) t.toJson()]),
  );

  // ---------------------------------------------------------------------------
  // Journal

  Future<List<JournalEntry>> journal() async {
    final raw = await _readSealed(_kJournalSealed);
    if (raw == null) return [];
    final list = [
      for (final e in jsonDecode(raw) as List) JournalEntry.fromJson(e as Map<String, Object?>),
    ];
    list.sort((a, b) => b.at.compareTo(a.at));
    return list;
  }

  Future<void> saveJournal(List<JournalEntry> list) => _writeSealed(
    _kJournalSealed,
    jsonEncode([for (final e in list) e.toJson()]),
  );

  Future<void> putJournalEntry(JournalEntry e) async {
    final all = await journal()
      ..removeWhere((x) => x.id == e.id);
    await saveJournal([...all, e]);
  }

  Future<void> removeJournalEntry(String id) async {
    final all = await journal()
      ..removeWhere((x) => x.id == id);
    await saveJournal(all);
  }

  Future<Treatment?> mainTreatment() async {
    for (final t in await treatments()) {
      if (t.isMain) return t;
    }
    return null;
  }

  /// Fills the app with the example data (pack on day 14, vitamin every
  /// other day, on-demand painkiller) when it is empty. Names and the journal
  /// note are in the language of [l10n] (French without it).
  Future<void> seedDemoIfEmpty({bool force = false, L10n? l10n}) async {
    if (!force && (await treatments()).isNotEmpty) return;
    final t = l10n ?? lookupL10n(const Locale('fr'));
    final now = DateTime.now();
    String daysAgo(int n) => dayKey(DateTime(now.year, now.month, now.day - n));
    final minutes = await reminderMinutes();

    await saveTreatments([
      Treatment(
        id: mainTreatmentId,
        name: t.demoPillName,
        alias: t.demoPillAlias,
        kind: RhythmKind.cyclic,
        startDate: daysAgo(13),
        minutes: minutes,
        stockCount: 18,
        stockDate: daysAgo(13),
        prescriptionEnd: dayKey(DateTime(now.year, now.month + 2, now.day)),
      ),
      Treatment(
        id: 'vitd',
        name: t.demoVitaminName,
        alias: t.demoVitaminAlias,
        kind: RhythmKind.everyNDays,
        startDate: daysAgo(1),
        minutes: 9 * 60,
        color: PillColor.cobalt,
        stockCount: 30,
        stockPerBox: 30,
        stockDate: daysAgo(1),
      ),
      Treatment(
        id: 'prn',
        name: t.demoPainkillerName,
        alias: t.demoPainkillerAlias,
        kind: RhythmKind.prn,
        startDate: daysAgo(0),
        color: PillColor.white,
        stockCount: 16,
        stockPerBox: 16,
        stockDate: daysAgo(0),
      ),
    ]);

    // History of the current pack: days 1..13 taken, day 9 late.
    final all = await intakes()
      ..removeWhere((r) => !r.test);
    for (var n = 13; n >= 1; n--) {
      final d = DateTime(now.year, now.month, now.day - n);
      final late = n == 5;
      all.add(
        IntakeRecord(
          day: dayKey(d),
          takenAt: DateTime(d.year, d.month, d.day, minutes ~/ 60, minutes % 60)
              .add(Duration(minutes: late ? 165 : (n * 7) % 25 - 10)),
          source: n.isEven ? IntakeSource.notification : IntakeSource.app,
        ),
      );
    }
    final y = DateTime(now.year, now.month, now.day - 1);
    all.add(
      IntakeRecord(
        day: dayKey(y),
        takenAt: DateTime(y.year, y.month, y.day, 9, 4),
        source: IntakeSource.notification,
        treatmentId: 'vitd',
      ),
    );
    await _save(all);

    final d3 = DateTime(now.year, now.month, now.day - 3);
    final d8 = DateTime(now.year, now.month, now.day - 8);
    await saveJournal([
      JournalEntry(
        id: 'demo1',
        day: dayKey(d3),
        at: DateTime(d3.year, d3.month, d3.day, 21, 10),
        tags: const ['headache', 'fatigue'],
        note: t.demoJournalNote,
      ),
      JournalEntry(
        id: 'demo2',
        day: dayKey(d8),
        at: DateTime(d8.year, d8.month, d8.day, 9, 30),
        tags: const ['mood'],
      ),
    ]);
  }

  // ---------------------------------------------------------------------------
  // Settings

  Future<bool> reminderEnabled() async =>
      await _prefs.getBool(_kReminderEnabled) ?? false;

  Future<void> setReminderEnabled(bool value) =>
      _prefs.setBool(_kReminderEnabled, value);

  /// Reminder time, in minutes after local midnight.
  Future<int> reminderMinutes() async =>
      await _prefs.getInt(_kReminderMinutes) ?? defaultReminderMinutes;

  Future<void> setReminderMinutes(int minutes) async {
    await _prefs.setInt(_kReminderMinutes, minutes);
    final list = await treatments();
    await saveTreatments([
      for (final t in list) t.isMain ? t.copyWith(minutes: minutes) : t,
    ]);
  }

  /// Home time zone when reminders keep the home time (travel option), null
  /// when they follow the phone.
  Future<String?> homeZone() => _prefs.getString('reminders.homeZone');

  Future<void> setHomeZone(String? zone) =>
      zone == null ? _prefs.remove('reminders.homeZone') : _prefs.setString('reminders.homeZone', zone);

  Future<bool> stealth() async => await _prefs.getBool(_kStealth) ?? false;

  Future<void> setStealth(bool value) => _prefs.setBool(_kStealth, value);

  /// Home screen widget: aliases while the app is locked (true), or the
  /// stealth mode setting only (false).
  Future<bool> widgetAliasWhenLocked() async => await _prefs.getBool('widget.aliasWhenLocked') ?? true;

  Future<void> setWidgetAliasWhenLocked(bool value) => _prefs.setBool('widget.aliasWhenLocked', value);

  /// 'system' | 'light' | 'dark'
  Future<String> theme() async => await _prefs.getString(_kTheme) ?? 'system';

  Future<void> setTheme(String value) => _prefs.setString(_kTheme, value);

  /// 'system' | 'fr' | 'en'
  Future<String> language() async => await _prefs.getString('ui.language') ?? 'system';

  Future<void> setLanguage(String value) => _prefs.setString('ui.language', value);

  /// Name of an [AccentChoice] (stored as a string to keep this file free
  /// of Flutter imports).
  Future<String?> accent() => _prefs.getString(_kAccent);

  Future<void> setAccent(String value) => _prefs.setString(_kAccent, value);

  /// Launcher icon chosen in the app (kept here for the notification icon,
  /// read in the background isolate too). Not part of backups.
  Future<String> launcherIcon() async => await _prefs.getString('ui.launcherIcon') ?? 'lubio';

  Future<void> setLauncherIcon(String value) => _prefs.setString('ui.launcherIcon', value);

  /// First-run tour done (or example data / backup loaded).
  Future<bool> onboarded() async => await _prefs.getBool(_kOnboarded) ?? false;

  Future<void> setOnboarded(bool value) => _prefs.setBool(_kOnboarded, value);

  /// Stock and prescription alerts (on by default).
  Future<bool> supplyAlerts() async => await _prefs.getBool(_kSupplyAlerts) ?? true;

  Future<void> setSupplyAlerts(bool value) => _prefs.setBool(_kSupplyAlerts, value);

  // Profiles ------------------------------------------------------------------

  /// People followed; empty while there is only one (nothing is shown).
  Future<List<Profile>> profiles() async {
    final sealed = await _readSealed(_kProfilesSealed);
    if (sealed == null) return [];
    return [for (final e in jsonDecode(sealed) as List) Profile.fromJson(e as Map<String, Object?>)];
  }

  Future<void> saveProfiles(List<Profile> list) =>
      _writeSealed(_kProfilesSealed, jsonEncode([for (final p in list) p.toJson()]));

  /// Person shown in the app.
  Future<String?> currentProfile() => _prefs.getString('ui.profile');

  Future<void> setCurrentProfile(String id) => _prefs.setString('ui.profile', id);

  /// The next morning, ask about the doses of the day before left without
  /// an answer (on by default).
  Future<bool> yesterdayCheck() async => await _prefs.getBool('alerts.yesterday') ?? true;

  Future<void> setYesterdayCheck(bool value) => _prefs.setBool('alerts.yesterday', value);

  /// First day the question may be about (`yyyy-MM-dd`): days before the
  /// app (or this option) was in use are never asked about.
  Future<String?> yesterdaySince() => _prefs.getString('alerts.yesterdaySince');

  Future<void> setYesterdaySince(String day) => _prefs.setString('alerts.yesterdaySince', day);

  // App lock ------------------------------------------------------------------

  /// 'none' | 'device' | 'pin'
  Future<String> lockMode() async => await _prefs.getString('lock.mode') ?? 'none';

  Future<void> setLockMode(String value) => _prefs.setString('lock.mode', value);

  /// Seconds in the background before the app locks again (0 = at once).
  Future<int> lockDelay() async => await _prefs.getInt('lock.delay') ?? 0;

  Future<void> setLockDelay(int seconds) => _prefs.setInt('lock.delay', seconds);

  /// (hash, salt, length) of the app PIN, or null.
  Future<(String, String, int)?> pin() async {
    final hash = await _prefs.getString('lock.pinHash');
    final salt = await _prefs.getString('lock.pinSalt');
    final len = await _prefs.getInt('lock.pinLength');
    if (hash == null || salt == null || len == null) return null;
    return (hash, salt, len);
  }

  Future<void> setPin(String hash, String salt, int length) async {
    await _prefs.setString('lock.pinHash', hash);
    await _prefs.setString('lock.pinSalt', salt);
    await _prefs.setInt('lock.pinLength', length);
  }

  /// Wrong codes in a row, and the end of the current pause (kept on disk so
  /// that closing the app does not reset them).
  Future<int> pinFailures() async => await _prefs.getInt('lock.failures') ?? 0;

  Future<void> setPinFailures(int n) => _prefs.setInt('lock.failures', n);

  Future<DateTime?> pinBlockedUntil() async {
    final ms = await _prefs.getInt('lock.blockedUntil');
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  Future<void> setPinBlockedUntil(DateTime? until) => until == null
      ? _prefs.remove('lock.blockedUntil')
      : _prefs.setInt('lock.blockedUntil', until.millisecondsSinceEpoch);

  Future<void> clearPin() async {
    await _prefs.remove('lock.pinHash');
    await _prefs.remove('lock.pinSalt');
    await _prefs.remove('lock.pinLength');
  }

  /// Erases every treatment, intake and setting.
  Future<void> clearAll() => _prefs.clear();
}
