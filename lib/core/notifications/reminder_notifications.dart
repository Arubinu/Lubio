// SPDX-License-Identifier: GPL-3.0-or-later
//
// Dose reminders with a "Pris ✓" action handled while the app is closed
// (background isolate), escalating follow-ups cancelled as soon as the dose
// is validated, a +15 min snooze, and stock / prescription alerts.
//
// Every scheduled treatment with reminders on gets its own series.
// Notification ids (see [doseNotificationId]):
//   <treatment index> * 10 000 000 + <day number % 100 000> * 100
//     + <dose of the day> * 10 + slot
//   slot 0 = reminder, 1..3 = follow-ups, 4 = snooze.
// Test series, confirmation and supply alerts use ids from 1 900 000 000.

import 'dart:convert';
import 'dart:ui' show DartPluginRegistrant;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../l10n/l10n.dart';
import '../format/format.dart';
import '../intake/intake_store.dart';
import '../model/profile.dart';
import '../model/treatment.dart';
import '../platform/home_widget.dart';
import '../schedule/schedule.dart';
import '../time/timezone_setup.dart';

const _actionTake = 'take';
const _actionSnooze = 'snooze';
const _actionPastTaken = 'past_taken';
const _actionPastMissed = 'past_missed';

const _channelReminders = 'reminders';
const _channelFollowUps = 'follow_ups';
const _channelConfirm = 'confirmations';
const _channelSupply = 'supply';

const slotReminder = 0;
const slotSnooze = 4;

/// Follow-up delays after the planned time (slot 1, 2, 3).
const followUpDelays = [
  Duration(minutes: 15),
  Duration(minutes: 30),
  Duration(minutes: 60),
];

/// Shorter delays for the test series so it can be checked in a few minutes.
const _testFollowUpDelays = [Duration(minutes: 1), Duration(minutes: 2)];

const maxTreatments = 100;
const _testBase = 1900000000;
const _confirmId = 1950000000;

/// Stock alerts: _stockBase + treatment index; prescription: _rxBase + index;
/// new pack: _packBase + index.
const _stockBase = 1960000000;
const _rxBase = 1970000000;
const _packBase = 1975000000;
const _supplyEnd = 1980000000;

/// "Yesterday's dose not confirmed": _checkBase + day number (of the day
/// asked about) % 10 000, shown the next morning at [_checkHour].
const _checkBase = 1985000000;
const _checkEnd = _checkBase + 10000;
const _checkHour = 9;

/// Time of day of the stock / prescription alerts.
const _supplyHour = 10;

/// Number of days scheduled ahead (rolling window, see PLAN.md § 5.3).
const scheduleWindowDays = 7;

int _dayNumber(DateTime d) =>
    DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(1970)).inDays;

/// Id of a dose notification: unique per (treatment, day, dose, slot) for
/// more than 270 years, and always below the reserved ids.
int doseNotificationId(int treatmentIndex, String day, int slot, {int dose = 0}) {
  assert(treatmentIndex >= 0 && treatmentIndex < maxTreatments);
  assert(slot >= 0 && slot <= slotSnooze);
  assert(dose >= 0 && dose < 10);
  return treatmentIndex * 10000000 + (_dayNumber(DateTime.parse(day)) % 100000) * 100 + dose * 10 + slot;
}

bool isDoseNotificationId(int id) => id < _testBase;

final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();

/// Entry point of the background isolate for actions that do not open the
/// app. Must stay a top-level function annotated as an entry point.
@pragma('vm:entry-point')
Future<void> onBackgroundNotificationResponse(NotificationResponse r) async {
  DartPluginRegistrant.ensureInitialized();
  await setupTimezone();
  await ReminderNotifications.handleResponse(r);
}

class _Payload {
  const _Payload(this.day, {this.treatmentId = mainTreatmentId, this.test = false, this.dose = 0});

  final String day;
  final String treatmentId;
  final bool test;
  final int dose;

  String encode() => jsonEncode({'day': day, 't': treatmentId, 'test': test, 'n': dose});

