// SPDX-License-Identifier: GPL-3.0-or-later
//
// "Plaquette" tab: digital twin of the current pack. Tapping a past or
// current cell lets the user correct it.

import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../core/format/format.dart';
import '../../core/intake/intake_store.dart';
import '../../core/model/treatment.dart';
import '../../core/schedule/schedule.dart';
import '../../shared/widgets.dart';
import '../../l10n/l10n.dart';

class BlisterView extends StatefulWidget {
  const BlisterView({super.key});

  @override
  State<BlisterView> createState() => _BlisterViewState();
}

class _BlisterViewState extends State<BlisterView> {
  String? _selectedId;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    final list = s.scheduled;
    if (list.isEmpty) {
      return TabHeader(overline: context.l10n.tabBlister, title: context.l10n.noTreatment);
    }
    final t = list.firstWhere((x) => x.id == _selectedId, orElse: () => list.first);
    final start = periodStart(t, s.now);
    final len = periodLength(t);
    final days = [for (var i = 0; i < len; i++) DateTime(start.year, start.month, start.day + i)];

    final (title, subtitle) = switch (t.kind) {
      RhythmKind.cyclic => (
        context.l10n.blisterCyclicTitle(monthName(start), len),
        context.l10n.blisterCyclicSubtitle(t.activeDays, t.pauseDays),
      ),
      RhythmKind.everyNDays => (context.l10n.blisterEveryNTitle(t.intervalDays), context.l10n.blisterEveryNSubtitle((len / t.intervalDays).ceil() * t.dosesPerDay, len)),
      _ => (context.l10n.blisterDailyTitle(len), context.l10n.blisterDailySubtitle),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TabHeader(overline: context.l10n.blisterOverline, title: context.l10n.blisterTitle),
        const SizedBox(height: 16),
        if (list.length > 1) ...[
          _Segmented(
            labels: [for (final x in list) s.displayName(x)],
            index: list.indexOf(t),
            onChanged: (i) => setState(() => _selectedId = list[i].id),
          ),
          const SizedBox(height: 16),
        ],
        BentoCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: lubioText(16, weight: FontWeight.w700, display: true, color: k.text)),
                        Text(subtitle, style: lubioText(11, color: k.textSecondary)),
                      ],
                    ),
                  ),
                  SoftChip(context.l10n.blisterTapHint),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  for (var i = 0; i < 7; i++)
                    Expanded(
                      child: Text(
                        weekdayInitial(days[i]),
                        textAlign: TextAlign.center,
                        style: lubioText(10, weight: FontWeight.w700, color: k.textMuted),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              GridView.count(
                crossAxisCount: 7,
                // No padding: by default it would add the status bar height above the grid.
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                children: [
                  for (var i = 0; i < days.length; i++)
                    _Well(t: t, date: days[i], number: i + 1),
                ],
              ),
              const SizedBox(height: 18),
              Divider(height: 1, color: k.border),
              const SizedBox(height: 14),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 12,
                runSpacing: 8,
                children: [
                  _Legend(dot: PillDot(color: t.color, size: 10), label: context.l10n.legendTaken),
                  _Legend(dot: LateDot(color: t.color, size: 10), label: context.l10n.legendOutside),
                  _Legend(
                    dot: t.kind == RhythmKind.cyclic
                        ? const PauseDot(size: 10)
                        : SizedBox(width: 10, child: Text('—', textAlign: TextAlign.center, style: lubioText(10, color: k.textMuted))),
                    label: t.kind == RhythmKind.cyclic ? context.l10n.legendPause : context.l10n.legendNoDose,
                  ),
                  _Legend(
                    dot: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: k.textMuted)),
                    ),
                    label: context.l10n.legendUpcoming,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: k.cobalt.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: k.cobalt.withValues(alpha: 0.25)),
          ),
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(text: context.l10n.tipLabel, style: TextStyle(color: k.cobalt, fontWeight: FontWeight.w700)),
                TextSpan(text: context.l10n.blisterTip),
              ],
            ),
            style: lubioText(12, color: k.text, height: 1.5),
          ),
        ),
      ],
    );
  }
}

class _Segmented extends StatelessWidget {
  const _Segmented({required this.labels, required this.index, required this.onChanged});

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: k.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: k.border)),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  constraints: const BoxConstraints(minHeight: 48),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  decoration: BoxDecoration(color: i == index ? k.accent : Colors.transparent, borderRadius: BorderRadius.circular(12)),
                  child: Text(
                    labels[i],
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: lubioText(12, weight: i == index ? FontWeight.w600 : FontWeight.w500, color: i == index ? LubioColors.ink : k.textSecondary),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.dot, required this.label});

  final Widget dot;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [dot, const SizedBox(width: 6), Text(label, style: lubioText(11, color: context.tokens.textSecondary))],
  );
}

class _Well extends StatelessWidget {
  const _Well({required this.t, required this.date, required this.number});

  final Treatment t;
  final DateTime date;
  final int number;

  static String _label(BuildContext context, CellStatus s) => switch (s) {
    CellStatus.taken => context.l10n.statusTaken,
    CellStatus.late => context.l10n.statusLate,
    CellStatus.missed => context.l10n.statusMissed,
    CellStatus.today => context.l10n.statusToday,
    CellStatus.pause => context.l10n.statusPause,
    CellStatus.skip => context.l10n.statusSkip,
    CellStatus.upcoming => context.l10n.statusUpcoming,
  };

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    final status = s.statusOn(t, date);
    final isToday = daysBetween(s.now, date) == 0;
    final editable = isDoseDay(t, date) && daysBetween(s.now, date) <= 0;
    // Several doses a day, some of them taken: "1/2".
    var takenCount = 0;
    if (t.dosesPerDay > 1 && isDoseDay(t, date)) {
      for (var i = 0; i < t.dosesPerDay; i++) {
        final st = s.doseStatusOn(t, date, i);
        if (st == CellStatus.taken || st == CellStatus.late) takenCount++;
      }
    }
    final partial = takenCount > 0 && (status == CellStatus.missed || status == CellStatus.today);

