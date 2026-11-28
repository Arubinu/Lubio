// SPDX-License-Identifier: GPL-3.0-or-later
//
// "Journal" tab: dated notes with optional tags (headache, fatigue…).
// Lubio stores and shows them back, it never interprets them.

import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../core/format/format.dart';
import '../../core/intake/intake_store.dart';
import '../../core/model/journal.dart';
import '../../core/schedule/schedule.dart';
import '../../l10n/l10n.dart';
import '../../shared/widgets.dart';

String journalTagLabel(L10n l, String tag) => switch (tag) {
  'headache' => l.tagHeadache,
  'nausea' => l.tagNausea,
  'bleeding' => l.tagBleeding,
  'spotting' => l.tagSpotting,
  'pain' => l.tagPain,
  'fatigue' => l.tagFatigue,
  'mood' => l.tagMood,
  'sleep' => l.tagSleep,
  'skin' => l.tagSkin,
  'other' => l.tagOther,
  _ => tag,
};

class JournalView extends StatelessWidget {
  const JournalView({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    final l = context.l10n;

    // Tags of the last 30 days, most frequent first.
    final since = DateTime(s.now.year, s.now.month, s.now.day - 29);
    final counts = <String, int>{};
    for (final e in s.journal) {
      if (parseDay(e.day).isBefore(since)) continue;
      for (final t in e.tags) {
        counts[t] = (counts[t] ?? 0) + 1;
      }
    }
    final frequent = counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    // Entries grouped by day, newest first.
    final days = <String, List<JournalEntry>>{};
    for (final e in [...s.journal]..sort((a, b) => b.day.compareTo(a.day))) {
      days.putIfAbsent(e.day, () => []).add(e);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TabHeader(
          overline: l.journalOverline,
          title: l.journalTitle,
          trailing: LimeButton(label: l.journalAdd, onTap: () => showJournalEditor(context)),
        ),
        const SizedBox(height: 16),
        if (frequent.isNotEmpty) ...[
          BentoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Overline(l.journalRecent),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final e in frequent) SoftChip(l.journalTagCount(journalTagLabel(l, e.key), e.value)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (days.isEmpty)
          BentoCard(child: Text(l.journalEmpty, style: lubioText(13, color: k.textSecondary, height: 1.45))),
        for (final MapEntry(key: day, value: entries) in days.entries) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 6, 4, 8),
            child: Text(
              daysBetween(s.now, parseDay(day)) == 0 ? l.today : longDate(parseDay(day)),
              style: lubioText(12, weight: FontWeight.w600, color: k.textSecondary),
            ),
          ),
          for (final e in entries) ...[
            _EntryCard(entry: e),
            const SizedBox(height: 10),
          ],
        ],
        const SizedBox(height: 6),
        Text(l.journalPrivacy, textAlign: TextAlign.center, style: lubioText(11, color: k.textMuted, height: 1.4)),
      ],
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard({required this.entry});

  final JournalEntry entry;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final l = context.l10n;
    return BentoCard(
      onTap: () => showJournalEditor(context, entry: entry),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.edit_note_rounded, size: 18, color: k.textMuted),
              const SizedBox(width: 6),
              Text(hhmm(entry.at), style: lubioText(11, color: k.textMuted, tabular: true)),
            ],
          ),
          if (entry.tags.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [for (final t in entry.tags) Badge2(label: journalTagLabel(l, t), color: k.cobalt)],
            ),
          ],
          if (entry.note.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(entry.note, style: lubioText(13, color: k.text, height: 1.45)),
          ],
        ],
      ),
    );
  }
}

Future<void> showJournalEditor(BuildContext context, {JournalEntry? entry}) => showLubioSheet<void>(
  context,
  title: entry == null ? context.l10n.journalNewEntry : context.l10n.journalEditEntry,
  child: _Editor(entry: entry),
);

class _Editor extends StatefulWidget {
  const _Editor({this.entry});

  final JournalEntry? entry;

  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  late DateTime _day = widget.entry == null ? dateOnly(DateTime.now()) : parseDay(widget.entry!.day);
  late final Set<String> _tags = {...?widget.entry?.tags};
  late final _note = TextEditingController(text: widget.entry?.note ?? '');

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final s = AppScope.of(context);
    final now = DateTime.now();
    final old = widget.entry;
    await s.putJournalEntry(
      JournalEntry(
        id: old?.id ?? 'j${now.microsecondsSinceEpoch}',
        day: dayKey(_day),
        at: old?.at ?? DateTime(_day.year, _day.month, _day.day, now.hour, now.minute),
        tags: [for (final t in journalTags) if (_tags.contains(t)) t],
        note: _note.text.trim(),
        profile: old?.profile ?? s.profileId,
      ),
    );
    if (!mounted) return;
    Navigator.of(context).pop();
    showToast(context, context.l10n.journalSaved);
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final l = context.l10n;
    final label = lubioText(12, weight: FontWeight.w500, color: k.textSecondary);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l.journalDay, style: label),
        const SizedBox(height: 6),
        Material(
          color: k.inner,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: k.border)),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () async {
              final now = DateTime.now();
              final picked = await showDatePicker(
                context: context,
                initialDate: _day,
                firstDate: DateTime(now.year - 5),
                lastDate: now,
              );
              if (picked != null) setState(() => _day = picked);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Expanded(child: Text(longDate(_day), style: lubioText(14, weight: FontWeight.w500, color: k.text))),
                  Icon(Icons.event_outlined, size: 18, color: k.textSecondary),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(l.journalTags, style: label),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final t in journalTags)
              FilterChip(
                label: Text(journalTagLabel(l, t)),
                selected: _tags.contains(t),
                showCheckmark: false,
                selectedColor: k.accent.withValues(alpha: 0.3),
                side: BorderSide(color: _tags.contains(t) ? k.accentText : k.border),
                onSelected: (on) => setState(() => on ? _tags.add(t) : _tags.remove(t)),
              ),
          ],
        ),
        const SizedBox(height: 14),
        Text(l.journalNote, style: label),
        const SizedBox(height: 6),
        TextField(
          controller: _note,
          minLines: 3,
          maxLines: 6,
          textCapitalization: TextCapitalization.sentences,
          style: lubioText(14, color: k.text),
          decoration: InputDecoration(
            hintText: l.journalNoteHint,
            filled: true,
            fillColor: k.inner,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        const SizedBox(height: 16),
        LimeButton(label: l.save, expand: true, onTap: _save),
        if (widget.entry != null) ...[
          const SizedBox(height: 8),
          TextButton(
            onPressed: () async {
              final s = AppScope.of(context);
              await s.removeJournalEntry(widget.entry!.id);
              if (!context.mounted) return;
              Navigator.of(context).pop();
              showToast(context, l.journalDeleted);
            },
            style: TextButton.styleFrom(foregroundColor: k.mandarin),
            child: Text(l.delete),
          ),
        ],
      ],
    );
  }
}
