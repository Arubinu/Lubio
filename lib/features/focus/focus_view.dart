// SPDX-License-Identifier: GPL-3.0-or-later
//
// "Focus" tab: today's dose (hero card) + bento grid, as in ui.html.

import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../core/format/format.dart';
import '../../core/intake/intake_store.dart';
import '../../core/model/treatment.dart';
import '../../core/schedule/schedule.dart';
import '../../shared/widgets.dart';
import '../../core/notifications/reminder_notifications.dart';
import '../regularity/regularity_screen.dart';
import '../settings/permission_checklist.dart';
import '../settings/settings_screen.dart';
import '../supply/supply_sheet.dart';
import '../../l10n/l10n.dart';
import 'on_demand_sheet.dart';

class FocusView extends StatelessWidget {
  const FocusView({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    final main = s.main;
    final alt = s.alternate;
    final prn = s.onDemand;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TabHeader(
          overline: longDate(s.now),
          title: s.now.hour >= 18 || s.now.hour < 4 ? context.l10n.greetingEvening : context.l10n.greetingDay,
          trailing: Row(
            children: [
              _StealthButton(active: s.stealth, onTap: () async {
                await s.toggleStealth();
                if (context.mounted) {
                  showToast(context, s.stealth ? context.l10n.stealthOn : context.l10n.stealthOff);
                }
              }),
              const SizedBox(width: 8),
              IconButton(
                tooltip: context.l10n.settings,
                style: IconButton.styleFrom(
                  backgroundColor: k.card,
                  side: BorderSide(color: k.border),
                ),
                icon: Icon(Icons.tune_rounded, size: 18, color: k.textSecondary),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SettingsScreen()),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const _Alerts(),
        if (main != null) _HeroCard(t: main) else const _EmptyHero(),
        const SizedBox(height: 12),
        // Left tile: the second treatment, or this week of the main one, so
        // that the row is never half empty.
        if (main != null || alt != null)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (alt != null)
                  Expanded(child: _AlternateCard(t: alt))
                else
                  Expanded(child: _WeekCard(t: main!)),
                if (main != null) ...[
                  const SizedBox(width: 12),
                  Expanded(child: _StockCard(t: main)),
                ],
              ],
            ),
          ),
        if (prn != null) ...[const SizedBox(height: 12), _OnDemandCard(t: prn)],
        if (main != null) ...[const SizedBox(height: 12), _RegularityCard(t: main)],
      ],
    );
  }
}

/// Banners above the hero card: blocked reminders, low stock, prescription
/// ending soon. Each one opens the screen that fixes it.
class _Alerts extends StatelessWidget {
  const _Alerts();

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    final asked = <String>{};
    final banners = <Widget>[
      if (ReminderNotifications.supported && s.remindersEnabled && !s.permissions.essentialOk)
        _Banner(
          icon: Icons.notifications_off_outlined,
          color: k.mandarin,
          title: context.l10n.alertRemindersBlockedTitle,
          text: context.l10n.alertRemindersBlockedText(s.permissions.done),
          onTap: () => showPermissionSheet(context),
        ),
      // Yesterday: the first dose without an answer of each treatment.
      for (final (t, dose) in s.yesterdayPending)
        if (asked.add(t.id))
        _Banner(
          icon: Icons.help_outline_rounded,
          color: k.cobalt,
          title: context.l10n.yesterdayBannerTitle(s.displayName(t)),
          text: context.l10n.yesterdayBannerText(minutesLabel(t.times[dose])),
          onTap: () => _askYesterday(context, t, dose),
        ),
      for (final w in s.supplyWarnings)
        w.kind == SupplyKind.stock
            ? _Banner(
                icon: Icons.inventory_2_outlined,
                color: k.mandarin,
                title: context.l10n.alertStockTitle(s.displayName(w.treatment)),
                text: s.stockOf(w.treatment) == 0
                    ? context.l10n.alertStockEmpty
                    : context.l10n.alertStockCovered(inlineDate(w.date.subtract(const Duration(days: 1)))),
                onTap: () => showSupplySheet(context, w.treatment),
              )
            : _Banner(
                icon: Icons.description_outlined,
                color: k.cobalt,
                title: context.l10n.alertRxTitle(s.displayName(w.treatment)),
                text: daysBetween(s.now, w.date) < 0
                    ? context.l10n.alertRxEnded(inlineDate(w.date))
                    : context.l10n.alertRxEnding(inlineDate(w.date)),
                onTap: () => showSupplySheet(context, w.treatment),
              ),
    ];
    return Column(
      children: [
        for (final b in banners) Padding(padding: const EdgeInsets.only(bottom: 10), child: b),
        if (banners.isNotEmpty) const SizedBox(height: 2),
      ],
    );
  }
}

