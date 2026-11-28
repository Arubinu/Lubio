// SPDX-License-Identifier: GPL-3.0-or-later
//
// Journal: what the user wants to remember about a day (symptoms, notes).
// Lubio only records it and shows it back; it never interprets it.

import 'profile.dart';

/// Tags offered by default. Stored by id so they can be translated.
const journalTags = [
  'headache',
  'nausea',
  'bleeding',
  'spotting',
  'pain',
  'fatigue',
  'mood',
  'sleep',
  'skin',
  'other',
];

class JournalEntry {
  const JournalEntry({
    required this.id,
    required this.day,
    required this.at,
    this.tags = const [],
    this.note = '',
    this.profile = defaultProfileId,
  });

  final String id;

  /// `yyyy-MM-dd`
  final String day;
  final DateTime at;
  final List<String> tags;
  final String note;

  /// Person the entry is about (see profile.dart).
  final String profile;

  JournalEntry copyWith({String? day, List<String>? tags, String? note}) => JournalEntry(
    id: id,
    day: day ?? this.day,
    at: at,
    tags: tags ?? this.tags,
    note: note ?? this.note,
    profile: profile,
  );

  JournalEntry withProfile(String id) =>
      JournalEntry(id: this.id, day: day, at: at, tags: tags, note: note, profile: id);

  Map<String, Object?> toJson() => {
    'id': id,
    'day': day,
    'at': at.toIso8601String(),
    'tags': tags,
    'note': note,
    if (profile != defaultProfileId) 'profile': profile,
  };

  factory JournalEntry.fromJson(Map<String, Object?> j) => JournalEntry(
    id: j['id']! as String,
    day: j['day']! as String,
    at: DateTime.parse(j['at']! as String),
    tags: [for (final t in (j['tags'] as List? ?? const [])) t as String],
    note: j['note'] as String? ?? '',
    profile: j['profile'] as String? ?? defaultProfileId,
  );
}
