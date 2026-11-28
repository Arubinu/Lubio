// SPDX-License-Identifier: GPL-3.0-or-later
//
// History of an on-demand treatment: add a dose taken earlier, change the
// date or time of an entry, or delete it.

import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../core/format/format.dart';
import '../../core/intake/intake_store.dart';
import '../../core/model/treatment.dart';
import '../../core/schedule/schedule.dart';
import '../../l10n/l10n.dart';
import '../../shared/widgets.dart';

Future<void> showOnDemandSheet(BuildContext context, Treatment t) {
  final s = AppScope.of(context);
  return showLubioSheet<void>(
    context,
    title: context.l10n.onDemandHistory,
    subtitle: s.displayName(t),
    child: _OnDemandHistory(id: t.id, outer: context),
  );
}

/// Date then time, starting from [initial]. Null if cancelled.
Future<DateTime?> pickDateTime(BuildContext context, DateTime initial) async {
  final now = DateTime.now();
  final date = await showDatePicker(
    context: context,
    initialDate: initial.isAfter(now) ? now : initial,
    firstDate: DateTime(now.year - 2),
    lastDate: now,
  );
  if (date == null || !context.mounted) return null;
  final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(initial));
  if (time == null) return null;
  return DateTime(date.year, date.month, date.day, time.hour, time.minute);
}

class _OnDemandHistory extends StatelessWidget {
  const _OnDemandHistory({required this.id, required this.outer});

  final String id;
  final BuildContext outer;

  static const _days = 30;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    final l = context.l10n;
    final t = s.byId(id);
    if (t == null) return const SizedBox();
    final from = dateOnly(s.now).subtract(const Duration(days: _days));
    final entries = [
      for (final r in s.intakes)
        if (r.treatmentId == t.id && !r.test && !r.takenAt.isBefore(from)) r,
    ]..sort((a, b) => b.takenAt.compareTo(a.takenAt));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetButton(
          label: l.addPastIntake,
          trailing: '+',
          style: SheetButtonStyle.primary,
          onTap: () async {
            final at = await pickDateTime(context, s.now);
            if (at == null) return;
            await s.logOnDemand(t, at: at);
            if (outer.mounted) showToast(outer, l.onDemandLogged);
          },
        ),
        const SizedBox(height: 6),
        if (entries.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(l.onDemandNone(_days), textAlign: TextAlign.center, style: lubioText(12, color: k.textMuted)),
          ),
        for (final r in entries)
          _Entry(t: t, r: r, outer: outer),
      ],
    );
  }
}

class _Entry extends StatelessWidget {
  const _Entry({required this.t, required this.r, required this.outer});

  final Treatment t;
  final IntakeRecord r;
  final BuildContext outer;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    final l = context.l10n;
    final dose = doseLabel(l, r.quantity != null ? DoseStep(from: r.day, quantity: r.quantity!, strength: r.strength) : t.doseOn(r.day));
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: k.chip,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${longDate(r.takenAt)} · ${hhmm(r.takenAt)}',
                      style: lubioText(13, weight: FontWeight.w600, color: k.text, tabular: true),
                    ),
                    Text(dose, style: lubioText(11, color: k.textSecondary)),
                  ],
                ),
              ),
              IconButton(
                tooltip: l.changeDateTime,
                icon: Icon(Icons.edit_outlined, size: 20, color: k.textSecondary),
                onPressed: () async {
                  final at = await pickDateTime(context, r.takenAt);
                  if (at == null) return;
                  await s.moveIntake(r, at);
                  if (outer.mounted) showToast(outer, l.intakeUpdated);
                },
              ),
              IconButton(
                tooltip: l.delete,
                icon: Icon(Icons.delete_outline_rounded, size: 20, color: k.mandarin),
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (c) => AlertDialog(
                      title: Text(l.deleteIntakeConfirm),
                      content: Text('${longDate(r.takenAt)} · ${hhmm(r.takenAt)}'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
                        TextButton(
                          style: TextButton.styleFrom(foregroundColor: k.mandarin),
                          onPressed: () => Navigator.pop(c, true),
                          child: Text(l.delete),
                        ),
                      ],
                    ),
                  );
                  if (ok != true) return;
                  await s.deleteIntake(r);
                  if (outer.mounted) showToast(outer, l.intakeDeleted);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