/// Taken on time, at another time, or not taken: the same choices as in
/// the blister.
void _askYesterday(BuildContext context, Treatment t, int dose) {
  final s = AppScope.of(context);
  final date = DateTime(s.now.year, s.now.month, s.now.day - 1);
  final planned = plannedAt(t, date, dose);
  showLubioSheet<void>(
    context,
    title: context.l10n.yesterdayBannerTitle(s.displayName(t)),
    subtitle: context.l10n.yesterdayBannerText(hhmm(planned)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetButton(
          label: context.l10n.markOnTime(hhmm(planned)),
          trailing: '✓',
          style: SheetButtonStyle.primary,
          onTap: () async {
            Navigator.of(context).pop();
            await s.answerPast(t, date, dose, takenAt: planned);
          },
        ),
        SheetButton(
          label: context.l10n.takenOtherTime,
          trailing: '›',
          style: SheetButtonStyle.warning,
          onTap: () async {
            final picked = await showTimePicker(
              context: context,
              initialTime: TimeOfDay.fromDateTime(planned.add(const Duration(hours: 2))),
            );
            if (picked == null || !context.mounted) return;
            Navigator.of(context).pop();
            await s.answerPast(t, date, dose, takenAt: DateTime(date.year, date.month, date.day, picked.hour, picked.minute));
          },
        ),
        SheetButton(
          label: context.l10n.notTaken,
          trailing: '—',
          onTap: () async {
            Navigator.of(context).pop();
            await s.answerPast(t, date, dose);
          },
        ),
      ],
    ),
  );
}

class _Banner extends StatelessWidget {
  const _Banner({required this.icon, required this.color, required this.title, required this.text, required this.onTap});

  final IconData icon;
  final Color color;
  final String title;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Material(
      color: color.withValues(alpha: 0.1),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: color.withValues(alpha: 0.3))),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
          child: Row(
            children: [
              Icon(icon, size: 20, color: color),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: lubioText(13, weight: FontWeight.w600, color: k.text)),
                    Text(text, style: lubioText(11, color: k.textSecondary, height: 1.35)),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: k.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}