    final Widget visual = partial
        ? Text('$takenCount/${t.dosesPerDay}', style: lubioText(10, weight: FontWeight.w700, color: k.accentText, tabular: true))
        : switch (status) {
      CellStatus.taken => PillDot(color: t.color),
      CellStatus.late => LateDot(color: t.color),
      CellStatus.pause => const PauseDot(),
      CellStatus.today => Container(
        width: 16,
        height: 16,
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: k.accentText, width: 2)),
      ),
      CellStatus.missed => Icon(Icons.close_rounded, size: 14, color: k.textMuted),
      CellStatus.skip => Text('—', style: lubioText(10, color: k.textMuted)),
      CellStatus.upcoming => Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: k.textMuted.withValues(alpha: 0.6))),
      ),
    };

    return Semantics(
      button: editable,
      label: context.l10n.cellSemantics(number, '${weekdayName(date)} ${date.day}', _label(context, status)),
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: editable ? () => _openSheet(context, s) : null,
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: k.dark
                    ? const [Color(0xFF101216), Color(0xFF1B1E25)]
                    : const [Color(0xFFE6E9EE), Color(0xFFF3F5F8)],
              ),
              border: Border.all(color: isToday ? k.accentText : k.border, width: isToday ? 2 : 1),
            ),
            // Very large fonts: the content shrinks to fit the cell.
            child: Padding(
              padding: const EdgeInsets.all(3),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('$number', style: lubioText(9, weight: FontWeight.w600, color: k.textSecondary, tabular: true)),
                    const SizedBox(height: 2),
                    visual,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _openSheet(BuildContext context, AppState s) {
    if (t.dosesPerDay == 1) return _openDoseSheet(context, s, 0);
    // Several doses a day: choose the dose first.
    showLubioSheet<void>(
      context,
      title: context.l10n.cellSheetTitle(number, '${weekdayName(date)} ${date.day}'),
      subtitle: context.l10n.cellSheetStatus(_label(context, s.statusOn(t, date))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < t.dosesPerDay; i++)
            SheetButton(
              label: '${minutesLabel(t.times[i])} · ${_label(context, s.doseStatusOn(t, date, i))}',
              trailing: '›',
              onTap: () {
                Navigator.of(context).pop();
                _openDoseSheet(context, s, i);
              },
            ),
        ],
      ),
    );
  }

  void _openDoseSheet(BuildContext context, AppState s, int dose) {
    final planned = plannedAt(t, date, dose);
    final status = s.doseStatusOn(t, date, dose);
    final record = s.recordFor(t, dayKey(date), dose);
    final isToday = daysBetween(s.now, date) == 0;
    final statusText = _label(context, status);
    showLubioSheet<void>(
      context,
      title: context.l10n.cellSheetTitle(number, '${weekdayName(date)} ${date.day}'),
      subtitle: context.l10n.cellSheetStatus(t.dosesPerDay > 1 ? '${hhmm(planned)} · $statusText' : statusText),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetButton(
            label: context.l10n.markOnTime(hhmm(planned)),
            trailing: '✓',
            style: SheetButtonStyle.primary,
            onTap: () async {
              Navigator.of(context).pop();
              await s.setCell(t, date, dose: dose, takenAt: planned);
              if (context.mounted) showToast(context, context.l10n.dayUpdated(number));
            },
          ),
          SheetButton(
            label: context.l10n.takenOtherTime,
            trailing: '›',
            style: SheetButtonStyle.warning,
            onTap: () async {
              final picked = await showTimePicker(
                context: context,
                initialTime: TimeOfDay.fromDateTime(planned.add(const Duration(hours: 2))),
              );
              if (picked == null || !context.mounted) return;
              Navigator.of(context).pop();
              await s.setCell(t, date, dose: dose, takenAt: DateTime(date.year, date.month, date.day, picked.hour, picked.minute));
              if (context.mounted) showToast(context, context.l10n.dayUpdated(number));
            },
          ),
          // A past day without an entry is already "not taken": one option
          // covers both "forgotten" and "erase". Today, "not taken" is
          // stored so that the day's reminders stop.
          if (isToday && record?.status == IntakeStatus.taken)
            SheetButton(
              label: context.l10n.undoConfirmation,
              trailing: '×',
              onTap: () async {
                Navigator.of(context).pop();
                await s.setCell(t, date, dose: dose, clear: true);
                if (context.mounted) showToast(context, context.l10n.undoneToast);
              },
            )
          else if (isToday && record?.status == IntakeStatus.missed)
            SheetButton(
              label: context.l10n.backToPending,
              trailing: '×',
              onTap: () async {
                Navigator.of(context).pop();
                await s.setCell(t, date, dose: dose, clear: true);
                if (context.mounted) showToast(context, context.l10n.remindersRestored);
              },
            )
          else if (isToday)
            SheetButton(
              label: context.l10n.notTakenToday,
              trailing: '—',
              onTap: () async {
                Navigator.of(context).pop();
                await s.setCell(t, date, dose: dose, notTaken: true);
                if (context.mounted) showToast(context, context.l10n.notTakenTodayToast);
              },
            )
          else if (record != null)
            SheetButton(
              label: context.l10n.notTaken,
              trailing: '—',
              onTap: () async {
                Navigator.of(context).pop();
                await s.setCell(t, date, dose: dose, notTaken: true);
                if (context.mounted) showToast(context, context.l10n.dayUpdated(number));
              },
            ),
        ],
      ),
    );
  }
}

