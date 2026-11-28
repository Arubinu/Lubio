// SPDX-License-Identifier: GPL-3.0-or-later
//
// Pure planning functions (no Flutter, no I/O): which days are dose days,
// where we are in the pack, adherence. Fully unit tested.

import '../intake/intake_store.dart';
import '../model/treatment.dart';

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Whole calendar days from [a] to [b] (DST safe).
int daysBetween(DateTime a, DateTime b) =>
    DateTime.utc(b.year, b.month, b.day)
        .difference(DateTime.utc(a.year, a.month, a.day))
        .inDays;

DateTime parseDay(String day) => DateTime.parse(day);

int _offset(Treatment t, DateTime date) => daysBetween(parseDay(t.startDate), date);

String _key(DateTime d) => dayKey(d);

/// First day of the pack after the one of [now] (null for on-demand).
DateTime? nextPackStart(Treatment t, DateTime now) {
  if (t.kind == RhythmKind.prn) return null;
  final start = periodStart(t, now);
  return DateTime(start.year, start.month, start.day + periodLength(t));
}

/// Most days shown as one pack for non-cyclic treatments (6 weeks).
const maxPackDays = 42;

/// Length of one pack / display period, in days. Cyclic: active + pause
/// days. Otherwise one pack ([Treatment.packSize], else the box), spread
/// over the rhythm, kept between 1 and 6 weeks so the grid stays readable.
int periodLength(Treatment t) {
  // Days covered by one pack: several doses a day use it faster.
  final days = ((t.packSize ?? t.stockPerBox) / t.dosesPerDay).ceil();
  return switch (t.kind) {
    RhythmKind.cyclic => t.activeDays + t.pauseDays,
    RhythmKind.everyNDays => (days * t.intervalDays).clamp(7, maxPackDays),
    _ => days.clamp(7, maxPackDays),
  };
}

bool isDoseDay(Treatment t, DateTime date) {
  final d = _offset(t, date);
  if (d < 0) return false;
  if (t.suspensions.isNotEmpty && t.suspendedOn(_key(date))) return false;
  return switch (t.kind) {
    RhythmKind.daily => true,
    RhythmKind.cyclic => d % periodLength(t) < t.activeDays,
    RhythmKind.everyNDays => d % t.intervalDays == 0,
    RhythmKind.prn => false,
  };
}

/// 0-based position of [date] in its pack.
int periodIndex(Treatment t, DateTime date) {
  final d = _offset(t, date);
  final len = periodLength(t);
  return ((d % len) + len) % len;
}

DateTime periodStart(Treatment t, DateTime date) =>
    dateOnly(date).subtract(Duration(days: periodIndex(t, date)));

/// Phone time zone minus the "home" time zone when reminders keep the home
/// time (travel option), zero otherwise. Set by AppState.
Duration plannedShift = Duration.zero;

/// Planned time of [dose] (0 = first of the day) on [date], in phone time.
DateTime plannedAt(Treatment t, DateTime date, [int dose = 0]) {
  final m = t.times[dose.clamp(0, t.dosesPerDay - 1)];
  return DateTime(date.year, date.month, date.day, m ~/ 60, m % 60).add(plannedShift);
}

/// Dose of today to confirm from outside the app (Quick Settings tile): the
/// earliest planned one with no entry yet, all treatments together.
(Treatment, int)? pendingDoseToday(List<Treatment> treatments, List<IntakeRecord> intakes, DateTime now) {
  final day = dayKey(now);
  (Treatment, int)? best;
  DateTime? bestAt;
  for (final t in treatments) {
    if (!isDoseDay(t, now)) continue;
    for (var dose = 0; dose < t.dosesPerDay; dose++) {
      final done = intakes.any((r) => r.day == day && r.treatmentId == t.id && r.dose == dose && !r.test);
      if (done) continue;
      final at = plannedAt(t, now, dose);
      if (bestAt == null || at.isBefore(bestAt)) {
        best = (t, dose);
        bestAt = at;
      }
      break; // Doses of a treatment are confirmed in order.
    }
  }
  return best;
}

/// Doses of [date] still without an answer ("taken" or "not taken"), for
/// the treatments with reminders, in order of their planned time.
List<(Treatment, int)> unansweredDoses(List<Treatment> treatments, List<IntakeRecord> intakes, DateTime date) {
  final day = dayKey(date);
  final out = <(Treatment, int)>[
    for (final t in treatments)
      if (t.reminders && isDoseDay(t, date))
        for (var dose = 0; dose < t.dosesPerDay; dose++)
          if (!intakes.any((r) => r.day == day && r.treatmentId == t.id && r.dose == dose && !r.test)) (t, dose),
  ];
  out.sort((a, b) => plannedAt(a.$1, date, a.$2).compareTo(plannedAt(b.$1, date, b.$2)));
  return out;
}

