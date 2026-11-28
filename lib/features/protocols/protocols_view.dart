// SPDX-License-Identifier: GPL-3.0-or-later
//
// "Protocoles" tab: list of treatments, their settings (reminders, time,
// stock), the "Nouveau protocole" sheet and the PDF summary export.

import 'dart:typed_data';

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
import '../../core/platform/system_bridge.dart';
import '../../shared/pill_color_picker.dart';
import '../../core/schedule/schedule.dart';
import '../../shared/dose_widgets.dart';
import '../export/csv_export.dart';

String rhythmLabel(L10n l, Treatment t) => switch (t.kind) {
  RhythmKind.cyclic => l.rhythmLabelCyclic(t.activeDays, t.pauseDays, timesLabel(t)),
  RhythmKind.daily => l.rhythmLabelDaily(timesLabel(t)),
  RhythmKind.everyNDays => l.rhythmLabelEveryN(t.intervalDays, timesLabel(t)),
  RhythmKind.prn => l.rhythmLabelPrn(t.minIntervalHours),
};

/// Saves [bytes] where the user chooses. On Android, the full content:// URI
/// (file_picker only returns its path part, which no app can open).
Future<String?> _saveFile(String name, String mimeType, Uint8List bytes) async {
  if (SystemBridge.canOpenDocuments) return SystemBridge.saveDocument(name, mimeType, bytes);
  final uri = await FilePicker.saveFile(fileName: name, bytes: bytes, mimeType: mimeType);
  return uri?.toString();
}

Future<void> exportPdfReport(BuildContext context) async {
  final s = AppScope.of(context);
  final l = context.l10n;
  final pl = pdfL10n(l);
  try {
    final bytes = await buildReport(
      pl,
      ReportInput(
        now: DateTime.now(),
        treatments: s.treatments,
        intakes: s.intakes,
        journal: s.journal,
        tagLabel: (t) => journalTagLabel(pl, t),
        person: s.multiProfile ? s.profile?.name : null,
      ),
    );
    final uri = await _saveFile(l.reportFileName(dayKey(DateTime.now())), 'application/pdf', bytes);
    if (uri == null || !context.mounted) return;
    showToast(
      context,
      l.reportSaved,
      actionLabel: SystemBridge.canOpenDocuments ? l.open : null,
      onAction: SystemBridge.canOpenDocuments
          ? () async {
              final ok = await SystemBridge.openDocument(uri, 'application/pdf');
              if (!ok && context.mounted) showToast(context, l.noAppToOpen);
            }
          : null,
    );
  } on Exception {
    if (context.mounted) showToast(context, l.saveFailed);
  }
}

