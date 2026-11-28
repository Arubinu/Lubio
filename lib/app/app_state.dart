// SPDX-License-Identifier: GPL-3.0-or-later
//
// App-wide state for the UI. Reads everything from IntakeStore so that a
// validation made from the notification (background isolate) and one made
// in the app always end up in the same place.

import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../core/backup/backup.dart';
import '../core/intake/intake_store.dart';
import '../core/model/journal.dart';
import '../core/model/profile.dart';
import '../core/storage/vault.dart';
import '../core/storage/web_protection.dart';
import '../l10n/l10n.dart';
import '../core/lock/app_lock.dart';
import '../core/model/treatment.dart';
import '../core/notifications/reminder_notifications.dart';
import '../core/platform/home_widget.dart';
import '../core/platform/system_bridge.dart';
import '../core/schedule/schedule.dart';
import 'theme.dart';
import '../core/time/timezone_setup.dart';

/// What the reminders need from the system, checked on every resume.
class Permissions {
  const Permissions({this.notifications = false, this.exactAlarms = false, this.battery = false});

  final bool notifications;
  final bool exactAlarms;

  /// Exempt from battery optimisation (recommended, not required).
  final bool battery;

  /// Required steps done.
  bool get essentialOk => notifications && exactAlarms;
  bool get allOk => essentialOk && battery;
  int get done => [notifications, exactAlarms, battery].where((x) => x).length;

  @override
  bool operator ==(Object other) =>
      other is Permissions &&
      other.notifications == notifications &&
      other.exactAlarms == exactAlarms &&
      other.battery == battery;

  @override
  int get hashCode => Object.hash(notifications, exactAlarms, battery);
}

enum SupplyKind { stock, prescription }

/// A stock or prescription alert shown in the app.
class SupplyWarning {
  const SupplyWarning(this.treatment, this.kind, this.date);

  final Treatment treatment;
  final SupplyKind kind;

  /// Run-out day (stock) or last day of the prescription.
  final DateTime date;
}

class AppState extends ChangeNotifier with WidgetsBindingObserver {
  AppState([IntakeStore? store]) : _store = store ?? IntakeStore();

  final IntakeStore _store;
  Timer? _poll;

  bool loaded = false;
  bool onboarded = true;

  /// Treatments, intakes and journal of the person shown (everything when
  /// only one person is followed).
  List<Treatment> treatments = const [];
  List<IntakeRecord> intakes = const [];
  List<JournalEntry> journal = const [];

  /// Every person's data, for saving, reminders and the widget.
  List<Treatment> allTreatments = const [];
  List<IntakeRecord> allIntakes = const [];
  List<JournalEntry> allJournal = const [];

  /// People followed; empty or one: nothing about profiles is shown.
  List<Profile> profiles = const [];
  String profileId = defaultProfileId;

  bool get multiProfile => profiles.length > 1;

  /// The encrypted data cannot be read on this device (key lost).
  bool dataError = false;

  /// Web app protected by a passkey or a passphrase, not unlocked yet.
  bool vaultLocked = false;
  bool stealth = false;
  bool widgetAliasWhenLocked = true;
  ThemeMode themeMode = ThemeMode.system;

  /// 'system' | 'fr' | 'en', and the language it resolves to.
  String language = 'system';
  Locale locale = const Locale('fr');
  AccentChoice accentChoice = AccentChoice.lime;
  Accent? systemAccent;
  bool remindersEnabled = false;
  bool supplyAlerts = true;

  /// Ask the next day about doses left without an answer.
  bool yesterdayCheck = true;
  String? _yesterdaySince;
  Permissions permissions = const Permissions();
  LockMode lockMode = LockMode.none;
  int lockDelay = 0;

  /// The lock screen covers the app.
  bool locked = false;
  bool deviceLockAvailable = false;

  /// Home time zone when reminders keep the home time, null: phone time.
  String? homeZone;

  /// Icon of the app on the home screen (see LauncherIconPicker).
  String launcherIcon = 'lubio';
  DateTime? _backgroundAt;
  bool _authenticating = false;
  DateTime now = DateTime.now();

