// SPDX-License-Identifier: GPL-3.0-or-later
//
// Web app protected by a passkey or a passphrase: shown before any data,
// which stays encrypted until it is unlocked.

import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../core/storage/web_protection.dart';
import '../../l10n/l10n.dart';
import '../../shared/widgets.dart';

class WebUnlockScreen extends StatefulWidget {
  const WebUnlockScreen({super.key});

  @override
  State<WebUnlockScreen> createState() => _WebUnlockScreenState();
}

class _WebUnlockScreenState extends State<WebUnlockScreen> {
  final _phrase = TextEditingController();
  bool _busy = false;
  bool _failed = false;

  @override
  void dispose() {
    _phrase.dispose();
    super.dispose();
  }

  Future<void> _unlock(AppState s, {String? phrase}) async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    final ok = await s.unlockWebVault(passphrase: phrase);
    if (mounted) {
      setState(() {
        _busy = false;
        _failed = !ok;
      });
    }
  }

  Future<void> _lost(AppState s) async {
    final l = context.l10n;
    final k = context.tokens;
    final erase = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.webUnlockLost),
        content: Text(l.webUnlockLostText),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: k.mandarin),
            onPressed: () => Navigator.pop(c, true),
            child: Text(l.webUnlockErase),
          ),
        ],
      ),
    );
    if (erase == true) await s.resetWebVault();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    final l = context.l10n;
    final passkey = s.webProtection == WebProtection.passkey;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(passkey ? Icons.fingerprint_rounded : Icons.key_rounded, size: 48, color: k.accentText),
                  const SizedBox(height: 16),
                  Text(
                    l.webUnlockTitle,
                    textAlign: TextAlign.center,
                    style: lubioText(22, weight: FontWeight.w700, display: true, color: k.text),
                  ),
                  const SizedBox(height: 24),
                  if (!passkey) ...[
                    TextField(
                      controller: _phrase,
                      obscureText: true,
                      autofocus: true,
                      enabled: !_busy,
                      decoration: InputDecoration(labelText: l.webProtectionPassphrase),
                      onSubmitted: (v) => _unlock(s, phrase: v),
                    ),
                    const SizedBox(height: 16),
                  ],
                  LimeButton(
                    label: passkey ? l.webUnlockPasskey : l.webUnlockPassphrase,
                    expand: true,
                    onTap: _busy ? null : () => _unlock(s, phrase: passkey ? null : _phrase.text),
                  ),
                  if (_failed) ...[
                    const SizedBox(height: 12),
                    Text(
                      l.webUnlockFailed,
                      textAlign: TextAlign.center,
                      style: lubioText(13, color: k.mandarin),
                    ),
                  ],
                  const SizedBox(height: 24),
                  TextButton(onPressed: _busy ? null : () => _lost(s), child: Text(l.webUnlockLost)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
