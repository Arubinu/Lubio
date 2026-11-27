// SPDX-License-Identifier: GPL-3.0-or-later
//
// "Protocoles" tab: list of treatments, their settings (reminders, time,
// stock), the "Nouveau protocole" sheet and the PDF summary export.

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../core/format/format.dart';
import '../../core/intake/intake_store.dart';
import '../../core/model/treatment.dart';
import '../../l10n/l10n.dart';
import '../../shared/widgets.dart';
import '../export/pdf_report.dart';
import '../journal/journal_view.dart';
import '../regularity/regularity_screen.dart';
import '../supply/supply_sheet.dart';

String rhythmLabel(L10n l, Treatment t) => switch (t.kind) {
  RhythmKind.cyclic => l.rhythmLabelCyclic(t.activeDays, t.pauseDays, minutesLabel(t.minutes)),
  RhythmKind.daily => l.rhythmLabelDaily(minutesLabel(t.minutes)),
  RhythmKind.everyNDays => l.rhythmLabelEveryN(t.intervalDays, minutesLabel(t.minutes)),
  RhythmKind.prn => l.rhythmLabelPrn(t.minIntervalHours),
};

Future<void> exportPdfReport(BuildContext context) async {
  final s = AppScope.of(context);
  final l = context.l10n;
  try {
    final bytes = await buildReport(
      l,
      ReportInput(
        now: DateTime.now(),
        treatments: s.treatments,
        intakes: s.intakes,
        journal: s.journal,
        tagLabel: (t) => journalTagLabel(l, t),
      ),
    );
    final uri = await FilePicker.saveFile(
      fileName: l.reportFileName(dayKey(DateTime.now())),
      bytes: bytes,
      mimeType: 'application/pdf',
    );
    if (uri != null && context.mounted) showToast(context, l.reportSaved);
  } on Exception {
    if (context.mounted) showToast(context, l.saveFailed);
  }
}

class ProtocolsView extends StatelessWidget {
  const ProtocolsView({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    final l = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TabHeader(
          overline: l.protocolsOverline,
          title: l.protocolsTitle,
          trailing: LimeButton(label: l.protocolsNew, onTap: () => _openAddSheet(context)),
        ),
        const SizedBox(height: 16),
        for (final t in s.treatments) ...[
          BentoCard(
            onTap: () => _openDetails(context, t),
            child: Row(
              children: [
                PillTile(color: t.color, size: 44, capsule: t.kind == RhythmKind.prn),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.displayName(t), style: lubioText(14, weight: FontWeight.w700, display: true, color: k.text)),
                      const SizedBox(height: 2),
                      Text(rhythmLabel(l, t), style: lubioText(11, color: k.textSecondary)),
                    ],
                  ),
                ),
                if (t.kind == RhythmKind.prn)
                  _StatusPill(label: l.pillOnDemand, accent: false)
                else if (s.remindersEnabled && t.reminders)
                  _StatusPill(label: l.pillReminders, accent: true)
                else
                  _StatusPill(label: l.pillNoReminders, accent: false),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        BentoCard(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.reportCardTitle, style: lubioText(12, weight: FontWeight.w600, color: k.text)),
                    const SizedBox(height: 2),
                    Text(l.reportCardSubtitle, style: lubioText(11, color: k.textSecondary)),
                  ],
                ),
              ),
              ChipButton(label: l.export, onTap: () => exportPdfReport(context)),
            ],
          ),
        ),
      ],
    );
  }

  void _openDetails(BuildContext context, Treatment t) {
    final s = AppScope.of(context);
    showLubioSheet<void>(
      context,
      title: s.displayName(t),
      subtitle: rhythmLabel(context.l10n, t),
      child: _Details(id: t.id, outer: context),
    );
  }

  void _openAddSheet(BuildContext context) => showLubioSheet<void>(
    context,
    title: context.l10n.newProtocol,
    child: _AddProtocolForm(state: AppScope.of(context)),
  );
}

/// Settings of one treatment; rebuilt from the state so changes show at once.
class _Details extends StatelessWidget {
  const _Details({required this.id, required this.outer});

  final String id;

  /// Context of the tab, used once the sheet is closed.
  final BuildContext outer;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    final l = context.l10n;
    final t = s.byId(id);
    if (t == null) return const SizedBox();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (t.kind != RhythmKind.prn) ...[
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l.treatmentReminders),
            subtitle: s.remindersEnabled ? null : Text(l.treatmentRemindersOff, style: lubioText(12, color: k.mandarin)),
            value: t.reminders,
            onChanged: (v) => s.setTreatmentReminders(t, v),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l.doseTime),
            trailing: Text(minutesLabel(t.minutes), style: lubioText(18, weight: FontWeight.w600, color: k.text, tabular: true)),
            onTap: () async {
              final picked = await showTimePicker(
                context: context,
                initialTime: TimeOfDay(hour: t.minutes ~/ 60, minute: t.minutes % 60),
              );
              if (picked != null) await s.updateTreatment(t.copyWith(minutes: picked.hour * 60 + picked.minute));
            },
          ),
          const SizedBox(height: 8),
        ],
        SheetButton(
          label: l.stockAndPrescription,
          trailing: '›',
          onTap: () {
            Navigator.of(context).pop();
            showSupplySheet(outer, t);
          },
        ),
        if (t.kind != RhythmKind.prn)
          SheetButton(
            label: l.viewRegularity,
            trailing: '›',
            onTap: () {
              Navigator.of(context).pop();
              Navigator.of(outer).push(MaterialPageRoute(builder: (_) => RegularityScreen(treatmentId: t.id)));
            },
          ),
        if (!t.isMain)
          SheetButton(
            label: l.deleteProtocol,
            trailing: '×',
            style: SheetButtonStyle.warning,
            onTap: () async {
              Navigator.of(context).pop();
              await s.removeTreatment(t);
              if (outer.mounted) showToast(outer, l.protocolDeleted);
            },
          ),
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.accent});

  final String label;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final c = accent ? k.accentText : k.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: accent ? k.accent.withValues(alpha: 0.12) : k.chip,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: accent ? k.accentText.withValues(alpha: 0.3) : k.border),
      ),
      child: Text(label, style: lubioText(10, weight: FontWeight.w600, color: c)),
    );
  }
}

