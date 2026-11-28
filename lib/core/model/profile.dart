// SPDX-License-Identifier: GPL-3.0-or-later
//
// People followed in the app (a parent who also manages a child's
// treatment…). With one person, nothing about profiles is shown: the list
// stays empty until a second person is added.

/// Profile of the treatments and journal entries made before any profile
/// existed.
const defaultProfileId = 'me';

class Profile {
  const Profile({required this.id, required this.name});

  final String id;
  final String name;

  Profile copyWith({String? name}) => Profile(id: id, name: name ?? this.name);

  Map<String, Object?> toJson() => {'id': id, 'name': name};

  factory Profile.fromJson(Map<String, Object?> j) => Profile(id: j['id']! as String, name: j['name']! as String);
}

/// "Léa · Vitamin D" when several people are followed, else [text].
String withPerson(List<Profile> profiles, String profileId, String text) {
  if (profiles.length < 2) return text;
  for (final p in profiles) {
    if (p.id == profileId) return '${p.name} · $text';
  }
  return text;
}
