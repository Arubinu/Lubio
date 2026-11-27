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

/// Most days shown as one pack for non-cyclic treatments (6 weeks).
const maxPackDays = 42;

/// Length of one pack / display period, in days. Cyclic: active + pause
/// days. Otherwise one pack ([Treatment.packSize], else the box), spread
/// over the rhythm, kept between 1 and 6 weeks so the grid stays readable.
int periodLength(Treatment t) {
  final pills = t.packSize ?? t.stockPerBox;
  return switch (t.kind) {
    RhythmKind.cyclic => t.activeDays + t.pauseDays,
    RhythmKind.everyNDays => (pills * t.intervalDays).clamp(7, maxPackDays),
    _ => pills.clamp(7, maxPackDays),
  };
}

bool isDoseDay(Treatment t, DateTime date) {
  final d = _offset(t, date);
  if (d < 0) return false;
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

DateTime plannedAt(Treatment t, DateTime date) =>
    DateTime(date.year, date.month, date.day, t.minutes ~/ 60, t.minutes % 60);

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

CellStatus cellStatus(
  Treatment t,
  DateTime date,
  DateTime now,
  IntakeRecord? record,
) {
  if (!isDoseDay(t, date)) {
    return t.kind == RhythmKind.cyclic ? CellStatus.pause : CellStatus.skip;
  }
  if (record != null) {
    if (record.status == IntakeStatus.missed) return CellStatus.missed;
    final late = record.takenAt.difference(plannedAt(t, date)).inMinutes >
        t.toleranceMinutes;
    return late ? CellStatus.late : CellStatus.taken;
  }
  final c = daysBetween(now, date);
  if (c == 0) return CellStatus.today;
  return c < 0 ? CellStatus.missed : CellStatus.upcoming;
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
  IntakeRecord? Function(String day) recordFor, {
  int days = 30,
}) {
  final today = dateOnly(now);
  var planned = 0, taken = 0;
  final statuses = <CellStatus>[];
  for (var i = days - 1; i >= 0; i--) {
    final day = DateTime(today.year, today.month, today.day - i);
    if (!isDoseDay(t, day)) continue;
    final s = cellStatus(t, day, now, recordFor(dayKey(day)));
    if (s == CellStatus.today) continue; // still open
    planned++;
    if (s == CellStatus.taken || s == CellStatus.late) taken++;
    statuses.add(s);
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
  const DosePoint(this.date, this.status, this.offsetMinutes, this.record);

  final DateTime date;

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
  IntakeRecord? Function(String day) recordFor, {
  int days = 30,
}) {
  final today = dateOnly(now);
  final out = <DosePoint>[];
  for (var i = days - 1; i >= 0; i--) {
    final day = DateTime(today.year, today.month, today.day - i);
    if (!isDoseDay(t, day)) continue;
    final r = recordFor(dayKey(day));
    final s = cellStatus(t, day, now, r);
    final taken = s == CellStatus.taken || s == CellStatus.late;
    out.add(
      DosePoint(day, s, taken ? r!.takenAt.difference(plannedAt(t, day)).inMinutes : null, r),
    );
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

/// Units left: stock counted at [Treatment.stockDate] minus the doses taken
/// since then.
int stockLeft(Treatment t, Iterable<IntakeRecord> intakes) {
  final since = t.stockDate == null ? null : parseDay(t.stockDate!);
  final used = intakes.where(
    (r) =>
        r.treatmentId == t.id &&
        !r.test &&
        r.status == IntakeStatus.taken &&
        (since == null || !parseDay(r.day).isBefore(since)),
  );
  return (t.stockCount - used.length).clamp(0, 99999);
}

/// First planned day the stock no longer covers (null for on-demand
/// treatments or when it is more than two years away).
DateTime? stockRunOutDay(
  Treatment t,
  DateTime now,
  int stock, {
  required bool takenToday,
}) {
  if (t.kind == RhythmKind.prn) return null;
  var left = stock;
  var d = dateOnly(now);
  if (takenToday) d = DateTime(d.year, d.month, d.day + 1);
  for (var i = 0; i < 800; i++) {
    if (isDoseDay(t, d)) {
      if (left <= 0) return d;
      left--;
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