class _AddProtocolForm extends StatefulWidget {
  const _AddProtocolForm({required this.state});

  final AppState state;

  @override
  State<_AddProtocolForm> createState() => _AddProtocolFormState();
}

class _AddProtocolFormState extends State<_AddProtocolForm> {
  final _name = TextEditingController();
  RhythmKind _kind = RhythmKind.daily;
  PillColor _color = PillColor.lime;
  TimeOfDay _time = const TimeOfDay(hour: 20, minute: 0);
  int _perBox = 30;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final s = widget.state;
    final l = context.l10n;
    final name = _name.text.trim().isEmpty ? l.defaultTreatmentName : _name.text.trim();
    final today = dayKey(DateTime.now());
    await s.addTreatment(
      Treatment(
        id: 't${DateTime.now().millisecondsSinceEpoch}',
        name: name,
        alias: l.protocolAlias((s.treatments.length + 1).toString().padLeft(2, '0')),
        kind: _kind,
        startDate: today,
        minutes: _time.hour * 60 + _time.minute,
        color: _color,
        stockCount: _perBox,
        stockPerBox: _perBox,
        stockDate: today,
      ),
    );
    if (!mounted) return;
    Navigator.of(context).pop();
    showToast(context, l.protocolAdded(name));
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final l = context.l10n;
    final label = lubioText(11, weight: FontWeight.w500, color: k.textSecondary);
    final kinds = [
      (RhythmKind.daily, l.kindDaily),
      (RhythmKind.everyNDays, l.kindEveryOther),
      (RhythmKind.cyclic, l.kindCyclic),
      (RhythmKind.prn, l.kindOnDemand),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l.treatmentName, style: label),
        const SizedBox(height: 6),
        TextField(
          controller: _name,
          style: lubioText(14, color: k.text),
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            hintText: l.treatmentNameHint,
            hintStyle: lubioText(14, color: k.textMuted),
            filled: true,
            fillColor: k.inner,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: k.border)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: k.accentText)),
          ),
        ),
        const SizedBox(height: 14),
        Text(l.rhythmType, style: label),
        const SizedBox(height: 6),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 3.6,
          children: [
            for (final (kind, text) in kinds)
              Semantics(
                selected: _kind == kind,
                button: true,
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => setState(() => _kind = kind),
                  child: Container(
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: _kind == kind ? k.accent.withValues(alpha: 0.15) : k.inner,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _kind == kind ? k.accentText : k.border),
                    ),
                    child: Text(text, style: lubioText(12, weight: FontWeight.w500, color: _kind == kind ? k.text : k.textSecondary)),
                  ),
                ),
              ),
          ],
        ),
        if (_kind != RhythmKind.prn) ...[
          const SizedBox(height: 14),
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () async {
              final picked = await showTimePicker(context: context, initialTime: _time);
              if (picked != null) setState(() => _time = picked);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(color: k.inner, borderRadius: BorderRadius.circular(12), border: Border.all(color: k.border)),
              child: Row(
                children: [
                  Text(l.doseTime, style: lubioText(13, color: k.textSecondary)),
                  const Spacer(),
                  Text(minutesLabel(_time.hour * 60 + _time.minute), style: lubioText(15, weight: FontWeight.w600, color: k.text, tabular: true)),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
          decoration: BoxDecoration(color: k.inner, borderRadius: BorderRadius.circular(12), border: Border.all(color: k.border)),
          child: Row(
            children: [
              Expanded(child: Text(l.tabletsPerBox, style: lubioText(13, color: k.textSecondary))),
              ChipButton(label: '−', onTap: _perBox > 1 ? () => setState(() => _perBox--) : null),
              SizedBox(
                width: 48,
                child: Text('$_perBox', textAlign: TextAlign.center, style: lubioText(15, weight: FontWeight.w600, color: k.text, tabular: true)),
              ),
              ChipButton(label: '+', onTap: _perBox < 999 ? () => setState(() => _perBox++) : null),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(l.tabletsPerBoxHint, style: lubioText(11, color: k.textMuted)),
        const SizedBox(height: 14),
        Text(l.pillColor, style: label),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final c in PillColor.values)
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Semantics(
                  selected: _color == c,
                  button: true,
                  label: c.name,
                  child: GestureDetector(
                    onTap: () => setState(() => _color = c),
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: _color == c ? k.text : Colors.transparent, width: 2),
                      ),
                      child: PillDot(color: c, size: 28),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 20),
        LimeButton(label: l.addToPlan, expand: true, onTap: _save),
        const SizedBox(height: 8),
        Text(l.addHint, textAlign: TextAlign.center, style: lubioText(11, color: k.textMuted)),
      ],
    );
  }
}