  static _Payload? decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final m = jsonDecode(raw) as Map<String, Object?>;
    return _Payload(
      m['day']! as String,
      treatmentId: m['t'] as String? ?? mainTreatmentId,
      test: m['test'] as bool? ?? false,
      dose: m['n'] as int? ?? 0,
    );
  }
}

class ReminderNotifications {
  ReminderNotifications._();

  static final IntakeStore _store = IntakeStore();

  /// Scheduled notifications are not available on the web (PLAN.md § 5.4).
  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  /// Texts in the language chosen in the app (works in the background
  /// isolate too, where there is no widget tree).
  static Future<L10n> _texts() async => l10nFor(await _store.language());

  /// Called once at startup, from the main isolate, and again when the
  /// language changes (channel names are shown in the system settings).
  static Future<void> init({VoidCallback? onChanged}) async {
    if (!supported) return;
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_lubio'),
      ),
      onDidReceiveNotificationResponse: (r) async {
        await handleResponse(r);
        onChanged?.call();
      },
      onDidReceiveBackgroundNotificationResponse:
          onBackgroundNotificationResponse,
    );
    await createChannels();
  }

  static Future<void> createChannels() async {
    if (!supported) return;
    final t = await _texts();
    for (final (id, name, description, importance, quiet) in [
      (_channelReminders, t.notifChannelReminders, t.notifChannelRemindersDesc, Importance.high, false),
      (_channelFollowUps, t.notifChannelFollowUps, t.notifChannelFollowUpsDesc, Importance.max, false),
      (_channelConfirm, t.notifChannelConfirmations, t.notifChannelConfirmationsDesc, Importance.low, true),
      (_channelSupply, t.notifChannelSupply, t.notifChannelSupplyDesc, Importance.defaultImportance, false),
    ]) {
      await _android?.createNotificationChannel(
        AndroidNotificationChannel(
          id,
          name,
          description: description,
          importance: importance,
          playSound: !quiet,
          enableVibration: !quiet,
        ),
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Permissions & diagnostics

  static Future<bool> notificationsEnabled() async =>
      await _android?.areNotificationsEnabled() ?? false;

  static Future<bool> exactAlarmsAllowed() async =>
      await _android?.canScheduleExactNotifications() ?? false;

  static Future<void> requestNotifications() async =>
      _android?.requestNotificationsPermission();

  static Future<void> requestExactAlarms() async =>
      _android?.requestExactAlarmsPermission();

  static Future<int> pendingCount() async {
    if (!supported) return 0;
    return (await _plugin.pendingNotificationRequests()).length;
  }

  // ---------------------------------------------------------------------------
  // Scheduling

  static int _testId(int slot) => _testBase + slot;

  static Future<AndroidScheduleMode> _mode() async => await exactAlarmsAllowed()
      ? AndroidScheduleMode.exactAllowWhileIdle
      : AndroidScheduleMode.inexactAllowWhileIdle;

  /// Small icon: the pill, or a neutral bell when the app is disguised
  /// (other launcher icon) or in discreet mode.
  static Future<String> _icon() async =>
      await _store.launcherIcon() != 'lubio' || await _store.stealth() ? 'ic_stat_neutral' : 'ic_stat_lubio';

  static NotificationDetails _details(L10n t, {required bool followUp, required String group, required String icon}) => NotificationDetails(
    android: AndroidNotificationDetails(
      followUp ? _channelFollowUps : _channelReminders,
      followUp ? t.notifChannelFollowUps : t.notifChannelReminders,
      icon: icon,
      importance: followUp ? Importance.max : Importance.high,
      priority: Priority.high,
      category: AndroidNotificationCategory.reminder,
      // Discreet by default: content hidden on the lock screen.
      visibility: NotificationVisibility.private,
      // Reminder and follow-ups of a dose are grouped together;
      // validating any of them cancels all of them.
      groupKey: group,
      actions: [
        AndroidNotificationAction(_actionTake, t.notifActionTaken, showsUserInterface: false, cancelNotification: true),
        AndroidNotificationAction(_actionSnooze, t.notifActionSnooze, showsUserInterface: false, cancelNotification: true),
      ],
    ),
  );

  static Future<void> _schedule(
    L10n t, {
    required int id,
    required tz.TZDateTime at,
    required String body,
    required _Payload payload,
    required bool followUp,
    required AndroidScheduleMode mode,
  }) async => _plugin.zonedSchedule(
    id: id,
    scheduledDate: at,
    title: 'Lubio',
    body: body,
    payload: payload.encode(),
    notificationDetails: _details(t, followUp: followUp, group: 'dose-${payload.treatmentId}', icon: await _icon()),
    androidScheduleMode: mode,
  );

  /// Rebuilds the rolling window of reminders + follow-ups of every
  /// treatment, and the stock and prescription alerts. Days already
  /// validated are skipped; pending snoozes are kept.
  static Future<void> rescheduleWindow() async {
    if (!supported) return;
    for (final p in await _plugin.pendingNotificationRequests()) {
      final dose = isDoseNotificationId(p.id) && p.id % 10 != slotSnooze;
      final supply = p.id >= _stockBase && p.id < _supplyEnd;
      final check = p.id >= _checkBase && p.id < _checkEnd;
      if (dose || supply || check) await _plugin.cancel(id: p.id);
    }
    final t = await _texts();
    final list = await _store.treatments();
    final intakes = await _store.intakes();
    final stealth = await _store.stealth();
    final people = await _store.profiles();
    await _scheduleSupplyAlerts(t, list, intakes, stealth);
    if (!await _store.reminderEnabled()) return;

    final mode = await _mode();
    // Phone time, or the home time zone (travel option).
    final zone = scheduleLocation(await _store.homeZone());
    final now = tz.TZDateTime.now(zone);

    for (var i = 0; i < list.length && i < maxTreatments; i++) {
      final treatment = list[i];
      if (treatment.kind == RhythmKind.prn || !treatment.reminders) continue;
      final name = withPerson(people, treatment.profile, stealth ? treatment.alias : treatment.name);
      for (var d = 0; d < scheduleWindowDays; d++) {
        final date = DateTime(now.year, now.month, now.day + d);
        final day = dayKey(date);
        // Pause days of the pack (or off days) get no reminder.
        if (!isDoseDay(treatment, date)) continue;
        final label = _label(t, treatment, day, name);
        for (var dose = 0; dose < treatment.dosesPerDay; dose++) {
          if (intakes.any((r) => r.treatmentId == treatment.id && r.day == day && r.dose == dose && !r.test)) continue;
          final m = treatment.times[dose];
          final planned = tz.TZDateTime(zone, date.year, date.month, date.day, m ~/ 60, m % 60);
          final times = [planned, for (final delay in followUpDelays) planned.add(delay)];
          for (var slot = 0; slot < times.length; slot++) {
            if (!times[slot].isAfter(now)) continue;
            await _schedule(
              t,
              id: doseNotificationId(i, day, slot, dose: dose),
              at: times[slot],
              body: slot == slotReminder ? t.notifReminderBody(label) : t.notifFollowUpBody(label),
              payload: _Payload(day, treatmentId: treatment.id, dose: dose),
              followUp: slot != slotReminder,
              mode: mode,
            );
          }
        }
      }
    }
    await _scheduleChecks();
    await HomeWidget.pushFromStore(_store);
  }

  /// Next morning question about the doses of yesterday and of today still
  /// without an answer. Rebuilt after every answer, from any isolate.
  static Future<void> _scheduleChecks() async {
    final zone = scheduleLocation(await _store.homeZone());
    final now = tz.TZDateTime.now(zone);
    final today = DateTime(now.year, now.month, now.day);
    for (var d = -1; d <= 0; d++) {
      await _plugin.cancel(id: _checkBase + _dayNumber(DateTime(today.year, today.month, today.day + d)) % 10000);
    }
    if (!await _store.reminderEnabled() || !await _store.yesterdayCheck()) return;
    final since = await _store.yesterdaySince();
    final t = await _texts();
    final list = await _store.treatments();
    final intakes = await _store.intakes();
    final stealth = await _store.stealth();
    final people = await _store.profiles();
    final mode = await _mode();
    final icon = await _icon();
    for (var d = -1; d <= 0; d++) {
      final about = DateTime(today.year, today.month, today.day + d);
      final day = dayKey(about);
      if (since != null && day.compareTo(since) < 0) continue;
      final at = tz.TZDateTime(zone, about.year, about.month, about.day + 1, _checkHour);
      if (!at.isAfter(now)) continue; // past: the banner of the app asks instead
      final missing = unansweredDoses(list, intakes, about);
      if (missing.isEmpty) continue;
      // "Pill (08:00, 20:00), Vitamin D (09:00)"
      final byTreatment = <Treatment, List<String>>{};
      for (final (treatment, dose) in missing) {
        (byTreatment[treatment] ??= []).add(minutesLabel(treatment.times[dose]));
      }
      final what = [
        for (final e in byTreatment.entries)
          '${withPerson(people, e.key.profile, stealth ? e.key.alias : e.key.name)} (${e.value.join(', ')})',
      ].join(', ');
      // One dose: answered from the notification. Several: in the app.
      final single = missing.length == 1;
      await _plugin.zonedSchedule(
        id: _checkBase + _dayNumber(about) % 10000,
        scheduledDate: at,
        title: 'Lubio',
        body: t.notifYesterdayBody(missing.length, what),
        payload: single ? _Payload(day, treatmentId: missing.first.$1.id, dose: missing.first.$2).encode() : null,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _channelReminders,
            t.notifChannelReminders,
            icon: icon,
            category: AndroidNotificationCategory.reminder,
            visibility: NotificationVisibility.private,
            actions: single
                ? [
                    AndroidNotificationAction(_actionPastTaken, t.notifActionTaken, showsUserInterface: false, cancelNotification: true),
                    AndroidNotificationAction(_actionPastMissed, t.notTaken, showsUserInterface: false, cancelNotification: true),
                  ]
                : null,
          ),
        ),
        androidScheduleMode: mode,
      );
    }
  }

  /// Answer about a past dose: taken (recorded at its planned time, as
  /// "mark taken on time" in the blister) or not taken.
  static Future<void> answerPast(String day, String treatmentId, int dose, {required bool taken, IntakeSource source = IntakeSource.app}) async {
    Treatment? treatment;
    for (final t in await _store.treatments()) {
      if (t.id == treatmentId) treatment = t;
    }
    if (treatment == null) return;
    final step = treatment.doseOn(day);
    await _store.setIntake(
      IntakeRecord(
        day: day,
        takenAt: taken ? plannedAt(treatment, parseDay(day), dose) : DateTime.now(),
        source: source,
        treatmentId: treatmentId,
        status: taken ? IntakeStatus.taken : IntakeStatus.missed,
        dose: dose,
        quantity: step.quantity,
        strength: step.strength,
      ),
    );
    if (supported) await _scheduleChecks();
    await HomeWidget.pushFromStore(_store);
  }

  /// Name, with the quantity / strength when it is not simply one unit.
  static String _label(L10n t, Treatment treatment, String day, String name) {
    final step = treatment.doseOn(day);
    if (step.quantity == 1 && step.strength == null) return name;
    return '$name (${doseLabel(t, step)})';
  }

  static Future<void> _scheduleSupplyAlerts(L10n t, List<Treatment> list, List<IntakeRecord> intakes, bool stealth) async {
    if (!await _store.supplyAlerts()) return;
    final people = await _store.profiles();
    final mode = await _mode();
    final now = tz.TZDateTime.now(tz.local);
    final icon = await _icon();

    Future<void> show(int id, DateTime day, String body) async {
      final when = tz.TZDateTime(tz.local, day.year, day.month, day.day, _supplyHour);
      if (!when.isAfter(now)) return; // past: the app shows it instead
      await _plugin.zonedSchedule(
        id: id,
        scheduledDate: when,
        title: 'Lubio',
        body: body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _channelSupply,
            t.notifChannelSupply,
            icon: icon,
            category: AndroidNotificationCategory.reminder,
            visibility: NotificationVisibility.private,
          ),
        ),
        androidScheduleMode: mode,
      );
    }

    for (var i = 0; i < list.length && i < 1000; i++) {
      final treatment = list[i];
      final name = withPerson(people, treatment.profile, stealth ? treatment.alias : treatment.name);
      if (treatment.kind != RhythmKind.prn) {
        final recorded = intakes.where((r) => r.treatmentId == treatment.id && r.day == dayKey(now) && !r.test).length;
        final runOut = stockRunOutDay(treatment, now, stockLeft(treatment, intakes), recordedToday: recorded);
        if (runOut != null) {
          final last = DateTime(runOut.year, runOut.month, runOut.day - 1);
          await show(
            _stockBase + i,
            stockAlertDay(treatment, runOut),
            t.notifStockBody(name, treatment.stockAlertDays, inlineDate(last)),
          );
        }
      }
      if (treatment.packAlert) {
        final next = nextPackStart(treatment, now);
        if (next != null) {
          await show(_packBase + i, DateTime(next.year, next.month, next.day - 1), t.notifPackBody(name));
        }
      }
      final rxDay = prescriptionAlertDay(treatment);
      if (rxDay != null) {
        await show(_rxBase + i, rxDay, t.notifPrescriptionBody(name, inlineDate(parseDay(treatment.prescriptionEnd!))));
      }
    }
  }

  /// Test series: reminder in 1 min, follow-ups 1 and 2 min later.
  static Future<void> scheduleTest() async {
    if (!supported) return;
    for (var slot = 0; slot <= slotSnooze; slot++) {
      await _plugin.cancel(id: _testId(slot));
    }
    final t = await _texts();
    final mode = await _mode();
    final start = tz.TZDateTime.now(tz.local).add(const Duration(minutes: 1));
    final payload = _Payload(dayKey(DateTime.now()), test: true);
    final times = [start, for (final d in _testFollowUpDelays) start.add(d)];
    for (var slot = 0; slot < times.length; slot++) {
      await _schedule(
        t,
        id: _testId(slot),
        at: times[slot],
        body: '[Test] ${slot == slotReminder ? t.notifTestBody : t.notifFollowUpBody(t.notifTestName)}',
        payload: payload,
        followUp: slot != slotReminder,
        mode: mode,
      );
    }
  }

  static Future<int> _indexOf(String treatmentId) async =>
      (await _store.treatments()).indexWhere((t) => t.id == treatmentId);

  static Future<void> _cancelDay(_Payload p) async {
    if (p.test) {
      for (var slot = 0; slot <= slotSnooze; slot++) {
        await _plugin.cancel(id: _testId(slot));
      }
      return;
    }
    final i = await _indexOf(p.treatmentId);
    if (i < 0 || i >= maxTreatments) return;
    for (var slot = 0; slot <= slotSnooze; slot++) {
      await _plugin.cancel(id: doseNotificationId(i, p.day, slot, dose: p.dose));
    }
  }

  // ---------------------------------------------------------------------------
  // Actions

  /// Handles a tap on the notification or on one of its buttons.
  /// Runs in the main isolate or in the background isolate.
  static Future<void> handleResponse(NotificationResponse r) async {
    final payload = _Payload.decode(r.payload);
    if (payload == null) return;
    switch (r.actionId) {
      case _actionTake:
        await markTaken(
          payload.day,
          IntakeSource.notification,
          treatmentId: payload.treatmentId,
          dose: payload.dose,
          test: payload.test,
        );
      case _actionSnooze:
        await _snooze(payload);
      case _actionPastTaken || _actionPastMissed:
        await answerPast(
          payload.day,
          payload.treatmentId,
          payload.dose,
          taken: r.actionId == _actionPastTaken,
          source: IntakeSource.notification,
        );
      default:
        break; // Plain tap: the app opens, nothing else to do.
    }
  }

  /// Validates the dose of [day]: records it and cancels every pending
  /// reminder/follow-up of that treatment and day.
  static Future<void> markTaken(
    String day,
    IntakeSource source, {
    String treatmentId = mainTreatmentId,
    int dose = 0,
    bool test = false,
  }) async {
    final now = DateTime.now();
    // The quantity and strength of that day are kept with the record.
    DoseStep? step;
    for (final t in await _store.treatments()) {
      if (t.id == treatmentId) step = t.doseOn(day);
    }
    final added = await _store.addIntake(
      IntakeRecord(
        day: day,
        takenAt: now,
        source: source,
        treatmentId: treatmentId,
        test: test,
        dose: dose,
        quantity: test ? null : step?.quantity,
        strength: test ? null : step?.strength,
      ),
    );
    if (!supported) return;
    await _cancelDay(_Payload(day, treatmentId: treatmentId, test: test, dose: dose));
    if (!test) {
      await _scheduleChecks();
      await HomeWidget.pushFromStore(_store);
    }
    if (added && source == IntakeSource.notification) {
      final t = await _texts();
      await _confirm('${test ? '[Test] ' : ''}${t.notifConfirmation(hhmm(now))}');
    }
  }

  /// Quick Settings tile ("Taken ✓"): confirms the earliest dose of today
  /// still pending, then says which one in a short notification.
  static Future<void> takeFromTile() async {
    final now = DateTime.now();
    final t = await _texts();
    final pending = pendingDoseToday(await _store.treatments(), await _store.intakes(), now);
    if (pending == null) {
      if (supported) await _confirm(t.tileNothing);
      return;
    }
    final (treatment, dose) = pending;
    await markTaken(dayKey(now), IntakeSource.app, treatmentId: treatment.id, dose: dose);
    if (!supported) return;
    final name = withPerson(await _store.profiles(), treatment.profile, await _store.stealth() ? treatment.alias : treatment.name);
    final total = treatment.dosesPerDay;
    await _confirm(
      '${t.doseRecordedFor(name)}${total > 1 ? ' (${dose + 1}/$total)' : ''} • ${hhmm(now)}',
    );
  }

  /// Quiet, short-lived notification of the "Confirmations" channel.
  static Future<void> _confirm(String body) async {
    final t = await _texts();
    await _plugin.show(
      id: _confirmId,
      title: 'Lubio',
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channelConfirm,
          t.notifChannelConfirmations,
          icon: await _icon(),
          importance: Importance.low,
          priority: Priority.low,
          playSound: false,
          enableVibration: false,
          timeoutAfter: 8000,
          visibility: NotificationVisibility.private,
        ),
      ),
    );
  }

  /// "Annuler" from the app: removes the intake and restores reminders.
  static Future<void> undoTaken(String day, {String treatmentId = mainTreatmentId, int dose = 0}) async {
    await _store.removeIntakeFor(day, treatmentId: treatmentId, dose: dose);
    await rescheduleWindow();
  }

  /// "+15 min" from the app.
  static Future<void> snooze(String day, {String treatmentId = mainTreatmentId, int dose = 0}) async {
    if (supported) await _snooze(_Payload(day, treatmentId: treatmentId, dose: dose));
  }

  static Future<void> _snooze(_Payload p) async {
    final t = await _texts();
    final i = p.test ? 0 : await _indexOf(p.treatmentId);
    if (i < 0 || i >= maxTreatments) return;
    int id(int slot) => p.test ? _testId(slot) : doseNotificationId(i, p.day, slot, dose: p.dose);
    // Stop the follow-ups, then remind again in 15 min (1 min for tests).
    for (var slot = 1; slot <= slotSnooze; slot++) {
      await _plugin.cancel(id: id(slot));
    }
    var name = t.notifTestName;
    if (!p.test) {
      final treatment = (await _store.treatments())[i];
      name = withPerson(await _store.profiles(), treatment.profile, await _store.stealth() ? treatment.alias : treatment.name);
    }
    final delay = p.test ? const Duration(minutes: 1) : const Duration(minutes: 15);
    await _schedule(
      t,
      id: id(slotSnooze),
      at: tz.TZDateTime.now(tz.local).add(delay),
      body: '${p.test ? '[Test] ' : ''}${t.notifSnoozeBody(name)}',
      payload: p,
      followUp: true,
      mode: await _mode(),
    );
  }
}