  Future<void> start() async {
    WidgetsBinding.instance.addObserver(this);
    await _loadSystem();
    await refresh(reschedule: true);
    // "Pris ✓" from the notification is handled in a background isolate:
    // poll so open screens reflect it.
    _poll = Timer.periodic(const Duration(seconds: 3), (_) => refresh());
  }

  @override
  void dispose() {
    _poll?.cancel();
    _permissionRecheck?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      // The system unlock prompt itself sends the app to the background.
      if (!_authenticating) _backgroundAt ??= DateTime.now();
    }
    if (state == AppLifecycleState.resumed) {
      final since = _backgroundAt;
      _backgroundAt = null;
      if (lockMode != LockMode.none &&
          since != null &&
          DateTime.now().difference(since).inSeconds >= lockDelay) {
        locked = true;
        notifyListeners();
      }
      // Back from the system settings: permissions or the wallpaper (and so
      // the system accent) may have changed.
      _loadSystem().then((_) => refresh(reschedule: true));
      _recheckPermissionsSoon();
    }
  }

  Timer? _permissionRecheck;

  /// Android records some choices a moment after its screen closes (battery
  /// optimisation dialog, exact alarms): checked again for a few seconds,
  /// so the step turns green without touching anything.
  void _recheckPermissionsSoon() {
    _permissionRecheck?.cancel();
    var left = 6;
    _permissionRecheck = Timer.periodic(const Duration(milliseconds: 500), (t) async {
      if (--left <= 0 || permissions.allOk) t.cancel();
      final before = permissions;
      await checkPermissions(notify: false);
      if (permissions != before) notifyListeners();
    });
  }

  Future<void> _loadSystem() async {
    // Back from a trip: the phone time zone may have changed.
    await setupTimezone();
    final colors = await SystemBridge.accentColors();
    systemAccent = colors == null ? null : Accent(Color(colors.$1), Color(colors.$2));
    deviceLockAvailable = await AppLock.deviceLockAvailable();
    launcherIcon = await SystemBridge.launcherIcon() ?? await _store.launcherIcon();
    await checkPermissions();
  }

  Future<void> checkPermissions({bool notify = true}) async {
    permissions = Permissions(
      notifications: await ReminderNotifications.notificationsEnabled(),
      exactAlarms: await ReminderNotifications.exactAlarmsAllowed(),
      battery: await SystemBridge.isIgnoringBatteryOptimizations(),
    );
    if (notify) notifyListeners();
  }

  Future<void> refresh({bool reschedule = false}) async {
    if (reschedule) await ReminderNotifications.rescheduleWindow();
    try {
      onboarded = await _store.onboarded();
      allTreatments = await _store.treatments();
      allIntakes = await _store.intakes();
      allJournal = await _store.journal();
      profiles = await _store.profiles();
      dataError = false;
      vaultLocked = false;
    } on VaultLockedException {
      vaultLocked = true;
      loaded = true;
      notifyListeners();
      return;
    } on VaultException {
      dataError = true;
      loaded = true;
      notifyListeners();
      return;
    }
    final current = await _store.currentProfile();
    profileId = profiles.any((p) => p.id == current)
        ? current!
        : profiles.isEmpty
        ? defaultProfileId
        : profiles.first.id;
    final known = {for (final p in profiles) p.id};
    bool mine(String id) =>
        !multiProfile || id == profileId || (!known.contains(id) && profileId == profiles.first.id);
    treatments = [for (final t in allTreatments) if (mine(t.profile)) t];
    final ids = {for (final t in treatments) t.id};
    intakes = multiProfile ? [for (final r in allIntakes) if (ids.contains(r.treatmentId)) r] : allIntakes;
    journal = [for (final e in allJournal) if (mine(e.profile)) e];
    stealth = await _store.stealth();
    widgetAliasWhenLocked = await _store.widgetAliasWhenLocked();
    remindersEnabled = await _store.reminderEnabled();
    supplyAlerts = await _store.supplyAlerts();
    yesterdayCheck = await _store.yesterdayCheck();
    _yesterdaySince = await _store.yesterdaySince();
    if (_yesterdaySince == null && onboarded) {
      // Never about the days before this version of the app was used.
      _yesterdaySince = dayKey(DateTime.now());
      await _store.setYesterdaySince(_yesterdaySince!);
    }
    themeMode = switch (await _store.theme()) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    accentChoice = AccentChoice.parse(await _store.accent());
    language = await _store.language();
    final resolved = resolveLocale(language);
    if (resolved != locale || !loaded) {
      locale = resolved;
      await applyLocale(locale);
      setScriptFallback(locale.languageCode);
      await loadScriptFonts(locale.languageCode);
    }
    final mode = LockMode.parse(await _store.lockMode());
    if (mode != lockMode || !loaded) {
      // Locked at launch; content hidden from the recent apps screen.
      if (!loaded) locked = mode != LockMode.none;
      await SystemBridge.setSecure(mode != LockMode.none);
    }
    lockMode = mode;
    lockDelay = await _store.lockDelay();
    pinBlockedUntil = await _store.pinBlockedUntil();
    homeZone = await _store.homeZone();
    plannedShift = zoneShift(homeZone);
    now = DateTime.now();
    loaded = true;
    notifyListeners();
    await _syncQuickTile();
    // On the home screen: the alias when discreet, and also while the app is
    // locked unless the user chose to follow the stealth mode only.
    await HomeWidget.push(
      allTreatments,
      allIntakes,
      profiles,
      lookupL10n(locale),
      stealth: stealth || (lockMode != LockMode.none && widgetAliasWhenLocked),
    );
  }

  /// Label in the app language, neutral icon when disguised or discreet.
  Future<void> _syncQuickTile() async {
    if (!SystemBridge.hasQuickTile) return;
    final l = lookupL10n(locale);
    await SystemBridge.setQuickTile(l.notifActionTaken, neutral: stealth || launcherIcon != 'lubio');
  }

  // ---------------------------------------------------------------------------
  // Queries

  /// System accent is only offered where the system provides one.
  bool get systemAccentAvailable => systemAccent != null;

  Accent get accent => accentChoice == AccentChoice.system
      ? (systemAccent ?? AccentChoice.lime.preset!)
      : accentChoice.preset!;

  /// Treatment of the hero card: the one of the first-run tour, or for
  /// another person, their first scheduled one.
  Treatment? get main => _first((t) => t.isMain) ?? _first((t) => t.kind != RhythmKind.prn);

  /// Second scheduled treatment (not the main one, not on demand), shown in
  /// the small bento card.
  Treatment? get alternate {
    final m = main;
    return _first((t) => t.id != m?.id && t.kind != RhythmKind.prn);
  }

  Profile? get profile {
    for (final p in profiles) {
      if (p.id == profileId) return p;
    }
    return null;
  }

  Treatment? get onDemand => _first((t) => t.kind == RhythmKind.prn);

  List<Treatment> get scheduled =>
      treatments.where((t) => t.kind != RhythmKind.prn).toList();

  Treatment? _first(bool Function(Treatment) test) {
    for (final t in treatments) {
      if (test(t)) return t;
    }
    return null;
  }

  String displayName(Treatment t) => stealth ? t.alias : t.name;

  /// "Léa · Vitamin D" when several people are followed.
  String displayNameWithPerson(Treatment t) => withPerson(profiles, t.profile, displayName(t));

  /// Scheduled treatments of every person (reminder settings).
  List<Treatment> get allScheduled => allTreatments.where((t) => t.kind != RhythmKind.prn).toList();

  String get today => dayKey(now);

  IntakeRecord? recordFor(Treatment t, String day, [int dose = 0]) {
    for (final r in intakes) {
      if (r.treatmentId == t.id && r.day == day && r.dose == dose && !r.test) return r;
    }
    return null;
  }

  /// Status of the whole day (every dose of it).
  CellStatus statusOn(Treatment t, DateTime date) =>
      dayStatus(t, date, now, (dose) => recordFor(t, dayKey(date), dose));

  /// Status of one dose of [date].
  CellStatus doseStatusOn(Treatment t, DateTime date, int dose) =>
      cellStatus(t, date, now, recordFor(t, dayKey(date), dose), dose: dose);

  Adherence adherenceOf(Treatment t) =>
      adherence(t, now, (day, dose) => recordFor(t, day, dose));

  List<DosePoint> historyOf(Treatment t, int days) =>
      doseHistory(t, now, (day, dose) => recordFor(t, day, dose), days: days);

  /// First dose of today without an entry (null: none left or no dose today).
  int? nextDoseToday(Treatment t) {
    if (!isDoseDay(t, now)) return null;
    for (var i = 0; i < t.dosesPerDay; i++) {
      if (recordFor(t, today, i) == null) return i;
    }
    return null;
  }

  /// Latest entry of today (highest dose index).
  IntakeRecord? lastRecordToday(Treatment t) {
    for (var i = t.dosesPerDay - 1; i >= 0; i--) {
      final r = recordFor(t, today, i);
      if (r != null) return r;
    }
    return null;
  }

  int recordedToday(Treatment t) =>
      [for (var i = 0; i < t.dosesPerDay; i++) recordFor(t, today, i)].whereType<IntakeRecord>().length;

  /// Current stock in units (half tablets count), rounded down for display.
  int stockOf(Treatment t) => stockUnitsOf(t).floor();

  double stockUnitsOf(Treatment t) => stockLeft(t, intakes);

  DateTime? runOutDay(Treatment t) => stockRunOutDay(
    t,
    now,
    stockUnitsOf(t),
    recordedToday: recordedToday(t),
  );

  /// Calendar days (from today) the current stock still covers.
  int stockDaysLeft(Treatment t) {
    final d = runOutDay(t);
    return d == null ? 999 : daysBetween(now, d);
  }

  bool stockLow(Treatment t) =>
      t.kind != RhythmKind.prn && stockDaysLeft(t) <= t.stockAlertDays;

  /// Alerts to show in the app (the notification only fires once).
  List<SupplyWarning> get supplyWarnings {
    final out = <SupplyWarning>[];
    final today = dateOnly(now);
    for (final t in treatments) {
      if (stockLow(t)) out.add(SupplyWarning(t, SupplyKind.stock, runOutDay(t)!));
      final rx = prescriptionAlertDay(t);
      if (rx != null && !today.isBefore(rx)) {
        out.add(SupplyWarning(t, SupplyKind.prescription, parseDay(t.prescriptionEnd!)));
      }
    }
    return out;
  }

  /// Doses of yesterday still without an answer (option on).
  List<(Treatment, int)> get yesterdayPending {
    if (!yesterdayCheck) return const [];
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    if (_yesterdaySince == null || dayKey(yesterday).compareTo(_yesterdaySince!) < 0) return const [];
    return unansweredDoses(treatments, intakes, yesterday);
  }

  IntakeRecord? lastOnDemand(Treatment t) {
    for (final r in intakes) {
      if (r.treatmentId == t.id && !r.test) return r;
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Actions

  /// Validates the next dose of today and cancels its pending reminders.
  Future<void> takeToday(Treatment t) async {
    final dose = nextDoseToday(t);
    if (dose == null) return;
    await ReminderNotifications.markTaken(today, IntakeSource.app, treatmentId: t.id, dose: dose);
    await refresh();
  }

  /// Cancels the latest entry of today.
  Future<void> undoToday(Treatment t) async {
    final r = lastRecordToday(t);
    if (r == null) return;
    await ReminderNotifications.undoTaken(today, treatmentId: t.id, dose: r.dose);
    await refresh();
  }

  Future<void> snoozeToday(Treatment t) =>
      ReminderNotifications.snooze(today, treatmentId: t.id, dose: nextDoseToday(t) ?? 0);

  /// Records an on-demand dose, now or at [at].
  Future<void> logOnDemand(Treatment t, {DateTime? at}) async {
    final when = at ?? DateTime.now();
    final day = dayKey(when);
    final step = t.doseOn(day);
    await _store.addIntake(
      IntakeRecord(
        day: day,
        takenAt: when,
        source: IntakeSource.app,
        treatmentId: t.id,
        quantity: step.quantity,
        strength: step.strength,
      ),
      allowMultiple: true,
    );
    await refresh();
  }

  /// Moves an on-demand entry to another date / time.
  Future<void> moveIntake(IntakeRecord r, DateTime at) async {
    await _store.replaceIntake(
      r,
      IntakeRecord(
        day: dayKey(at),
        takenAt: at,
        source: r.source,
        treatmentId: r.treatmentId,
        status: r.status,
        dose: r.dose,
        quantity: r.quantity,
        strength: r.strength,
      ),
    );
    await refresh(reschedule: true);
  }

  Future<void> deleteIntake(IntakeRecord r) async {
    await _store.replaceIntake(r, null);
    await refresh(reschedule: true);
  }

  /// Edit of a blister cell: taken at [takenAt], or not taken.
  ///
  /// "Not taken" on a past day simply removes the entry (no entry already
  /// means not taken). On today it is stored, so the reminders of the day
  /// stop; removing it brings the day back to "to take".
  Future<void> setCell(
    Treatment t,
    DateTime date, {
    int dose = 0,
    DateTime? takenAt,
    bool notTaken = false,
    bool clear = false,
  }) async {
    final day = dayKey(date);
    final isToday = daysBetween(now, date) == 0;
    if (clear || (notTaken && !isToday)) {
      await _store.removeIntakeFor(day, treatmentId: t.id, dose: dose);
    } else {
      final step = t.doseOn(day);
      await _store.setIntake(
        IntakeRecord(
          day: day,
          takenAt: takenAt ?? DateTime.now(),
          source: IntakeSource.app,
          treatmentId: t.id,
          status: notTaken ? IntakeStatus.missed : IntakeStatus.taken,
          dose: dose,
          quantity: step.quantity,
          strength: step.strength,
        ),
      );
    }
    // Reminders of the day must follow the edit.
    await refresh(reschedule: true);
  }

  Future<void> addTreatment(Treatment t) async {
    await _store.saveTreatments([...allTreatments, t.copyWith(profile: profileId)]);
    await refresh(reschedule: true);
  }

  Future<void> updateTreatment(Treatment t) async {
    await _store.saveTreatments([for (final x in allTreatments) x.id == t.id ? t : x]);
    if (t.isMain) await _store.setReminderMinutes(t.minutes);
    await refresh(reschedule: true);
  }

  /// Sets the stock to [units] as of now. Doses already taken today are
  /// added back because stockLeft() subtracts every dose since stockDate.
  Future<void> setStock(Treatment t, num units) async {
    var takenToday = 0.0;
    for (final r in intakes) {
      if (r.treatmentId == t.id && r.day == today && !r.test && r.status == IntakeStatus.taken) {
        takenToday += r.quantity ?? t.doseOn(r.day).quantity;
      }
    }
    await updateTreatment(t.copyWith(stockCount: units.clamp(0, 99999).toDouble() + takenToday, stockDate: today));
  }

  Treatment? byId(String id) {
    for (final t in treatments) {
      if (t.id == id) return t;
    }
    return null;
  }

  Future<void> removeTreatment(Treatment t) async {
    await _store.saveTreatments(allTreatments.where((x) => x.id != t.id).toList());
    await refresh(reschedule: true);
  }

  /// Reminders follow the phone (null) or keep the time of [zone].
  Future<void> setHomeZone(String? zone) async {
    await _store.setHomeZone(zone);
    await refresh(reschedule: true);
  }

  Future<void> setLauncherIcon(String name) async {
    if (!await SystemBridge.setLauncherIcon(name)) return;
    launcherIcon = name;
    await _store.setLauncherIcon(name);
    // Notification icon follows (neutral when disguised).
    await refresh(reschedule: true);
  }

  Future<void> setWidgetAliasWhenLocked(bool value) async {
    await _store.setWidgetAliasWhenLocked(value);
    await refresh();
  }

  Future<void> toggleStealth() async {
    await _store.setStealth(!stealth);
    await refresh();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    await _store.setTheme(switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      _ => 'system',
    });
    await refresh();
  }

  Future<void> setLanguage(String value) async {
    await _store.setLanguage(value);
    await refresh();
    // Channel names and pending notifications in the new language.
    await ReminderNotifications.createChannels();
    await refresh(reschedule: true);
  }

  Future<void> setTreatmentReminders(Treatment t, bool on) => updateTreatment(t.copyWith(reminders: on));

  Future<void> setAccent(AccentChoice choice) async {
    await _store.setAccent(choice.name);
    await refresh();
  }

  Future<void> setRemindersEnabled(bool value) async {
    await _store.setReminderEnabled(value);
    await refresh(reschedule: true);
  }

  /// Answer about a past dose: taken at [takenAt], or not taken (kept, so
  /// that the question is not asked again).
  Future<void> answerPast(Treatment t, DateTime date, int dose, {DateTime? takenAt}) async {
    final day = dayKey(date);
    final step = t.doseOn(day);
    await _store.setIntake(
      IntakeRecord(
        day: day,
        takenAt: takenAt ?? DateTime.now(),
        source: IntakeSource.app,
        treatmentId: t.id,
        status: takenAt == null ? IntakeStatus.missed : IntakeStatus.taken,
        dose: dose,
        quantity: step.quantity,
        strength: step.strength,
      ),
    );
    await refresh(reschedule: true);
  }

  Future<void> setYesterdayCheck(bool value) async {
    await _store.setYesterdayCheck(value);
    // From now on only, when turned back on.
    if (value) await _store.setYesterdaySince(today);
    await refresh(reschedule: true);
  }

  Future<void> setSupplyAlerts(bool value) async {
    await _store.setSupplyAlerts(value);
    await refresh(reschedule: true);
  }

  /// End of the first-run tour with the user's own treatment.
  Future<void> finishOnboarding(Treatment main, {required bool reminders}) async {
    await _store.saveTreatments([main]);
    await _store.setReminderMinutes(main.minutes);
    await _store.setReminderEnabled(reminders);
    await _store.setOnboarded(true);
    await refresh(reschedule: true);
  }

  /// End of the first-run tour with the example data.
  Future<void> resetDemo() async {
    await _store.seedDemoIfEmpty(force: true, l10n: lookupL10n(locale));
    await _store.saveProfiles(const []);
    await _store.setOnboarded(true);
    await refresh(reschedule: true);
  }

  /// Erases everything and shows the first-run tour again.
  // ---------------------------------------------------------------------------
  // Journal

  // ---------------------------------------------------------------------------
  // People

  /// Adds a person and shows them. The first time, the person already
  /// followed gets a profile too, named [meName] (renamed later if wanted).
  Future<void> addProfile(String name, {required String meName}) async {
    final id = 'p${DateTime.now().millisecondsSinceEpoch}';
    await _store.saveProfiles([
      if (profiles.isEmpty) Profile(id: defaultProfileId, name: meName) else ...profiles,
      Profile(id: id, name: name),
    ]);
    await _store.setCurrentProfile(id);
    // Notification texts now carry the names.
    await refresh(reschedule: true);
  }

  Future<void> renameProfile(Profile p, String name) async {
    await _store.saveProfiles([for (final x in profiles) x.id == p.id ? x.copyWith(name: name) : x]);
    await refresh(reschedule: true);
  }

  /// Removes a person with their treatments, history and journal.
  Future<void> removeProfile(Profile p) async {
    final gone = {for (final t in allTreatments) if (t.profile == p.id) t.id};
    await _store.saveTreatments([for (final t in allTreatments) if (t.profile != p.id) t]);
    await _store.saveIntakes([for (final r in allIntakes) if (!gone.contains(r.treatmentId)) r]);
    await _store.saveJournal([for (final e in allJournal) if (e.profile != p.id) e]);
    await _store.saveProfiles([for (final x in profiles) if (x.id != p.id) x]);
    await refresh(reschedule: true);
  }

  Future<void> setProfile(String id) async {
    await _store.setCurrentProfile(id);
    await refresh();
  }

  Future<void> putJournalEntry(JournalEntry e) async {
    await _store.putJournalEntry(e);
    await refresh();
  }

  Future<void> removeJournalEntry(String id) async {
    await _store.removeJournalEntry(id);
    await refresh();
  }

  List<JournalEntry> journalOn(String day) => [for (final e in journal) if (e.day == day) e];

  // ---------------------------------------------------------------------------
  // Backup

  /// Everyone, or only the person [profileId].
  Future<Uint8List> exportBackup(String code, {String? profileId}) async =>
      encryptBackup(await BackupContent.collect(_store, profileId: profileId), code);

  /// Replaces the data of this device with [content].
  /// The app lock of this device is kept (it is not part of backups).
  Future<void> importBackup(BackupContent content) async {
    final mode = await _store.lockMode();
    final delay = await _store.lockDelay();
    final pin = await _store.pin();
    await _store.clearAll();
    await content.restore(_store);
    await _store.setLockMode(mode);
    await _store.setLockDelay(delay);
    if (pin != null) await _store.setPin(pin.$1, pin.$2, pin.$3);
    dataError = false;
    locked = false;
    await refresh(reschedule: true);
  }

  // ---------------------------------------------------------------------------
  // Web: protection of the data in the browser

  WebVault? get webVault => Vault.platform is WebVault ? Vault.platform as WebVault : null;

  WebProtection? get webProtection => webVault?.protection;

  /// With the passkey, or with [passphrase].
  Future<bool> unlockWebVault({String? passphrase}) async {
    final v = webVault;
    if (v == null) return false;
    final ok = passphrase != null ? await v.unlockPassphrase(passphrase) : await v.unlockPasskey();
    if (ok) await refresh();
    return ok;
  }

  /// Encrypts everything again with a new key, opened the chosen way.
  /// False: cancelled or not possible, nothing changed.
  Future<bool> setWebProtection(WebProtection mode, {String? passphrase}) async {
    final v = webVault;
    if (v == null) return false;
    final clear = await _store.openAll();
    try {
      await v.prepare(mode, passphrase: passphrase);
    } on Object {
      v.cancel();
      return false;
    }
    await IntakeStore(null, v.next).sealAll(clear, beforeWrite: v.commit);
    await refresh();
    return true;
  }

  /// Passkey or passphrase lost: forgets the key and every data of this
  /// browser, then starts again (first-run tour, or import of a backup).
  Future<void> resetWebVault() async {
    final v = webVault;
    if (v == null) return;
    await v.reset();
    await _store.clearAll();
    await v.setup(WebProtection.device);
    dataError = false;
    locked = false;
    await refresh();
  }

  Future<void> startOver() async {
    await _store.clearAll();
    dataError = false;
    locked = false;
    await refresh(reschedule: true);
  }

  // ---------------------------------------------------------------------------
  // App lock

  Future<bool> unlockWithDevice() async {
    _authenticating = true;
    final ok = await AppLock.authenticateWithDevice(lookupL10n(locale).unlockReason);
    _authenticating = false;
    _backgroundAt = null;
    if (ok) {
      locked = false;
      notifyListeners();
    }
    return ok;
  }

  /// After 5 wrong codes in a row, a pause before each new attempt: 30 s,
  /// then doubled each time, up to 15 min. Kept across restarts.
  DateTime? pinBlockedUntil;

  Future<bool> unlockWithPin(String pin) async {
    final stored = await _store.pin();
    if (stored == null) return false;
    final until = await _store.pinBlockedUntil();
    if (until != null && DateTime.now().isBefore(until)) {
      pinBlockedUntil = until;
      notifyListeners();
      return false;
    }
    final ok = AppLock.hashPin(pin, stored.$2) == stored.$1;
    if (ok) {
      await _store.setPinFailures(0);
      await _store.setPinBlockedUntil(null);
      pinBlockedUntil = null;
      locked = false;
    } else {
      final n = await _store.pinFailures() + 1;
      await _store.setPinFailures(n);
      if (n >= 5) {
        final seconds = 30 * (1 << (n - 5).clamp(0, 5));
        pinBlockedUntil = DateTime.now().add(Duration(seconds: seconds.clamp(30, 900)));
        await _store.setPinBlockedUntil(pinBlockedUntil);
      }
    }
    notifyListeners();
    return ok;
  }

  Future<int?> pinLength() async => (await _store.pin())?.$3;

  /// Turns on the phone lock, after a successful prompt (so that the user
  /// cannot lock themselves out with a lock that does not work).
  Future<bool> enableDeviceLock() async {
    if (!await unlockWithDevice()) return false;
    await _store.clearPin();
    await _store.setLockMode(LockMode.device.name);
    await refresh();
    return true;
  }

  Future<void> enablePinLock(String pin) async {
    final salt = AppLock.newSalt();
    await _store.setPin(AppLock.hashPin(pin, salt), salt, pin.length);
    await _store.setLockMode(LockMode.pin.name);
    await refresh();
  }

  Future<void> disableLock() async {
    await _store.clearPin();
    await _store.setLockMode(LockMode.none.name);
    await refresh();
  }

  Future<void> setLockDelay(int seconds) async {
    await _store.setLockDelay(seconds);
    await refresh();
  }
}

/// Gives the widgets below access to [AppState] and rebuilds them on change.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
    : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