/// Next dose day on or after [from] (null for on-demand treatments).
DateTime? nextDoseDay(Treatment t, DateTime from) {
  if (t.kind == RhythmKind.prn) return null;
  var d = dateOnly(from);
  for (var i = 0; i < 400; i++) {
    if (isDoseDay(t, d)) return d;
    d = DateTime(d.year, d.month, d.day + 1);
  }
  return null;
}

enum CellStatus { taken, late, missed, today, pause, skip, upcoming }

/// Status of one dose ([dose], 0 = first of the day).
CellStatus cellStatus(
  Treatment t,
  DateTime date,
  DateTime now,
  IntakeRecord? record, {
  int dose = 0,
}) {
  if (!isDoseDay(t, date)) {
    final suspended = t.suspensions.isNotEmpty && t.suspendedOn(_key(date));
    return t.kind == RhythmKind.cyclic && !suspended ? CellStatus.pause : CellStatus.skip;
  }
  if (record != null) {
    if (record.status == IntakeStatus.missed) return CellStatus.missed;
    final late = record.takenAt.difference(plannedAt(t, date, dose)).inMinutes >
        t.toleranceMinutes;
    return late ? CellStatus.late : CellStatus.taken;
  }
  final c = daysBetween(now, date);
  if (c == 0) return CellStatus.today;
  return c < 0 ? CellStatus.missed : CellStatus.upcoming;
}

/// Status of a whole day: taken only when every dose of the day is.
CellStatus dayStatus(
  Treatment t,
  DateTime date,
  DateTime now,
  IntakeRecord? Function(int dose) recordOf,
) {
  if (t.dosesPerDay == 1) return cellStatus(t, date, now, recordOf(0));
  final all = [for (var i = 0; i < t.dosesPerDay; i++) cellStatus(t, date, now, recordOf(i), dose: i)];
  final first = all.first;
  if (first == CellStatus.pause || first == CellStatus.skip) return first;
  if (all.every((s) => s == CellStatus.taken || s == CellStatus.late)) {
    return all.contains(CellStatus.late) ? CellStatus.late : CellStatus.taken;
  }
  if (all.contains(CellStatus.today)) return CellStatus.today;
  if (all.every((s) => s == CellStatus.upcoming)) return CellStatus.upcoming;
  return CellStatus.missed;
}

class Adherence {
  const Adherence(this.ratio, this.streak, this.recent);

  /// Taken (on time or late) / planned, over the last 30 days.
  final double ratio;

  /// Consecutive planned doses without a missed one.
  final int streak;

  /// Status of the last 7 planned doses, oldest first.
  final List<CellStatus> recent;
}

Adherence adherence(
  Treatment t,
  DateTime now,
  IntakeRecord? Function(String day, int dose) recordFor, {
  int days = 30,
}) {
  final today = dateOnly(now);
  var planned = 0, taken = 0;
  final statuses = <CellStatus>[];
  for (var i = days - 1; i >= 0; i--) {
    final day = DateTime(today.year, today.month, today.day - i);
    if (!isDoseDay(t, day)) continue;
    for (var dose = 0; dose < t.dosesPerDay; dose++) {
      final s = cellStatus(t, day, now, recordFor(dayKey(day), dose), dose: dose);
      if (s == CellStatus.today) continue; // still open
      planned++;
      if (s == CellStatus.taken || s == CellStatus.late) taken++;
      statuses.add(s);
    }
  }
  var streak = 0;
  for (final s in statuses.reversed) {
    if (s == CellStatus.missed) break;
    streak++;
  }
  final recent = statuses.length <= 7
      ? statuses
      : statuses.sublist(statuses.length - 7);
  return Adherence(planned == 0 ? 1 : taken / planned, streak, recent);
}

// -----------------------------------------------------------------------------
// History (regularity detail screen)

/// One planned dose of the history.
class DosePoint {
  const DosePoint(this.date, this.status, this.offsetMinutes, this.record, [this.dose = 0]);

  final DateTime date;

  /// Index of the dose in the day.
  final int dose;

  /// taken, late, missed or today.
  final CellStatus status;

  /// Taken time minus planned time (null when not taken).
  final int? offsetMinutes;
  final IntakeRecord? record;
}

class HistoryStats {
  const HistoryStats({
    required this.planned,
    required this.inWindow,
    required this.outsideWindow,
    required this.notTaken,
    required this.longestStreak,
    required this.medianOffsetMinutes,
    required this.fromNotification,
  });

