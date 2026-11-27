// SPDX-License-Identifier: GPL-3.0-or-later
//
// Lock screen shown above the whole app, and the PIN pad also used to
// create the code. It never shows anything about the treatments.

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../core/lock/app_lock.dart';
import '../../core/model/treatment.dart';
import '../../shared/widgets.dart';
import '../../l10n/l10n.dart';

class LockScreen extends StatefulWidget {
  const LockScreen({super.key});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  int _pinLength = 4;
  String _error = '';
  bool _forgot = false;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    final s = context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
    if (s.lockMode == LockMode.pin) {
      s.pinLength().then((l) {
        if (mounted && l != null) setState(() => _pinLength = l);
      });
    } else {
      // Ask right away: the system prompt is the whole point of this mode.
      WidgetsBinding.instance.addPostFrameCallback((_) => s.unlockWithDevice());
    }
    // Refreshes the countdown after too many wrong codes.
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && s.pinBlockedUntil != null) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    final pad = MediaQuery.of(context).padding;
    final blocked = s.pinBlockedUntil != null && DateTime.now().isBefore(s.pinBlockedUntil!);
    final wait = blocked ? s.pinBlockedUntil!.difference(DateTime.now()).inSeconds + 1 : 0;

    return Material(
      color: k.app,
      child: Padding(
        padding: EdgeInsets.fromLTRB(24, pad.top + 40, 24, pad.bottom + 24),
        child: _forgot
            ? _ForgotPanel(onBack: () => setState(() => _forgot = false))
            : Column(
                children: [
                  const PillTile(color: PillColor.lime, size: 72),
                  const SizedBox(height: 20),
                  Text(context.l10n.lockedTitle, style: lubioText(22, weight: FontWeight.w700, display: true, color: k.text)),
                  const SizedBox(height: 6),
                  Text(
                    s.lockMode == LockMode.pin ? context.l10n.lockedEnterCode : context.l10n.lockedUseDevice,
                    style: lubioText(13, color: k.textSecondary),
                  ),
                  const Spacer(),
                  if (s.lockMode == LockMode.pin) ...[
                    PinPad(
                      length: _pinLength,
                      enabled: !blocked,
                      error: blocked ? context.l10n.lockedTooMany(wait) : _error,
                      onCompleted: (pin) async {
                        final ok = await s.unlockWithPin(pin);
                        if (!ok && mounted) {
                          HapticFeedback.heavyImpact();
                          setState(() => _error = context.l10n.lockedWrongCode);
                        }
                        return ok;
                      },
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () => setState(() => _forgot = true),
                      child: Text(context.l10n.lockedForgot, style: lubioText(13, color: k.textSecondary)),
                    ),
                  ] else
                    SizedBox(
                      width: double.infinity,
                      child: LimeButton(label: context.l10n.unlock, expand: true, onTap: s.unlockWithDevice),
                    ),
                ],
              ),
      ),
    );
  }
}

class _ForgotPanel extends StatelessWidget {
  const _ForgotPanel({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(Icons.lock_reset_rounded, size: 48, color: k.mandarin),
        const SizedBox(height: 16),
        Text(context.l10n.forgotTitle, textAlign: TextAlign.center, style: lubioText(22, weight: FontWeight.w700, display: true, color: k.text)),
        const SizedBox(height: 10),
        Text(
          context.l10n.forgotText,
          textAlign: TextAlign.center,
          style: lubioText(13, color: k.textSecondary, height: 1.5),
        ),
        const Spacer(),
        SheetButton(
          label: context.l10n.eraseAndRestart,
          trailing: '×',
          style: SheetButtonStyle.warning,
          onTap: s.startOver,
        ),
        SheetButton(label: context.l10n.back, trailing: '‹', onTap: onBack),
      ],
    );
  }
}

/// Dots + numeric keypad. [onCompleted] returns true when the code is
/// accepted; otherwise the dots are cleared.
class PinPad extends StatefulWidget {
  const PinPad({super.key, required this.length, required this.onCompleted, this.error = '', this.enabled = true});

  final int length;
  final Future<bool> Function(String) onCompleted;
  final String error;
  final bool enabled;

  @override
  State<PinPad> createState() => _PinPadState();
}

class _PinPadState extends State<PinPad> {
  String _value = '';
  bool _busy = false;

  Future<void> _press(String d) async {
    if (_busy || !widget.enabled || _value.length >= widget.length) return;
    HapticFeedback.selectionClick();
    setState(() => _value += d);
    if (_value.length == widget.length) {
      _busy = true;
      final ok = await widget.onCompleted(_value);
      _busy = false;
      if (mounted && !ok) setState(() => _value = '');
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    Widget key(String label, {VoidCallback? onTap, IconData? icon, String? semantics}) => Expanded(
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Semantics(
          button: true,
          label: semantics ?? label,
          excludeSemantics: true,
          child: Material(
            color: onTap == null ? Colors.transparent : k.card,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: onTap == null ? Colors.transparent : k.border)),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: widget.enabled ? onTap : null,
              child: SizedBox(
                height: 60,
                child: Center(
                  child: icon != null
                      ? Icon(icon, color: k.textSecondary)
                      : Text(label, style: lubioText(24, weight: FontWeight.w600, display: true, color: widget.enabled ? k.text : k.textMuted)),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    Widget digit(String d) => key(d, onTap: () => _press(d));

    return Column(
      children: [
        Semantics(
          label: context.l10n.pinDigitsProgress(_value.length, widget.length),
          liveRegion: true,
          excludeSemantics: true,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < widget.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < _value.length ? k.accent : Colors.transparent,
                    border: Border.all(color: i < _value.length ? k.accent : k.textMuted, width: 1.5),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(
          height: 34,
          child: Center(
            child: Text(widget.error, style: lubioText(12, weight: FontWeight.w500, color: k.mandarin)),
          ),
        ),
        for (final row in const [['1', '2', '3'], ['4', '5', '6'], ['7', '8', '9']])
          Row(children: [for (final d in row) digit(d)]),
        Row(
          children: [
            key(''),
            digit('0'),
            key(
              '',
              icon: Icons.backspace_outlined,
              semantics: context.l10n.erase,
              onTap: () {
                if (_value.isNotEmpty) setState(() => _value = _value.substring(0, _value.length - 1));
              },
            ),
          ],
        ),
      ],
    );
  }
}