class _StealthButton extends StatelessWidget {
  const _StealthButton({required this.active, required this.onTap});

  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return MinTapTarget(
      label: context.l10n.stealthButton,
      toggled: active,
      onTap: onTap,
      child: Material(
        color: active ? k.accent : k.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: active ? k.accent : k.border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(
              children: [
                Icon(
                  active ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                  size: 15,
                  color: active ? LubioColors.ink : k.textSecondary,
                ),
                const SizedBox(width: 6),
                Text(context.l10n.stealthButton, style: lubioText(12, weight: FontWeight.w500, color: active ? LubioColors.ink : k.textSecondary)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Hero card

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.t});

  final Treatment t;

  String _rhythm(BuildContext context, Treatment t) => switch (t.kind) {
    RhythmKind.cyclic => context.l10n.rhythmCycle(t.activeDays, t.pauseDays),
    RhythmKind.daily => context.l10n.rhythmDaily,
    RhythmKind.everyNDays => context.l10n.rhythmEveryN(t.intervalDays),
    RhythmKind.prn => context.l10n.rhythmOnDemand,
  };

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    final now = s.now;
    final doseDay = isDoseDay(t, now);
    // Several doses a day: the card follows the next dose without an entry.
    final next = s.nextDoseToday(t);
    final record = s.lastRecordToday(t);
    final allDone = doseDay && next == null;
    final taken = allDone && record?.status == IntakeStatus.taken;
    final planned = plannedAt(t, now, next ?? record?.dose ?? 0);
    final window = Duration(minutes: t.toleranceMinutes);
    final tolLabel = durationLabel(window);

    final Widget badge;
    final Color glow;
    if (!doseDay) {
      final next = nextDoseDay(t, now);
      final suspended = t.suspendedOn(s.today);
      final back = next == null ? '' : '${inlineWeekday(next)} ${next.day}';
      badge = Badge2(
        label: next == null
            ? context.l10n.heroPause
            : suspended
            ? context.l10n.heroSuspended(back)
            : context.l10n.heroPauseUntil(back),
        color: k.cobalt,
      );
      glow = k.cobalt;
    } else if (allDone) {
      badge = Badge2(label: taken ? context.l10n.heroTaken : context.l10n.statusMissed, color: k.cobalt);
      glow = k.cobalt;
    } else if (now.isBefore(planned.subtract(window))) {
      badge = Badge2(label: context.l10n.heroPlanned(hhmm(planned)), color: k.accentText);
      glow = k.accent;
    } else if (now.isAfter(planned.add(window))) {
      badge = Badge2(label: context.l10n.heroLate(hhmm(planned)), color: k.mandarin, pulse: true);
      glow = k.mandarin;
    } else {
      badge = Badge2(label: context.l10n.heroWindow(hhmm(planned)), color: k.accentText, pulse: true);
      glow = k.accent;
    }

    return BentoCard(
      glow: glow,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Align(alignment: Alignment.centerLeft, child: badge)),
              const SizedBox(width: 8),
              if (doseDay && t.dosesPerDay > 1 && next != null)
                SoftChip(context.l10n.heroDoseOf(next + 1, t.dosesPerDay))
              else if (t.kind == RhythmKind.cyclic)
                SoftChip(context.l10n.heroCycleDay(periodIndex(t, now) + 1, periodLength(t))),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              PillTile(color: t.color),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.displayName(t),
                      overflow: TextOverflow.ellipsis,
                      style: lubioText(20, weight: FontWeight.w700, display: true, color: k.text),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      context.l10n.heroDose(doseLabel(context.l10n, t.doseOn(s.today)), _rhythm(context, t), timesLabel(t), tolLabel),
                      overflow: TextOverflow.ellipsis,
                      style: lubioText(12, color: k.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: !doseDay
                ? _PauseInfo(key: const ValueKey('pause'), t: t)
                : allDone && record != null
                ? _TakenRow(key: ValueKey('taken-${record.dose}'), t: t, record: record)
                : _PendingActions(key: ValueKey('pending-$next'), t: t),
          ),
        ],
      ),
    );
  }
}

class _PendingActions extends StatelessWidget {
  const _PendingActions({super.key, required this.t});

  final Treatment t;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    return Column(
      children: [
        SlideToConfirm(label: context.l10n.slideToConfirm, onConfirmed: () => s.takeToday(t)),
        const SizedBox(height: 6),
        SizedBox(
          width: double.infinity,
          child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            TextButton(
              onPressed: () => s.takeToday(t),
              child: Text(
                context.l10n.quickConfirm,
                style: lubioText(12, color: k.text).copyWith(decoration: TextDecoration.underline),
              ),
            ),
            TextButton(
              onPressed: () async {
                await s.snoozeToday(t);
                if (context.mounted) {
                  final at = DateTime.now().add(const Duration(minutes: 15));
                  showToast(context, context.l10n.snoozed(hhmm(at)));
                }
              },
              child: Text(context.l10n.notifActionSnooze, style: lubioText(12, weight: FontWeight.w700, color: k.mandarin)),
            ),
          ],
        ),
        ),
      ],
    );
  }
}