  /// Past planned doses (today excluded while still open).
  final int planned;
  final int inWindow;
  final int outsideWindow;
  final int notTaken;
  final int longestStreak;

  /// Median of |taken - planned| over the taken doses (null if none).
  final int? medianOffsetMinutes;

  /// Taken doses validated from the notification.
  final int fromNotification;

  double get ratio => planned == 0 ? 1 : (inWindow + outsideWindow) / planned;
}

/// Planned doses of the last [days] days, oldest first.
List<DosePoint> doseHistory(
  Treatment t,
  DateTime now,
  IntakeRecord? Function(String day, int dose) recordFor, {
  int days = 30,
}) {
  final today = dateOnly(now);
  final out = <DosePoint>[];
  for (var i = days - 1; i >= 0; i--) {
    final day = DateTime(today.year, today.month, today.day - i);
    if (!isDoseDay(t, day)) continue;
    for (var dose = 0; dose < t.dosesPerDay; dose++) {
      final r = recordFor(dayKey(day), dose);
      final s = cellStatus(t, day, now, r, dose: dose);
      final taken = s == CellStatus.taken || s == CellStatus.late;
      out.add(
        DosePoint(day, s, taken ? r!.takenAt.difference(plannedAt(t, day, dose)).inMinutes : null, r, dose),
      );
    }
  }
  return out;
}

HistoryStats historyStats(List<DosePoint> points) {
  var inWindow = 0, outside = 0, missed = 0, streak = 0, best = 0, notif = 0;
  final offsets = <int>[];
  for (final p in points) {
    switch (p.status) {
      case CellStatus.taken || CellStatus.late:
        p.status == CellStatus.taken ? inWindow++ : outside++;
        offsets.add(p.offsetMinutes!.abs());
        if (p.record?.source == IntakeSource.notification) notif++;
        streak++;
        if (streak > best) best = streak;
      case CellStatus.missed:
        missed++;
        streak = 0;
      default:
        break; // today, still open
    }
  }
  offsets.sort();
  return HistoryStats(
    planned: inWindow + outside + missed,
    inWindow: inWindow,
    outsideWindow: outside,
    notTaken: missed,
    longestStreak: best,
    medianOffsetMinutes: offsets.isEmpty ? null : offsets[offsets.length ~/ 2],
    fromNotification: notif,
  );
}

// -----------------------------------------------------------------------------
// Stock

/// Units left: stock counted at [Treatment.stockDate] minus the quantity
/// taken since then (each record keeps its own quantity).
double stockLeft(Treatment t, Iterable<IntakeRecord> intakes) {
  final since = t.stockDate == null ? null : parseDay(t.stockDate!);
  var used = 0.0;
  for (final r in intakes) {
    if (r.treatmentId == t.id &&
        !r.test &&
        r.status == IntakeStatus.taken &&
        (since == null || !parseDay(r.day).isBefore(since))) {
      used += r.quantity ?? t.doseOn(r.day).quantity;
    }
  }
  return (t.stockCount - used).clamp(0, 99999).toDouble();
}

/// First planned day the stock no longer covers (null for on-demand
/// treatments or when it is more than two years away).
///
/// [recordedToday] doses of today are already counted (taken or marked as
/// not taken) and use nothing more.
DateTime? stockRunOutDay(
  Treatment t,
  DateTime now,
  double stock, {
  int recordedToday = 0,
}) {
  if (t.kind == RhythmKind.prn) return null;
  var left = stock;
  var d = dateOnly(now);
  for (var i = 0; i < 800; i++) {
    if (isDoseDay(t, d)) {
      final q = t.doseOn(dayKey(d)).quantity;
      final from = i == 0 ? recordedToday : 0;
      for (var dose = from; dose < t.dosesPerDay; dose++) {
        if (left + 1e-9 < q) return d;
        left -= q;
      }
    }
    d = DateTime(d.year, d.month, d.day + 1);
  }
  return null;
}

/// Day of the "stock running low" alert: [Treatment.stockAlertDays] before
/// the run-out day.
DateTime stockAlertDay(Treatment t, DateTime runOut) =>
    DateTime(runOut.year, runOut.month, runOut.day - t.stockAlertDays);

/// Day of the "prescription ends soon" alert (null without an end date).
DateTime? prescriptionAlertDay(Treatment t) {
  if (t.prescriptionEnd == null) return null;
  final end = parseDay(t.prescriptionEnd!);
  return DateTime(end.year, end.month, end.day - t.prescriptionAlertDays);
}