/// Whole history as CSV, saved where the user chooses.
Future<void> exportCsv(BuildContext context) async {
  final s = AppScope.of(context);
  final l = context.l10n;
  try {
    final bytes = buildCsv(
      l,
      ReportInput(
        now: DateTime.now(),
        treatments: s.treatments,
        intakes: s.intakes,
        journal: s.journal,
        tagLabel: (t) => journalTagLabel(l, t),
      ),
    );
    final uri = await _saveFile(l.csvFileName(dayKey(DateTime.now())), 'text/csv', bytes);
    if (uri == null || !context.mounted) return;
    showToast(
      context,
      l.csvSaved,
      actionLabel: SystemBridge.canOpenDocuments ? l.open : null,
      onAction: SystemBridge.canOpenDocuments
          ? () async {
              final ok = await SystemBridge.openDocument(uri, 'text/csv');
              if (!ok && context.mounted) showToast(context, l.noAppToOpen);
            }
          : null,
    );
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
          // The buttons' 48 px tap targets already add 8 px above and below them.
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.reportCardTitle, style: lubioText(12, weight: FontWeight.w600, color: k.text)),
                    const SizedBox(height: 2),
                    Text(l.reportCardSubtitle, style: lubioText(11, color: k.textSecondary)),
                    const SizedBox(height: 2),
                    Text(l.reportCardCsv, style: lubioText(11, color: k.textMuted)),
                    if (pdfEnglishLanguages.contains(l.localeName))
                      Text(l.pdfInEnglish, style: lubioText(11, color: k.textMuted)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              IntrinsicWidth(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ChipButton(label: 'PDF', onTap: () => exportPdfReport(context)),
                    ChipButton(label: 'CSV', onTap: () => exportCsv(context)),
                  ],
                ),
              ),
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
          const SizedBox(height: 4),
          _TimesEditor(t: t),
          const SizedBox(height: 12),
        ],
        _TileGrid(
          tiles: [
            _Tile(
              icon: Icons.medication_outlined,
              title: l.tileDose,
              value: doseLabel(l, t.doseOn(s.today)),
              onTap: () async {
                final step = await showDoseDialog(context, t);
                if (step != null) await s.updateTreatment(t.withDoseStep(step));
              },
            ),
            _Tile(
              icon: Icons.inventory_2_outlined,
              title: l.tileStock,
              value: l.inStock(s.stockOf(t)),
              warning: s.stockLow(t),
              onTap: () {
                Navigator.of(context).pop();
                showSupplySheet(outer, t);
              },
            ),
            if (t.kind != RhythmKind.prn)
              _Tile(
                icon: Icons.insights_rounded,
                title: l.tileRegularity,
                value: l.tileRegularityValue(decimal(s.adherenceOf(t).ratio * 100, digits: 0)),
                onTap: () {
                  Navigator.of(context).pop();
                  Navigator.of(outer).push(MaterialPageRoute(builder: (_) => RegularityScreen(treatmentId: t.id)));
                },
              ),
            if (t.kind != RhythmKind.prn)
              _Tile(
                icon: Icons.event_busy_outlined,
                title: l.tileSuspensions,
                value: [
                  if (t.suspensions.any((x) => x.to.compareTo(s.today) >= 0))
                    l.tileSuspendedCount(t.suspensions.where((x) => x.to.compareTo(s.today) >= 0).length)
                  else
                    l.tileNone,
                  if (t.packAlert) l.tilePackAlertOn,
                ].join(' · '),
                onTap: () => showLubioSheet<void>(
                  context,
                  title: l.pausesAndAlerts,
                  subtitle: s.displayName(t),
                  child: _PausesPanel(id: t.id),
                ),
              ),
            _Tile(
              icon: Icons.palette_outlined,
              title: l.tileNameColor,
              value: t.alias,
              trailing: PillDot(color: t.color, size: 14),
              onTap: () => showLubioSheet<void>(
                context,
                title: l.nameAndColor,
                subtitle: s.displayName(t),
                child: _NamePanel(id: t.id),
              ),
            ),
          ],
        ),
        if (!t.isMain)
          Align(
            alignment: Alignment.center,
            child: TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: k.mandarin),
              icon: const Icon(Icons.delete_outline_rounded, size: 18),
              label: Text(l.deleteProtocol),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (c) => AlertDialog(
                    title: Text(l.deleteProtocolConfirm),
                    content: Text(l.deleteProtocolText),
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
                if (ok != true || !context.mounted) return;
                Navigator.of(context).pop();
                await s.removeTreatment(t);
                if (outer.mounted) showToast(outer, l.protocolDeleted);
              },
            ),
          ),
      ],
    );
  }
}

/// Two tiles per row, same height in a row.
class _TileGrid extends StatelessWidget {
  const _TileGrid({required this.tiles});

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < tiles.length; i += 2)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              // A last tile alone takes the whole width.
              children: i + 1 < tiles.length
                  ? [Expanded(child: tiles[i]), const SizedBox(width: 10), Expanded(child: tiles[i + 1])]
                  : [Expanded(child: tiles[i])],
            ),
          ),
        ),
    ],
  );
}