class _TakenRow extends StatelessWidget {
  const _TakenRow({super.key, required this.t, required this.record});

  final Treatment t;
  final IntakeRecord record;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    final missed = record.status == IntakeStatus.missed;
    final delta = record.takenAt.difference(plannedAt(t, s.now, record.dose));
    final inWindow = delta.inMinutes.abs() <= t.toleranceMinutes;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: k.inner.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: k.cobalt.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(color: k.cobalt.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(10)),
            child: Icon(Icons.check_rounded, size: 18, color: k.cobalt),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (missed)
                  Text(context.l10n.statusMissed, style: lubioText(12, weight: FontWeight.w600, color: k.text))
                else
                Text.rich(
                  TextSpan(
                    text: context.l10n.takenAtPrefix,
                    children: [
                      TextSpan(text: hhmm(record.takenAt), style: TextStyle(color: k.accentText)),
                      if (record.source == IntakeSource.notification) TextSpan(text: context.l10n.viaNotification),
                    ],
                  ),
                  style: lubioText(12, weight: FontWeight.w600, color: k.text, tabular: true),
                ),
                if (!missed)
                Text(
                  inWindow
                      ? context.l10n.inWindow(durationLabel(Duration(minutes: t.toleranceMinutes)))
                      : context.l10n.outsideWindow('${delta.isNegative ? '-' : '+'}${durationLabel(delta.abs())}'),
                  style: lubioText(11, color: k.textSecondary),
                ),
              ],
            ),
          ),
          ChipButton(label: context.l10n.cancel, onTap: () => s.undoToday(t)),
        ],
      ),
    );
  }
}

class _PauseInfo extends StatelessWidget {
  const _PauseInfo({super.key, required this.t});

  final Treatment t;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final s = AppScope.of(context);
    final next = nextDoseDay(t, s.now);
    return Text(
      next == null
          ? context.l10n.noDoseToday
          : context.l10n.noDoseTodayNext(inlineDate(next), minutesLabel(t.minutes)),
      style: lubioText(12, color: k.textSecondary),
    );
  }
}

class _EmptyHero extends StatelessWidget {
  const _EmptyHero();

  @override
  Widget build(BuildContext context) => BentoCard(
    child: Text(context.l10n.noMainTreatment, style: lubioText(13, color: context.tokens.textSecondary)),
  );
}

// -----------------------------------------------------------------------------
// Bento cards

class _AlternateCard extends StatelessWidget {
  const _AlternateCard({required this.t});

  final Treatment t;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    final today = dateOnly(s.now);
    final monday = today.subtract(Duration(days: today.weekday - 1));
    final nextDose = s.nextDoseToday(t);
    final dueToday = nextDose != null;
    final next = nextDoseDay(t, dueToday ? today : today.add(const Duration(days: 1)));
    final nextLabel = next == null
        ? '—'
        : '${daysBetween(today, next) == 0 ? context.l10n.today : daysBetween(today, next) == 1 ? context.l10n.tomorrow : longDate(next)} ${minutesLabel(dueToday ? t.times[nextDose] : t.minutes)}';

    return BentoCard(
      onTap: dueToday
          ? () async {
              await s.takeToday(t);
              if (context.mounted) showToast(context, context.l10n.doseRecordedFor(s.displayName(t)));
            }
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Badge2(
                label: switch (t.kind) {
                  RhythmKind.everyNDays => context.l10n.everyNBadge(t.intervalDays),
                  RhythmKind.cyclic => '${t.activeDays}/${t.pauseDays}',
                  _ => context.l10n.dailyBadge,
                },
                color: k.cobalt,
                solid: true,
              ),
              const Spacer(),
              PillDot(color: t.color, size: 10),
            ],
          ),
          const SizedBox(height: 12),
          Text(s.displayName(t), maxLines: 1, overflow: TextOverflow.ellipsis, style: lubioText(14, weight: FontWeight.w700, display: true, color: k.text)),
          const SizedBox(height: 2),
          Text.rich(
            TextSpan(text: dueToday ? context.l10n.toTakePrefix : context.l10n.nextPrefix, children: [
              TextSpan(text: nextLabel, style: TextStyle(color: k.text, fontWeight: FontWeight.w500)),
            ]),
            style: lubioText(11, color: k.textSecondary),
          ),
          const Spacer(),
          const SizedBox(height: 10),
          Divider(height: 1, color: k.border),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < 7; i++) _WeekDot(t: t, date: monday.add(Duration(days: i))),
            ],
          ),
        ],
      ),
    );
  }
}

