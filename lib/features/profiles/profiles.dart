// SPDX-License-Identifier: GPL-3.0-or-later
//
// People followed: a row of names above the tabs (only with two people or
// more) and the page that adds, renames and removes them.

import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../core/model/profile.dart';
import '../../l10n/l10n.dart';
import '../../shared/widgets.dart';
import '../settings/settings_screen.dart' show SettingsPage, SettingsSection;

/// One tap on a name shows that person. Nothing is drawn with one person.
class ProfileBar extends StatelessWidget {
  const ProfileBar({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    if (!s.multiProfile) return const SizedBox.shrink();
    final k = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final p in s.profiles)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: ChoiceChip(
                  label: Text(p.name),
                  selected: p.id == s.profileId,
                  showCheckmark: false,
                  avatar: CircleAvatar(
                    backgroundColor: p.id == s.profileId ? k.accentText : k.chip,
                    child: Text(
                      p.name.isEmpty ? '?' : p.name.characters.first.toUpperCase(),
                      style: lubioText(11, weight: FontWeight.w700, color: p.id == s.profileId ? k.app : k.textSecondary),
                    ),
                  ),
                  onSelected: (_) => s.setProfile(p.id),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

Future<String?> _askName(BuildContext context, {required String title, String initial = ''}) {
  final field = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: field,
        autofocus: true,
        maxLength: 30,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(labelText: c.l10n.profileNameLabel),
        onSubmitted: (v) => Navigator.pop(c, v.trim()),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: Text(c.l10n.cancel)),
        TextButton(onPressed: () => Navigator.pop(c, field.text.trim()), child: Text(c.l10n.save)),
      ],
    ),
  ).whenComplete(field.dispose);
}

class ProfilesPage extends StatelessWidget {
  const ProfilesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    final l = context.l10n;
    return SettingsPage(
      title: l.profilesTitle,
      children: [
        SettingsSection(
          title: l.profilesTitle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l.profilesExplain, style: lubioText(13, color: k.textSecondary, height: 1.45)),
              const SizedBox(height: 8),
              if (s.multiProfile)
                for (final p in s.profiles) _ProfileTile(p: p),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
                label: Text(l.profileAdd),
                onPressed: () async {
                  final name = await _askName(context, title: l.profileAdd);
                  if (name == null || name.isEmpty || !context.mounted) return;
                  await s.addProfile(name, meName: l.profileMe);
                  if (context.mounted) showToast(context, l.profileAdded(name, l.tabTreatments));
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ProfileTile extends StatelessWidget {
  const _ProfileTile({required this.p});

  final Profile p;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    final l = context.l10n;
    final count = s.allTreatments.where((t) => t.profile == p.id).length;
    Future<void> rename() async {
      final name = await _askName(context, title: l.profileRename, initial: p.name);
      if (name == null || name.isEmpty) return;
      await s.renameProfile(p, name);
    }

    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(p.name),
      subtitle: Text(l.profileTreatments(count), style: lubioText(12, color: k.textSecondary)),
      onTap: rename,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: l.profileRename,
            icon: Icon(Icons.edit_outlined, color: k.textSecondary),
            onPressed: rename,
          ),
          _deleteButton(context, s, k, l),
        ],
      ),
    );
  }

  Widget _deleteButton(BuildContext context, AppState s, LubioTokens k, L10n l) => IconButton(
        tooltip: l.delete,
        icon: Icon(Icons.delete_outline_rounded, color: k.mandarin),
        onPressed: () async {
          final ok = await showDialog<bool>(
            context: context,
            builder: (c) => AlertDialog(
              title: Text(l.profileDeleteConfirm(p.name)),
              content: Text(l.profileDeleteText),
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
          await s.removeProfile(p);
          if (context.mounted) showToast(context, l.profileDeleted(p.name));
        },
      );
}