/// Icon, title and current value; opens the matching settings.
class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.title,
    required this.value,
    required this.onTap,
    this.trailing,
    this.warning = false,
  });

  final IconData icon;
  final String title;
  final String value;
  final VoidCallback onTap;
  final Widget? trailing;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final tint = warning ? k.mandarin : k.accentText;
    return Material(
      color: k.chip,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: warning ? k.mandarin.withValues(alpha: 0.4) : k.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: tint.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(11)),
                child: Icon(icon, size: 20, color: tint),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      children: [
                        Flexible(child: Text(title, style: lubioText(13, weight: FontWeight.w600, color: k.text))),
                        if (trailing != null) ...[const SizedBox(width: 6), trailing!],
                      ],
                    ),
                    const SizedBox(height: 1),
                    Text(
                      value,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: lubioText(11, color: warning ? k.mandarin : k.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Times of the doses of the day: tap to change, × to remove, + to add.
class _TimesEditor extends StatelessWidget {
  const _TimesEditor({required this.t});

  final Treatment t;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    final l = context.l10n;
    Future<int?> pick(int minutes) async {
      final picked = await showTimePicker(context: context, initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60));
      return picked == null ? null : picked.hour * 60 + picked.minute;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l.doseTimes, style: lubioText(11, weight: FontWeight.w500, color: k.textSecondary)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final (i, m) in t.times.indexed)
              InputChip(
                label: Text(minutesLabel(m), style: lubioText(15, weight: FontWeight.w600, color: k.text, tabular: true)),
                onPressed: () async {
                  final v = await pick(m);
                  if (v != null) await s.updateTreatment(t.withTimes([...t.times]..[i] = v));
                },
                onDeleted: t.dosesPerDay > 1 ? () => s.updateTreatment(t.withTimes([...t.times]..removeAt(i))) : null,
              ),
            if (t.dosesPerDay < maxDosesPerDay)
              ChipButton(
                label: l.addTime,
                onTap: () async {
                  final v = await pick((t.times.last + 12 * 60) % (24 * 60));
                  if (v != null) await s.updateTreatment(t.withTimes([...t.times, v]));
                },
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text(l.severalTimesHint, style: lubioText(11, color: k.textMuted)),
      ],
    );
  }
}

/// Sub-sheet: suspensions and the new-pack alert.
class _PausesPanel extends StatelessWidget {
  const _PausesPanel({required this.id});

  final String id;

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
        _SuspensionEditor(t: t),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l.packAlert),
          subtitle: Text(l.packAlertHelp, style: lubioText(12, color: k.textSecondary)),
          value: t.packAlert,
          onChanged: (v) => s.updateTreatment(t.copyWith(packAlert: v)),
        ),
      ],
    );
  }
}

/// Sub-sheet: name, name in discreet mode, pill colour.
class _NamePanel extends StatefulWidget {
  const _NamePanel({required this.id});

  final String id;

  @override
  State<_NamePanel> createState() => _NamePanelState();
}

class _NamePanelState extends State<_NamePanel> {
  late final AppState _s = AppScope.of(context);
  late final Treatment? _t0 = _s.byId(widget.id);
  late final _name = TextEditingController(text: _t0?.name ?? '');
  late final _alias = TextEditingController(text: _t0?.alias ?? '');

  /// Saved when the sheet closes (or on "done" on the keyboard).
  void _save() {
    final t = _s.byId(widget.id);
    if (t == null) return;
    final name = _name.text.trim();
    final alias = _alias.text.trim();
    if ((name.isEmpty || name == t.name) && (alias.isEmpty || alias == t.alias)) return;
    _s.updateTreatment(t.copyWith(name: name.isEmpty ? null : name, alias: alias.isEmpty ? null : alias));
  }