/// Small tile shown when there is no second treatment: the current week of
/// the main treatment (confirmed doses so far, one dot per day).
class _WeekCard extends StatelessWidget {
  const _WeekCard({required this.t});

  final Treatment t;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    final today = dateOnly(s.now);
    final monday = today.subtract(Duration(days: today.weekday - 1));
    var planned = 0;
    var taken = 0;
    for (var d = monday; !d.isAfter(today); d = DateTime(d.year, d.month, d.day + 1)) {
      if (!isDoseDay(t, d)) continue;
      for (var dose = 0; dose < t.dosesPerDay; dose++) {
        planned++;
        final st = s.doseStatusOn(t, d, dose);
        if (st == CellStatus.taken || st == CellStatus.late) taken++;
      }
    }

    return BentoCard(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => RegularityScreen(treatmentId: t.id)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(context.l10n.thisWeek, style: lubioText(11, weight: FontWeight.w500, color: k.textSecondary)),
              const Spacer(),
              PillDot(color: t.color, size: 10),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text('$taken', style: lubioText(26, weight: FontWeight.w700, display: true, color: k.text, tabular: true)),
              const SizedBox(width: 4),
              Text('/ $planned', style: lubioText(12, color: k.textMuted, tabular: true)),
            ],
          ),
          Text(context.l10n.weekConfirmedCaption, style: lubioText(11, color: k.textSecondary)),
          const Spacer(),
          const SizedBox(height: 10),
          Divider(height: 1, color: k.border),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < 7; i++) _WeekDot(t: t, date: monday.add(Duration(days: i)), color: k.accent),
            ],
          ),
        ],
      ),
    );
  }
}

class _WeekDot extends StatelessWidget {
  const _WeekDot({required this.t, required this.date, this.color});

  final Treatment t;
  final DateTime date;

  /// Fill of a confirmed day (cobalt by default).
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    final status = s.statusOn(t, date);
    final isToday = daysBetween(s.now, date) == 0;
    final letter = weekdayInitial(date);
    final style = lubioText(9, weight: FontWeight.w600, color: k.textMuted);

    final fill = this.color ?? k.cobalt;
    final ring = this.color == null ? k.cobalt : k.accentText;
    BoxDecoration? deco;
    var color = k.textMuted;
    switch (status) {
      case CellStatus.taken || CellStatus.late:
        deco = BoxDecoration(color: fill, shape: BoxShape.circle);
        color = LubioColors.ink;
      case CellStatus.today || CellStatus.upcoming:
        deco = BoxDecoration(shape: BoxShape.circle, border: Border.all(color: ring.withValues(alpha: isToday ? 1 : 0.5)));
        color = isToday ? ring : k.textSecondary;
      case CellStatus.missed:
        deco = BoxDecoration(color: k.chip, shape: BoxShape.circle);
        color = k.textSecondary;
      case CellStatus.pause || CellStatus.skip:
        break;
    }
    return Container(
      width: 16,
      height: 16,
      alignment: Alignment.center,
      decoration: deco,
      child: Text(letter, style: style.copyWith(color: color)),
    );
  }
}

class _StockCard extends StatelessWidget {
  const _StockCard({required this.t});

