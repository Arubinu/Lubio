// SPDX-License-Identifier: GPL-3.0-or-later
//
// Step-by-step checklist of what Android needs for reliable reminders.
// Each step says what the system screen will show and turns into a check
// mark once done (re-checked when the user comes back from the settings).

import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../core/notifications/reminder_notifications.dart';
import '../../core/platform/system_bridge.dart';
import '../../shared/widgets.dart';
import '../../l10n/l10n.dart';

/// Opens the checklist in a bottom sheet.
Future<void> showPermissionSheet(BuildContext context) => showLubioSheet<void>(
  context,
  title: context.l10n.permTitle,
  subtitle: context.l10n.permSubtitle,
  child: const PermissionChecklist(),
);

class PermissionChecklist extends StatefulWidget {
  const PermissionChecklist({super.key});

  @override
  State<PermissionChecklist> createState() => _PermissionChecklistState();
}

class _PermissionChecklistState extends State<PermissionChecklist> {
  /// The prompt was shown once and refused: Android will not show it again,
  /// the switch has to be turned on in the settings.
  bool _notifAsked = false;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    final p = s.permissions;

    if (!ReminderNotifications.supported) {
      return Text(
        context.l10n.permWeb,
        style: lubioText(13, color: k.textSecondary, height: 1.45),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Progress(done: p.done, total: 3),
        const SizedBox(height: 14),
        _Step(
          number: 1,
          done: p.notifications,
          title: context.l10n.permNotifTitle,
          help: _notifAsked && !p.notifications
              ? context.l10n.permNotifDenied
              : context.l10n.permNotifHelp,
          action: _notifAsked && !p.notifications ? context.l10n.permOpen : context.l10n.permAllow,
          onAction: () async {
            if (_notifAsked) {
              await SystemBridge.openNotificationSettings();
            } else {
              await ReminderNotifications.requestNotifications();
              setState(() => _notifAsked = true);
            }
            await s.checkPermissions();
          },
        ),
        _Step(
          number: 2,
          done: p.exactAlarms,
          title: context.l10n.permExactTitle,
          help: context.l10n.permExactHelp,
          action: context.l10n.permOpen,
          onAction: () async {
            await ReminderNotifications.requestExactAlarms();
            await s.checkPermissions();
          },
        ),
        _Step(
          number: 3,
          done: p.battery,
          optional: true,
          title: context.l10n.permBatteryTitle,
          help: context.l10n.permBatteryHelp,
          action: context.l10n.permOpen,
          onAction: () async {
            await SystemBridge.requestIgnoreBatteryOptimizations();
            await s.checkPermissions();
          },
        ),
        if (p.essentialOk)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              children: [
                Icon(Icons.verified_rounded, size: 18, color: k.accentText),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    p.battery ? context.l10n.permAllReady : context.l10n.permEssentialReady,
                    style: lubioText(12, weight: FontWeight.w600, color: k.text),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.done, required this.total});

  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Semantics(
      label: context.l10n.permProgress(done, total),
      excludeSemantics: true,
      child: Row(
        children: [
          for (var i = 0; i < total; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                height: 6,
                decoration: BoxDecoration(
                  color: i < done ? k.accent : k.chip,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
          ],
          const SizedBox(width: 10),
          Text('$done / $total', style: lubioText(12, weight: FontWeight.w600, color: k.textSecondary, tabular: true)),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.number,
    required this.done,
    required this.title,
    required this.help,
    required this.action,
    required this.onAction,
    this.optional = false,
  });

  final int number;
  final bool done;
  final String title;
  final String help;
  final String action;
  final VoidCallback onAction;
  final bool optional;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: done ? k.accent.withValues(alpha: k.dark ? 0.08 : 0.14) : k.inner,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: done ? k.accentText.withValues(alpha: 0.35) : k.border),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: done ? k.accent : Colors.transparent,
                border: Border.all(color: done ? k.accent : k.textMuted, width: 1.5),
              ),
              child: done
                  ? const Icon(Icons.check_rounded, size: 17, color: LubioColors.ink)
                  : Text('$number', style: lubioText(12, weight: FontWeight.w700, color: k.textSecondary)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(title, style: lubioText(13, weight: FontWeight.w600, color: k.text)),
                      if (optional) Badge2(label: context.l10n.permRecommended, color: k.textSecondary, solid: true),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    done ? context.l10n.permDone : help,
                    style: lubioText(11, color: k.textSecondary, height: 1.4),
                  ),
                ],
              ),
            ),
            if (!done) ...[
              const SizedBox(width: 8),
              LimeButton(label: action, onTap: onAction),
            ],
          ],
        ),
      ),
    );
  }
}