  @override
  void dispose() {
    _save();
    _name.dispose();
    _alias.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final l = context.l10n;
    final t = AppScope.of(context).byId(widget.id);
    if (t == null) return const SizedBox();
    InputDecoration deco(String label) => InputDecoration(
      labelText: label,
      filled: true,
      fillColor: k.inner,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: k.border)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: k.accentText)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _name,
          textCapitalization: TextCapitalization.sentences,
          style: lubioText(14, color: k.text),
          decoration: deco(l.treatmentName),
          onSubmitted: (_) => _save(),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _alias,
          style: lubioText(14, color: k.text),
          decoration: deco(l.stealthAlias),
          onSubmitted: (_) => _save(),
        ),
        const SizedBox(height: 16),
        Text(l.pillColorChange, style: lubioText(11, weight: FontWeight.w500, color: k.textSecondary)),
        const SizedBox(height: 8),
        PillColorPicker(value: t.color, onChanged: (c) => _s.updateTreatment(t.copyWith(color: c))),
      ],
    );
  }
}

/// Periods without doses: add one with a date range, remove one with ×.
class _SuspensionEditor extends StatelessWidget {
  const _SuspensionEditor({required this.t});

  final Treatment t;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    final l = context.l10n;
    final now = dateOnly(s.now);
    // Past suspensions stay in the data (history) but are not listed.
    final current = [for (final x in t.suspensions) if (x.to.compareTo(s.today) >= 0) x];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetButton(
          label: l.suspendPeriod,
          trailing: '›',
          onTap: () async {
            final range = await showDateRangePicker(
              context: context,
              firstDate: DateTime(now.year - 1),
              lastDate: DateTime(now.year + 2, 12, 31),
              initialDateRange: DateTimeRange(start: now, end: DateTime(now.year, now.month, now.day + 6)),
              helpText: l.suspendPeriod,
            );
            if (range == null) return;
            await s.updateTreatment(t.withSuspension(Suspension(from: dayKey(range.start), to: dayKey(range.end))));
          },
        ),
        for (final x in current)
          Row(
            children: [
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  l.suspendedRange(inlineDate(parseDay(x.from)), inlineDate(parseDay(x.to))),
                  style: lubioText(12, color: k.text),
                ),
              ),
              IconButton(
                tooltip: l.removeSuspension,
                icon: Icon(Icons.close_rounded, size: 18, color: k.textSecondary),
                onPressed: () => s.updateTreatment(t.withoutSuspension(x)),
              ),
            ],
          ),
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 4),
          child: Text(l.suspendHelp, style: lubioText(11, color: k.textMuted)),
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
  double _quantity = 1;
  final _strength = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _strength.dispose();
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
        alias: l.protocolAlias((s.allTreatments.length + 1).toString().padLeft(2, '0')),
        kind: _kind,
        startDate: today,
        minutes: _time.hour * 60 + _time.minute,
        color: _color,
        stockCount: _perBox.toDouble(),
        stockPerBox: _perBox,
        doseSteps: [
          if (_quantity != 1 || _strength.text.trim().isNotEmpty)
            DoseStep(
              from: today,
              quantity: _quantity,
              strength: _strength.text.trim().isEmpty ? null : _strength.text.trim(),
            ),
        ],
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
          // No padding: by default it would add the status bar height above the grid.
          padding: EdgeInsets.zero,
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
          padding: const EdgeInsets.fromLTRB(14, 0, 2, 0),
          decoration: BoxDecoration(color: k.inner, borderRadius: BorderRadius.circular(12), border: Border.all(color: k.border)),
          child: Row(
            children: [
              Expanded(child: Text(l.tabletsPerBox, style: lubioText(13, color: k.textSecondary))),
              const SizedBox(width: 10),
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
        QuantityRow(value: _quantity, onChanged: (v) => setState(() => _quantity = v)),
        const SizedBox(height: 8),
        StrengthField(controller: _strength),
        const SizedBox(height: 14),
        Text(l.pillColor, style: label),
        const SizedBox(height: 8),
        PillColorPicker(value: _color, onChanged: (c) => setState(() => _color = c)),
        const SizedBox(height: 20),
        LimeButton(label: l.addToPlan, expand: true, onTap: _save),
        const SizedBox(height: 8),
        Text(l.addHint, textAlign: TextAlign.center, style: lubioText(11, color: k.textMuted)),
      ],
    );
  }
}