  final Treatment t;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    final stock = s.stockOf(t);
    final daysLeft = s.stockDaysLeft(t);
    final low = s.stockLow(t);
    return BentoCard(
      onTap: () => showSupplySheet(context, t),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Text(context.l10n.stockBox, style: lubioText(11, weight: FontWeight.w500, color: k.textSecondary)),
              Badge2(
                label: low ? context.l10n.stockAlertBadge : daysLeft >= 999 ? context.l10n.stockYearsBadge : context.l10n.stockDaysBadge(daysLeft),
                color: low ? k.mandarin : k.accentText,
                solid: true,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text('$stock', style: lubioText(26, weight: FontWeight.w700, display: true, color: k.text, tabular: true)),
              const SizedBox(width: 4),
              Flexible(child: Text(context.l10n.stockPerBox(t.stockPerBox), style: lubioText(12, color: k.textMuted, tabular: true))),
            ],
          ),
          Text(
            daysLeft >= 999 ? context.l10n.coversYears : context.l10n.coversDays(daysLeft),
            style: lubioText(11, color: low ? k.mandarin : k.textSecondary),
          ),
          const Spacer(),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: SizedBox(
              height: 8,
              child: Stack(
                children: [
                  Container(color: k.chip),
                  FractionallySizedBox(
                    widthFactor: (stock / t.stockPerBox).clamp(0, 1).toDouble(),
                    child: Container(
                      decoration: BoxDecoration(gradient: LinearGradient(colors: [k.mandarin, k.accent])),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OnDemandCard extends StatelessWidget {
  const _OnDemandCard({required this.t});

  final Treatment t;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    final last = s.lastOnDemand(t);
    final interval = Duration(hours: t.minIntervalHours);
    final nextAt = last?.takenAt.add(interval);
    final waiting = nextAt != null && s.now.isBefore(nextAt);

    return BentoCard(
      onTap: () => showOnDemandSheet(context, t),
      child: Row(
        children: [
          PillTile(color: t.color, size: 40, capsule: true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(s.displayName(t), overflow: TextOverflow.ellipsis, style: lubioText(14, weight: FontWeight.w600, color: k.text)),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(color: k.chip, borderRadius: BorderRadius.circular(4)),
                      child: Text(context.l10n.onDemandBadge, style: lubioText(10, weight: FontWeight.w500, color: k.textSecondary)),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  waiting
                      ? context.l10n.onDemandWaiting(hhmm(last!.takenAt), hhmm(nextAt))
                      : context.l10n.onDemandAvailable(durationLabel(interval)),
                  style: lubioText(11, color: waiting ? k.mandarin : k.accentText, tabular: true),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: context.l10n.onDemandHistory,
            icon: Icon(Icons.history_rounded, size: 20, color: k.textSecondary),
            onPressed: () => showOnDemandSheet(context, t),
          ),
          ChipButton(
            label: waiting ? context.l10n.onDemandRecorded : context.l10n.onDemandAdd,
            onTap: waiting
                ? null
                : () async {
                    await s.logOnDemand(t);
                    if (context.mounted) showToast(context, context.l10n.onDemandLogged);
                  },
          ),
        ],
      ),
    );
  }
}

class _RegularityCard extends StatelessWidget {
  const _RegularityCard({required this.t});

  final Treatment t;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    final a = s.adherenceOf(t);
    final pct = decimal(a.ratio * 100);

    return BentoCard(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => RegularityScreen(treatmentId: t.id)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.l10n.regularityCardTitle, style: lubioText(11, color: k.textSecondary)),
                const SizedBox(height: 2),
                Text.rich(
                  TextSpan(
                    text: '$pct %',
                    children: [
                      TextSpan(
                        text: context.l10n.streakDays(a.streak),
                        style: lubioText(12, color: k.accentText),
                      ),
                    ],
                  ),
                  style: lubioText(18, weight: FontWeight.w700, display: true, color: k.text, tabular: true),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 32,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final st in a.recent)
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Container(
                      width: 6,
                      height: switch (st) {
                        CellStatus.taken => 32,
                        CellStatus.late => 20,
                        _ => 12,
                      },
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(99),
                        color: switch (st) {
                          CellStatus.taken => k.accent,
                          CellStatus.late => k.mandarin,
                          _ => k.chip,
                        },
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
