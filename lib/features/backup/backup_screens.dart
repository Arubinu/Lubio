// SPDX-License-Identifier: GPL-3.0-or-later
//
// Export and import of the encrypted backup (see core/backup/backup.dart).

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../core/backup/backup.dart';
import '../../core/format/format.dart';
import '../../core/platform/system_bridge.dart';
import '../../shared/widgets.dart';
import '../settings/settings_screen.dart';
import '../../l10n/l10n.dart';
import '../../core/notifications/reminder_notifications.dart';
import '../settings/permission_checklist.dart';

// -----------------------------------------------------------------------------
// Export

class ExportBackupScreen extends StatefulWidget {
  const ExportBackupScreen({super.key});

  @override
  State<ExportBackupScreen> createState() => _ExportBackupScreenState();
}

class _ExportBackupScreenState extends State<ExportBackupScreen> {
  String _code = generateBackupCode();
  bool _own = false;
  bool _noted = false;
  bool _busy = false;

  /// Only this person (several people followed), null: everyone.
  String? _person;
  final _ownCtrl = TextEditingController();

  @override
  void dispose() {
    _ownCtrl.dispose();
    super.dispose();
  }

  String get _effectiveCode => _own ? _ownCtrl.text : _code;

  Future<void> _export() async {
    final s = AppScope.of(context);
    final title = context.l10n.saveBackupDialog;
    setState(() => _busy = true);
    try {
      final bytes = await s.exportBackup(_effectiveCode, profileId: _person);
      final uri = await FilePicker.saveFile(
        fileName: backupFileName(DateTime.now()),
        bytes: bytes,
        dialogTitle: title,
      );
      if (!mounted) return;
      if (uri != null) {
        Navigator.of(context).pop();
        showToast(context, context.l10n.backupSaved);
      }
    } on Exception {
      if (mounted) showToast(context, context.l10n.saveFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final body = lubioText(13, color: k.textSecondary, height: 1.45);
    final valid = isValidBackupCode(_effectiveCode);
    return SettingsPage(
      title: context.l10n.exportBackup,
      children: [
        const BackupDirection(export: true),
        const SizedBox(height: 14),
        Text(
          context.l10n.backupExportIntro,
          style: body,
        ),
        const SizedBox(height: 14),
        if (AppScope.of(context).multiProfile)
          SettingsSection(
            title: context.l10n.backupWhoTitle,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: Text(context.l10n.backupWhoAll),
                      selected: _person == null,
                      onSelected: (_) => setState(() => _person = null),
                    ),
                    for (final p in AppScope.of(context).profiles)
                      ChoiceChip(
                        label: Text(p.name),
                        selected: _person == p.id,
                        onSelected: (_) => setState(() => _person = p.id),
                      ),
                  ],
                ),
                if (_person != null) ...[
                  const SizedBox(height: 10),
                  Text(context.l10n.backupWhoHint, style: body),
                ],
              ],
            ),
          ),
        SettingsSection(
          title: context.l10n.backupCode,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!_own) ...[
                // One slot per group of 4: easier to copy by hand.
                Semantics(
                  label: _code.split('').join(' '),
                  excludeSemantics: true,
                  child: Row(
                    children: [
                      for (final (i, group) in _code.split('-').indexed) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(
                          child: Container(
                            height: 56,
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            decoration: BoxDecoration(
                              color: k.inner,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: k.border),
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                group,
                                maxLines: 1,
                                style: lubioText(20, weight: FontWeight.w700, color: k.text, tabular: true, letterSpacing: 1.5),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextButton.icon(
                        onPressed: () => setState(() {
                          _code = generateBackupCode();
                          _noted = false;
                        }),
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: Text(context.l10n.anotherCode),
                      ),
                    ),
                    Expanded(
                      child: TextButton.icon(
                        onPressed: () async {
                          await SystemBridge.copySecret(_code);
                          if (context.mounted) showToast(context, context.l10n.codeCopied);
                        },
                        icon: const Icon(Icons.copy_rounded, size: 18),
                        label: Text(context.l10n.copy),
                      ),
                    ),
                  ],
                ),
              ] else
                TextField(
                  controller: _ownCtrl,
                  autofocus: true,
                  onChanged: (_) => setState(() {}),
                  style: lubioText(16, color: k.text),
                  decoration: InputDecoration(
                    hintText: context.l10n.codeMinLength(minBackupCodeLength),
                    helperText: context.l10n.codeIgnored,
                    filled: true,
                    fillColor: k.inner,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => setState(() {
                    _own = !_own;
                    _noted = false;
                  }),
                  child: Text(_own ? context.l10n.useGeneratedCode : context.l10n.chooseOwnCode),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: k.mandarin.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: k.mandarin.withValues(alpha: 0.3)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.key_rounded, size: 18, color: k.mandarin),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        context.l10n.codeWarning,
                        style: lubioText(12, color: k.text, height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _noted,
                onChanged: (v) => setState(() => _noted = v ?? false),
                title: Text(context.l10n.codeNoted, style: lubioText(13, color: k.text)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        SizedBox(
          width: double.infinity,
          child: _busy
              ? const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()))
              : LimeButton(
                  label: context.l10n.createBackup,
                  expand: true,
                  onTap: valid && _noted ? _export : null,
                ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Import

class ImportBackupScreen extends StatefulWidget {
  const ImportBackupScreen({super.key, @visibleForTesting this.initialFile});

  /// (name, bytes) of an already chosen file, for tests.
  final (String, Uint8List)? initialFile;

  @override
  State<ImportBackupScreen> createState() => _ImportBackupScreenState();
}

class _ImportBackupScreenState extends State<ImportBackupScreen> {
  late String? _fileName = widget.initialFile?.$1;
  late Uint8List? _bytes = widget.initialFile?.$2;
  BackupContent? _content;
  String _error = '';
  bool _busy = false;
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final f = await FilePicker.pickFile(dialogTitle: context.l10n.pickBackupDialog);
    if (f == null) return;
    final bytes = await f.readAsBytes();
    setState(() {
      _fileName = f.name;
      _bytes = bytes;
      _content = null;
      _error = '';
    });
  }

  Future<void> _decrypt() async {
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      final c = await decryptBackup(_bytes!, _code.text);
      // Only a code that works is offered to the password manager.
      TextInput.finishAutofillContext();
      setState(() => _content = c);
    } on BackupException catch (e) {
      setState(() {
        _error = switch (e.error) {
          BackupError.wrongCode => context.l10n.errWrongCode,
          BackupError.notABackup => context.l10n.errNotBackup,
          BackupError.unsupportedVersion => context.l10n.errNewerVersion,
        };
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import() async {
    final s = AppScope.of(context);
    setState(() => _busy = true);
    await s.importBackup(_content!);
    if (!mounted) return;
    final nav = Navigator.of(context)..popUntil((r) => r.isFirst);
    showToast(context, context.l10n.backupImported);
    // Same as at the end of the first-run tour: if the imported reminders
    // cannot work yet, show what Android still has to allow.
    await s.checkPermissions();
    if (ReminderNotifications.supported && s.remindersEnabled && !s.permissions.essentialOk && nav.mounted) {
      await showPermissionSheet(nav.context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    final body = lubioText(13, color: k.textSecondary, height: 1.45);
    final c = _content;

    return SettingsPage(
      title: context.l10n.importBackup,
      children: [
        const BackupDirection(export: false),
        const SizedBox(height: 14),
        Text(context.l10n.importIntro, style: body),
        const SizedBox(height: 14),
        SettingsSection(
          title: context.l10n.stepFile,
          child: Row(
            children: [
              Icon(_fileName == null ? Icons.upload_file_rounded : Icons.description_outlined, color: k.textSecondary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _fileName ?? context.l10n.noFileChosen,
                  overflow: TextOverflow.ellipsis,
                  style: lubioText(13, color: _fileName == null ? k.textMuted : k.text),
                ),
              ),
              ChipButton(label: _fileName == null ? context.l10n.choose : context.l10n.change, onTap: _busy ? null : _pick),
            ],
          ),
        ),
        if (_bytes != null && c == null)
          SettingsSection(
            title: context.l10n.stepCode,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Marked as a password field so that password managers
                // (Bitwarden, 1Password, Google…) offer to fill the code.
                // Some only react to a username + password pair: an
                // invisible username field, in the app language, goes with it.
                AutofillGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _HiddenUsername(value: context.l10n.backupAutofillUsername),
                      TextField(
                        controller: _code,
                        autofocus: true,
                        onChanged: (_) => setState(() => _error = ''),
                        onSubmitted: (_) => _decrypt(),
                        autofillHints: const [AutofillHints.password],
                        keyboardType: TextInputType.visiblePassword,
                        textAlign: TextAlign.center,
                        autocorrect: false,
                        enableSuggestions: false,
                        style: lubioText(18, weight: FontWeight.w700, color: k.text, tabular: true, letterSpacing: 1.5),
                        decoration: InputDecoration(
                          hintText: 'XXXX-XXXX-XXXX-XXXX',
                          hintStyle: lubioText(18, color: k.textMuted, tabular: true, letterSpacing: 1.5),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
                          errorText: _error.isEmpty ? null : _error,
                          helperText: context.l10n.codeIgnored,
                          filled: true,
                          fillColor: k.inner,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _busy
                    ? const Center(child: CircularProgressIndicator())
                    : LimeButton(label: context.l10n.openBackup, expand: true, onTap: isValidBackupCode(_code.text) ? _decrypt : null),
              ],
            ),
          ),
        if (c != null)
          SettingsSection(
            title: context.l10n.stepContent,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Line(label: context.l10n.createdOn, value: context.l10n.dateAtTime(longDate(c.exportedAt), hhmm(c.exportedAt))),
                _Line(label: context.l10n.treatmentsCount, value: '${c.treatments.length}'),
                _Line(label: context.l10n.intakesCount, value: '${c.intakes.length}'),
                _Line(label: context.l10n.journalCount, value: '${c.journal.length}'),
                const SizedBox(height: 12),
                if (s.treatments.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      context.l10n.importReplaces,
                      style: lubioText(12, color: k.mandarin, height: 1.4),
                    ),
                  ),
                _busy
                    ? const Center(child: CircularProgressIndicator())
                    : LimeButton(
                        label: s.treatments.isEmpty ? context.l10n.import : context.l10n.replaceAndImport,
                        expand: true,
                        onTap: _import,
                      ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Username of the backup code for password managers. Present in the
/// autofill tree (1×1, non-empty, editable) but invisible and ignored by
/// screen readers; any value written into it is put back.
class _HiddenUsername extends StatefulWidget {
  const _HiddenUsername({required this.value});

  final String value;

  @override
  State<_HiddenUsername> createState() => _HiddenUsernameState();
}

class _HiddenUsernameState extends State<_HiddenUsername> {
  late final _ctrl = TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(_HiddenUsername old) {
    super.didUpdateWidget(old);
    if (_ctrl.text != widget.value) _ctrl.text = widget.value;
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Opacity(
      opacity: 0,
      child: SizedBox(
        width: 1,
        height: 1,
        child: TextField(
          controller: _ctrl,
          autofillHints: const [AutofillHints.username],
          enableInteractiveSelection: false,
          canRequestFocus: false,
          showCursor: false,
          style: const TextStyle(fontSize: 1),
          decoration: const InputDecoration.collapsed(hintText: null),
          onChanged: (_) {
            if (_ctrl.text != widget.value) _ctrl.text = widget.value;
          },
        ),
      ),
    ),
  );
}

class _Line extends StatelessWidget {
  const _Line({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: lubioText(13, color: k.textSecondary))),
          Text(value, style: lubioText(13, weight: FontWeight.w600, color: k.text, tabular: true)),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Direction of a backup, so that export and import are not confused

/// "This phone -> backup file" (export) or the reverse (import).
class BackupDirection extends StatelessWidget {
  const BackupDirection({super.key, required this.export, this.compact = false});

  final bool export;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    Widget end(IconData icon, String label) => Expanded(
      child: Column(
        children: [
          Icon(icon, size: compact ? 22 : 28, color: k.text),
          if (!compact) ...[
            const SizedBox(height: 4),
            Text(label, textAlign: TextAlign.center, style: lubioText(11, color: k.textSecondary)),
          ],
        ],
      ),
    );
    final phone = end(Icons.smartphone_rounded, context.l10n.thisPhone);
    final file = end(Icons.insert_drive_file_outlined, context.l10n.backupFile);
    return Semantics(
      label: export
          ? '${context.l10n.thisPhone} → ${context.l10n.backupFile}'
          : '${context.l10n.backupFile} → ${context.l10n.thisPhone}',
      excludeSemantics: true,
      child: Container(
        padding: EdgeInsets.symmetric(vertical: compact ? 8 : 12),
        decoration: BoxDecoration(
          color: k.inner,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: k.border),
        ),
        child: Row(
          children: [
            export ? phone : file,
            Icon(Icons.arrow_forward_rounded, color: k.accentText),
            export ? file : phone,
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Unreadable data

/// Shown instead of the app when the encrypted data cannot be read (the
/// device key was lost, e.g. after restoring the phone from a system backup).
class DataErrorScreen extends StatelessWidget {
  const DataErrorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Icon(Icons.lock_outline_rounded, size: 48, color: k.mandarin),
              const SizedBox(height: 16),
              Text(
                context.l10n.dataErrorTitle,
                textAlign: TextAlign.center,
                style: lubioText(22, weight: FontWeight.w700, display: true, color: k.text),
              ),
              const SizedBox(height: 10),
              Text(
                context.l10n.dataErrorText,
                textAlign: TextAlign.center,
                style: lubioText(13, color: k.textSecondary, height: 1.5),
              ),
              const Spacer(),
              LimeButton(
                label: context.l10n.importBackup,
                expand: true,
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ImportBackupScreen())),
              ),
              const SizedBox(height: 8),
              TextButton(onPressed: s.startOver, child: Text(context.l10n.eraseAndRestart)),
            ],
          ),
        ),
      ),
    );
  }
}
