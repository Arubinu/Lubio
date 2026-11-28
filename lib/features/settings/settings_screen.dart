// SPDX-License-Identifier: GPL-3.0-or-later
//
// Settings as a dashboard: each topic is a card that shows its current
// state at a glance (and the most common action, e.g. the reminders
// switch); the details open in a page of their own.

import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../app/version.dart';
import '../../core/format/format.dart';
import '../../core/lock/app_lock.dart';
import '../../core/notifications/reminder_notifications.dart';
import '../../core/platform/home_widget.dart';
import '../../core/platform/system_bridge.dart';
import '../../core/storage/web_protection.dart';
import '../../shared/widgets.dart';
import '../backup/backup_screens.dart';
import '../lock/lock_screen.dart';
import '../supply/supply_sheet.dart';
import 'permission_checklist.dart';
import '../../l10n/l10n.dart';
import 'launcher_icon_picker.dart';
import '../profiles/profiles.dart';
import '../../core/time/timezone_setup.dart';

String _themeLabel(L10n l, ThemeMode m) => switch (m) {
  ThemeMode.light => l.themeLight,
  ThemeMode.dark => l.themeDark,
  _ => l.themeSystem,
};

String lockLabel(L10n l, LockMode m) => switch (m) {
  LockMode.none => l.lockNone,
  LockMode.device => l.lockDevice,
  LockMode.pin => l.lockPin,
};

String accentLabel(L10n l, AccentChoice c) => switch (c) {
  AccentChoice.system => l.accentSystem,
  AccentChoice.lime => l.accentLime,
  AccentChoice.mint => l.accentMint,
  AccentChoice.lavender => l.accentLavender,
  AccentChoice.rose => l.accentRose,
  AccentChoice.amber => l.accentAmber,
};

// -----------------------------------------------------------------------------
// Hub

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    final supported = ReminderNotifications.supported;
    final needsPermissions = supported && s.remindersEnabled && !s.permissions.essentialOk;

    void open(Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

    return Scaffold(
      appBar: AppBar(
        backgroundColor: k.app,
        surfaceTintColor: Colors.transparent,
        title: Text(context.l10n.settings, style: lubioText(18, weight: FontWeight.w700, display: true, color: k.text)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 32),
        children: [
          if (needsPermissions) ...[
            _AttentionCard(
              text: context.l10n.hubPermissionMissing,
              action: context.l10n.hubFix,
              onTap: () => showPermissionSheet(context),
            ),
            const SizedBox(height: 12),
          ],

          // Reminders: the most used setting, full width with its switch.
          _HubCard(
            icon: Icons.notifications_active_outlined,
            color: k.accentText,
            title: context.l10n.reminders,
            summary: !supported
                ? context.l10n.remindersAndroidOnly
                : s.remindersEnabled
                ? context.l10n.remindersOnSummary(s.allScheduled.where((t) => t.reminders).length)
                : context.l10n.remindersOff,
            onTap: () => open(const RemindersSettingsPage()),
            trailing: Switch(
              value: s.remindersEnabled,
              onChanged: supported
                  ? (v) async {
                      await s.setRemindersEnabled(v);
                      if (v && !s.permissions.essentialOk && context.mounted) {
                        await showPermissionSheet(context);
                      }
                    }
                  : null,
            ),
            footer: supported && s.remindersEnabled ? _PermissionDots(p: s.permissions) : null,
          ),
          const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _HubCard(
                    compact: true,
                    iconWidget: _AppearancePreview(accent: s.accent.fill),
                    title: context.l10n.appearance,
                    summary: '${_themeLabel(context.l10n, s.themeMode)} • ${accentLabel(context.l10n, s.accentChoice)}',
                    onTap: () => open(const AppearanceSettingsPage()),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _HubCard(
                    compact: true,
                    icon: s.lockMode == LockMode.none ? Icons.lock_open_rounded : Icons.lock_rounded,
                    color: s.lockMode == LockMode.none ? k.textSecondary : k.cobalt,
                    title: context.l10n.privacy,
                    summary: '${lockLabel(context.l10n, s.lockMode)}${s.stealth ? context.l10n.discreetSuffix : ''}',
                    onTap: () => open(const PrivacySettingsPage()),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _HubCard(
                    compact: true,
                    icon: Icons.inventory_2_outlined,
                    color: s.supplyWarnings.isEmpty ? k.textSecondary : k.mandarin,
                    title: context.l10n.stockAndPrescription,
                    summary: !s.supplyAlerts
                        ? context.l10n.alertsOff
                        : s.supplyWarnings.isEmpty
                        ? context.l10n.alertsOn
                        : context.l10n.alertsCurrent(s.supplyWarnings.length),
                    onTap: () => open(const SupplySettingsPage()),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _HubCard(
                    compact: true,
                    icon: Icons.smartphone_rounded,
                    color: k.textSecondary,
                    title: context.l10n.data,
                    summary: context.l10n.dataSummary,
                    onTap: () => open(const DataSettingsPage()),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _HubCard(
            icon: Icons.people_outline_rounded,
            color: s.multiProfile ? k.cobalt : k.textSecondary,
            title: context.l10n.profilesTitle,
            summary: s.multiProfile ? s.profiles.map((p) => p.name).join(' • ') : context.l10n.profilesSummaryOne,
            onTap: () => open(const ProfilesPage()),
          ),
          const SizedBox(height: 12),
          _HubCard(
            icon: Icons.info_outline_rounded,
            color: k.textSecondary,
            title: context.l10n.about,
            summary: context.l10n.aboutSummary(appVersion),
            onTap: () => open(const AboutSettingsPage()),
          ),
          const SizedBox(height: 20),
          Text(
            context.l10n.disclaimer,
            textAlign: TextAlign.center,
            style: lubioText(12, color: k.textSecondary, height: 1.4),
          ),
        ],
      ),
    );
  }
}

class _HubCard extends StatelessWidget {
  const _HubCard({
    required this.title,
    required this.summary,
    required this.onTap,
    this.icon,
    this.iconWidget,
    this.color,
    this.trailing,
    this.footer,
    this.compact = false,
  });

  final String title;
  final String summary;
  final VoidCallback onTap;
  final IconData? icon;
  final Widget? iconWidget;
  final Color? color;
  final Widget? trailing;
  final Widget? footer;

  /// Half-width card: icon above the text.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final c = color ?? k.textSecondary;
    final badge = iconWidget ??
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: c.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(13)),
          child: Icon(icon, size: 21, color: c),
        );
    final texts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title, style: lubioText(15, weight: FontWeight.w600, color: k.text)),
        const SizedBox(height: 2),
        Text(summary, style: lubioText(12, color: k.textSecondary, height: 1.35)),
      ],
    );
    return Semantics(
      button: true,
      child: BentoCard(
        onTap: onTap,
        child: compact
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [badge, const Spacer(), Icon(Icons.chevron_right_rounded, color: k.textMuted)]),
                  const SizedBox(height: 14),
                  texts,
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      badge,
                      const SizedBox(width: 14),
                      Expanded(child: texts),
                      trailing ?? Icon(Icons.chevron_right_rounded, color: k.textMuted),
                    ],
                  ),
                  if (footer != null) ...[const SizedBox(height: 12), footer!],
                ],
              ),
      ),
    );
  }
}

class _AppearancePreview extends StatelessWidget {
  const _AppearancePreview({required this.accent});

  final Color accent;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(13),
    child: SizedBox(
      width: 40,
      height: 40,
      child: Stack(
        children: [
          Row(
            children: [
              Expanded(child: Container(color: const Color(0xFFF6F7F9))),
              Expanded(child: Container(color: const Color(0xFF16181D))),
            ],
          ),
          Center(
            child: Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(color: accent, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Three small steps under the reminders card: ✓ ✓ ○ + label.
class _PermissionDots extends StatelessWidget {
  const _PermissionDots({required this.p});

  final Permissions p;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final steps = [(context.l10n.stepNotifications, p.notifications), (context.l10n.stepExact, p.exactAlarms), (context.l10n.stepBattery, p.battery)];
    return Row(
      children: [
        for (final (label, ok) in steps) ...[
          Icon(ok ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, size: 15, color: ok ? k.accentText : k.mandarin),
          const SizedBox(width: 4),
          Flexible(
            child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: lubioText(11, color: k.textSecondary)),
          ),
          const SizedBox(width: 10),
        ],
      ],
    );
  }
}

class _AttentionCard extends StatelessWidget {
  const _AttentionCard({required this.text, required this.action, required this.onTap});

  final String text;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      decoration: BoxDecoration(
        color: k.mandarin.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: k.mandarin.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: k.mandarin),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: lubioText(12, color: k.text, height: 1.4))),
          const SizedBox(width: 8),
          LimeButton(label: action, onTap: onTap),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Pages

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: k.app,
        surfaceTintColor: Colors.transparent,
        title: Text(title, style: lubioText(18, weight: FontWeight.w700, display: true, color: k.text)),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(18, 4, 18, 32), children: children),
    );
  }
}

class RemindersSettingsPage extends StatelessWidget {
  const RemindersSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    final supported = ReminderNotifications.supported;
    final body = lubioText(13, color: k.textSecondary, height: 1.45);
    return SettingsPage(
      title: context.l10n.reminders,
      children: [
        SettingsSection(
          title: context.l10n.reminders,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!supported)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    context.l10n.webNoReminders,
                    style: body,
                  ),
                ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(context.l10n.enableReminders),
                subtitle: Text(
                  context.l10n.remindersExplain,
                  style: lubioText(12, color: k.textSecondary),
                ),
                value: s.remindersEnabled,
                onChanged: supported
                    ? (v) async {
                        await s.setRemindersEnabled(v);
                        if (v && !s.permissions.essentialOk && context.mounted) {
                          await showPermissionSheet(context);
                        }
                      }
                    : null,
              ),
              if (supported) ...[
                const SizedBox(height: 4),
                PermissionStatusTile(permissions: s.permissions),
              ],
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(context.l10n.yesterdayCheckTitle),
                subtitle: Text(
                  supported ? context.l10n.yesterdayCheckSubtitle(minutesLabel(9 * 60)) : context.l10n.yesterdayCheckSubtitleWeb,
                  style: lubioText(12, color: k.textSecondary),
                ),
                value: s.yesterdayCheck,
                onChanged: s.setYesterdayCheck,
              ),
            ],
          ),
        ),
        if (s.allScheduled.isNotEmpty)
          SettingsSection(
            title: context.l10n.remindersPerTreatment,
            child: Column(
              children: [
                // Everyone's: the reminders of every person stay on.
                for (final t in s.allScheduled)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(s.displayNameWithPerson(t)),
                    subtitle: Text(context.l10n.remindersAt(timesLabel(t)), style: lubioText(12, color: k.textSecondary, tabular: true)),
                    // Several times: they are edited in the protocol.
                    onTap: t.dosesPerDay > 1 ? null : () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: TimeOfDay(hour: t.minutes ~/ 60, minute: t.minutes % 60),
                      );
                      if (picked != null) await s.updateTreatment(t.copyWith(minutes: picked.hour * 60 + picked.minute));
                    },
                    trailing: Switch(
                      value: t.reminders,
                      onChanged: s.remindersEnabled ? (v) => s.setTreatmentReminders(t, v) : null,
                    ),
                  ),
              ],
            ),
          ),
        if (s.scheduled.isNotEmpty) const _ZoneSection(),
        if (SystemBridge.hasQuickTile)
          SettingsSection(
            title: context.l10n.quickTileTitle,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(context.l10n.quickTileHint, style: body),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () async {
                    // Android 13+ asks; older versions: by hand.
                    final asked = await SystemBridge.addQuickTile(context.l10n.notifActionTaken);
                    if (!asked && context.mounted) showToast(context, context.l10n.quickTileManual);
                  },
                  child: Text(context.l10n.quickTileAdd),
                ),
              ],
            ),
          ),
        if (SystemBridge.hasQuickTile)
          SettingsSection(
            title: context.l10n.homeWidgetTitle,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(context.l10n.homeWidgetHint, style: body),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () async {
                    final asked = await SystemBridge.addHomeWidget();
                    if (!asked && context.mounted) showToast(context, context.l10n.homeWidgetManual);
                  },
                  child: Text(context.l10n.homeWidgetAdd),
                ),
              ],
            ),
          ),
        SettingsSection(
          title: context.l10n.test,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                context.l10n.testExplain,
                style: body,
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: supported
                    ? () async {
                        if (!s.permissions.notifications) {
                          await showPermissionSheet(context);
                          return;
                        }
                        await ReminderNotifications.scheduleTest();
                        if (context.mounted) showToast(context, context.l10n.testScheduled);
                      }
                    : null,
                child: Text(context.l10n.runTest),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Travel option: phone time, or the time of a home time zone.
class _ZoneSection extends StatelessWidget {
  const _ZoneSection();

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    final l = context.l10n;
    final home = s.homeZone;
    final here = localZoneName;
    final shift = zoneShift(home);
    final sample = s.scheduled.first.minutes;
    final localSample = DateTime(2000, 1, 1, sample ~/ 60, sample % 60).add(shift);
    final small = lubioText(12, color: k.textSecondary, height: 1.4);
    return SettingsSection(
      title: l.zoneTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedChoice<bool>(
            choices: [SegmentOption(false, l.zoneLocal), SegmentOption(true, l.zoneHome)],
            selected: home != null,
            onChanged: (h) => s.setHomeZone(h ? here : null),
          ),
          const SizedBox(height: 10),
          Text(home == null ? l.zoneLocalExplain : l.zoneHomeExplain(zoneLabel(home)), style: small),
          if (home != null && shift != Duration.zero) ...[
            const SizedBox(height: 6),
            Text(
              l.zoneHereNow(minutesLabel(sample), zoneLabel(home), hhmm(localSample)),
              style: lubioText(12, weight: FontWeight.w600, color: k.text, tabular: true),
            ),
          ],
          if (home != null && home != here)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(onPressed: () => s.setHomeZone(here), child: Text(l.zoneUseCurrent(zoneLabel(here)))),
            ),
          const SizedBox(height: 6),
          Text(l.zoneAdvice, style: lubioText(11, color: k.textMuted, height: 1.4)),
        ],
      ),
    );
  }
}

class AppearanceSettingsPage extends StatelessWidget {
  const AppearanceSettingsPage({super.key});

  @override
  Widget build(BuildContext context) => SettingsPage(
    title: context.l10n.appearance,
    children: [
      SettingsSection(title: context.l10n.theme, child: const ThemePicker(showLabel: false)),
      SettingsSection(title: context.l10n.accentColor, child: const AccentPicker(showLabel: false)),
      SettingsSection(title: context.l10n.language, child: const LanguagePicker()),
    ],
  );
}

class PrivacySettingsPage extends StatelessWidget {
  const PrivacySettingsPage({super.key});

  Future<void> _choose(BuildContext context, AppState s, LockMode mode) async {
    if (mode == s.lockMode && mode != LockMode.pin) return;
    switch (mode) {
      case LockMode.none:
        await s.disableLock();
        if (context.mounted) showToast(context, context.l10n.lockDisabled);
      case LockMode.device:
        final ok = await s.enableDeviceLock();
        if (context.mounted) {
          showToast(context, ok ? context.l10n.lockDeviceOn : context.l10n.lockCheckCancelled);
        }
      case LockMode.pin:
        final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const PinSetupScreen()));
        if (ok == true && context.mounted) showToast(context, context.l10n.pinSaved);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    return SettingsPage(
      title: context.l10n.privacy,
      children: [
        if (s.webVault != null) const _WebProtectionSection(),
        SettingsSection(
          title: context.l10n.lockTitle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _LockOption(
                icon: Icons.lock_open_rounded,
                title: context.l10n.lockNone,
                subtitle: context.l10n.lockNoneSubtitle,
                selected: s.lockMode == LockMode.none,
                onTap: () => _choose(context, s, LockMode.none),
              ),
              _LockOption(
                icon: Icons.fingerprint_rounded,
                title: context.l10n.lockDevice,
                subtitle: s.deviceLockAvailable
                    ? context.l10n.lockDeviceSubtitle
                    : context.l10n.lockDeviceUnavailable,
                selected: s.lockMode == LockMode.device,
                onTap: s.deviceLockAvailable ? () => _choose(context, s, LockMode.device) : null,
              ),
              _LockOption(
                icon: Icons.pin_outlined,
                title: context.l10n.lockPin,
                subtitle: s.lockMode == LockMode.pin
                    ? context.l10n.lockPinChange
                    : context.l10n.lockPinSubtitle,
                selected: s.lockMode == LockMode.pin,
                onTap: () => _choose(context, s, LockMode.pin),
              ),
              if (s.lockMode != LockMode.none) ...[
                const SizedBox(height: 8),
                Text(context.l10n.lockWhenLeaving, style: lubioText(12, weight: FontWeight.w500, color: k.textSecondary)),
                const SizedBox(height: 8),
                SegmentedChoice<int>(
                  choices: [
                    SegmentOption(0, context.l10n.lockAtOnce),
                    SegmentOption(60, '1 min'),
                    SegmentOption(300, '5 min'),
                    SegmentOption(900, '15 min'),
                  ],
                  selected: lockDelays.contains(s.lockDelay) ? s.lockDelay : 0,
                  onChanged: s.setLockDelay,
                ),
                const SizedBox(height: 10),
                if (HomeWidget.supported)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(context.l10n.widgetAliasTitle),
                    subtitle: Text(
                      context.l10n.widgetAliasSubtitle,
                      style: lubioText(12, color: k.textSecondary),
                    ),
                    value: s.widgetAliasWhenLocked,
                    onChanged: s.setWidgetAliasWhenLocked,
                  ),
                Text(
                  context.l10n.lockNote,
                  style: lubioText(11, color: k.textMuted, height: 1.4),
                ),
              ],
            ],
          ),
        ),
        SettingsSection(
          title: context.l10n.appIcon,
          child: const LauncherIconPicker(),
        ),
        SettingsSection(
          title: context.l10n.stealthMode,
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(context.l10n.stealthTitle),
            subtitle: Text(
              context.l10n.stealthSubtitle,
              style: lubioText(12, color: k.textSecondary),
            ),
            value: s.stealth,
            onChanged: (_) => s.toggleStealth(),
          ),
        ),
      ],
    );
  }
}

/// Web app: what opens the key of the data in this browser. Every choice
/// stays offered; the passkey only when the browser can encrypt with it.
class _WebProtectionSection extends StatefulWidget {
  const _WebProtectionSection();

  @override
  State<_WebProtectionSection> createState() => _WebProtectionSectionState();
}

class _WebProtectionSectionState extends State<_WebProtectionSection> {
  bool? _passkey;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final s = context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
    s.webVault?.passkeySupported().then((v) {
      if (mounted) setState(() => _passkey = v);
    });
  }

  Future<void> _choose(AppState s, WebProtection mode) async {
    final l = context.l10n;
    // Choosing the passphrase again changes it.
    if (_busy || (mode == s.webProtection && mode != WebProtection.passphrase)) return;
    String? phrase;
    if (mode == WebProtection.passphrase) {
      phrase = await _askPassphrase(context);
      if (phrase == null) return;
    }
    setState(() => _busy = true);
    final ok = await s.setWebProtection(mode, passphrase: phrase);
    if (!mounted) return;
    setState(() => _busy = false);
    showToast(context, ok ? l.webProtectionChanged : l.webProtectionFailed);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    final l = context.l10n;
    final current = s.webProtection;
    return SettingsSection(
      title: l.webProtectionTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.webProtectionIntro, style: lubioText(12, color: k.textSecondary, height: 1.4)),
          const SizedBox(height: 10),
          _LockOption(
            icon: Icons.web_rounded,
            title: l.webProtectionDevice,
            subtitle: l.webProtectionDeviceText,
            selected: current == WebProtection.device,
            onTap: () => _choose(s, WebProtection.device),
          ),
          _LockOption(
            icon: Icons.fingerprint_rounded,
            title: l.webProtectionPasskey,
            subtitle: _passkey == false ? l.webProtectionPasskeyUnavailable : l.webProtectionPasskeyText,
            selected: current == WebProtection.passkey,
            onTap: _passkey == true ? () => _choose(s, WebProtection.passkey) : null,
          ),
          _LockOption(
            icon: Icons.key_rounded,
            title: l.webProtectionPassphrase,
            subtitle: l.webProtectionPassphraseText,
            selected: current == WebProtection.passphrase,
            onTap: () => _choose(s, WebProtection.passphrase),
          ),
          const SizedBox(height: 4),
          Text(l.webProtectionWarning, style: lubioText(11, color: k.textMuted, height: 1.4)),
        ],
      ),
    );
  }
}

/// New passphrase, typed twice. Null: cancelled.
Future<String?> _askPassphrase(BuildContext context) {
  final first = TextEditingController();
  final second = TextEditingController();
  String? error;
  return showDialog<String>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setState) {
        final l = c.l10n;
        void submit() {
          if (first.text.length < minPassphraseLength) {
            setState(() => error = l.webPassphraseTooShort(minPassphraseLength));
          } else if (first.text != second.text) {
            setState(() => error = l.webPassphraseMismatch);
          } else {
            Navigator.pop(c, first.text);
          }
        }

        return AlertDialog(
          title: Text(l.webProtectionPassphrase),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: first,
                obscureText: true,
                autofocus: true,
                decoration: InputDecoration(labelText: l.webPassphraseLabel(minPassphraseLength)),
              ),
              TextField(
                controller: second,
                obscureText: true,
                decoration: InputDecoration(labelText: l.webPassphraseConfirm, errorText: error),
                onSubmitted: (_) => submit(),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: Text(l.cancel)),
            TextButton(onPressed: submit, child: Text(l.save)),
          ],
        );
      },
    ),
  ).whenComplete(() {
    first.dispose();
    second.dispose();
  });
}

class _LockOption extends StatelessWidget {
  const _LockOption({required this.icon, required this.title, required this.subtitle, required this.selected, required this.onTap});

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final disabled = onTap == null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        selected: selected,
        child: Opacity(
          opacity: disabled ? 0.5 : 1,
          child: Material(
            color: selected ? k.accent.withValues(alpha: k.dark ? 0.1 : 0.18) : k.inner,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: selected ? k.accentText.withValues(alpha: 0.5) : k.border, width: selected ? 1.5 : 1),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Icon(icon, color: selected ? k.accentText : k.textSecondary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: lubioText(14, weight: FontWeight.w600, color: k.text)),
                          Text(subtitle, style: lubioText(11, color: k.textSecondary, height: 1.35)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      selected ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
                      color: selected ? k.accentText : k.textMuted,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Create (or change) the app code: type it, then type it again.
class PinSetupScreen extends StatefulWidget {
  const PinSetupScreen({super.key});

  @override
  State<PinSetupScreen> createState() => _PinSetupScreenState();
}

class _PinSetupScreenState extends State<PinSetupScreen> {
  int _length = 4;
  String? _first;
  String _error = '';

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    return Scaffold(
      appBar: AppBar(backgroundColor: k.app, surfaceTintColor: Colors.transparent),
      body: Padding(
        padding: EdgeInsets.fromLTRB(24, 0, 24, MediaQuery.of(context).padding.bottom + 24),
        child: Column(
          children: [
            Text(
              _first == null ? context.l10n.pinChoose : context.l10n.pinConfirm,
              style: lubioText(22, weight: FontWeight.w700, display: true, color: k.text),
            ),
            const SizedBox(height: 6),
            Text(
              _first == null ? context.l10n.pinChooseHint : context.l10n.pinConfirmHint,
              style: lubioText(13, color: k.textSecondary),
            ),
            if (_first == null) ...[
              const SizedBox(height: 16),
              SizedBox(
                width: 220,
                child: SegmentedChoice<int>(
                  choices: [SegmentOption(4, context.l10n.pinDigits(4)), SegmentOption(6, context.l10n.pinDigits(6))],
                  selected: _length,
                  onChanged: (v) => setState(() => _length = v),
                ),
              ),
            ],
            const Spacer(),
            PinPad(
              key: ValueKey('$_length-${_first == null}'),
              length: _length,
              error: _error,
              onCompleted: (pin) async {
                if (_first == null) {
                  setState(() {
                    _first = pin;
                    _error = '';
                  });
                  return true;
                }
                if (pin != _first) {
                  setState(() {
                    _first = null;
                    _error = context.l10n.pinMismatch;
                  });
                  return false;
                }
                await s.enablePinLock(pin);
                if (context.mounted) Navigator.of(context).pop(true);
                return true;
              },
            ),
            const SizedBox(height: 8),
            Text(
              context.l10n.pinForgetWarning,
              textAlign: TextAlign.center,
              style: lubioText(11, color: k.textMuted, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }
}

class SupplySettingsPage extends StatelessWidget {
  const SupplySettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    return SettingsPage(
      title: context.l10n.stockAndPrescription,
      children: [
        SettingsSection(
          title: context.l10n.alerts,
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(context.l10n.supplyAlertsTitle),
            subtitle: Text(
              context.l10n.supplyAlertsSubtitle,
              style: lubioText(12, color: k.textSecondary),
            ),
            value: s.supplyAlerts,
            onChanged: s.setSupplyAlerts,
          ),
        ),
        SettingsSection(
          title: context.l10n.remindersPerTreatment,
          child: Column(
            children: [
              for (final t in s.treatments)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(s.displayName(t)),
                  subtitle: Text(
                    '${context.l10n.inStock(s.stockOf(t))}${t.prescriptionEnd == null ? '' : context.l10n.prescriptionUntil(inlineDate(DateTime.parse(t.prescriptionEnd!)))}',
                    style: lubioText(12, color: s.stockLow(t) ? k.mandarin : k.textSecondary),
                  ),
                  trailing: Icon(Icons.chevron_right_rounded, color: k.textMuted),
                  onTap: () => showSupplySheet(context, t),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class DataSettingsPage extends StatelessWidget {
  const DataSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    final body = lubioText(13, color: k.textSecondary, height: 1.45);
    return SettingsPage(
      title: context.l10n.data,
      children: [
        SettingsSection(
          title: context.l10n.whereData,
          child: Text(
            context.l10n.whereDataText,
            style: body,
          ),
        ),
        SettingsSection(
          title: context.l10n.backup,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(context.l10n.backupExplain, style: body),
              const SizedBox(height: 12),
              _BackupCard(
                export: true,
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ExportBackupScreen())),
              ),
              const SizedBox(height: 10),
              _BackupCard(
                export: false,
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ImportBackupScreen())),
              ),
            ],
          ),
        ),
        SettingsSection(
          title: context.l10n.demoData,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(context.l10n.demoExplain, style: body),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () async {
                  if (s.treatments.isNotEmpty || s.intakes.isNotEmpty || s.journal.isNotEmpty) {
                    final choice = await showDialog<String>(
                      context: context,
                      builder: (c) => AlertDialog(
                        title: Text(context.l10n.demoConfirmTitle),
                        content: Text(context.l10n.demoConfirmText),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(c), child: Text(context.l10n.cancel)),
                          TextButton(onPressed: () => Navigator.pop(c, 'backup'), child: Text(context.l10n.backupFirst)),
                          TextButton(
                            style: TextButton.styleFrom(foregroundColor: k.mandarin),
                            onPressed: () => Navigator.pop(c, 'replace'),
                            child: Text(context.l10n.replace),
                          ),
                        ],
                      ),
                    );
                    if (!context.mounted || choice == null) return;
                    if (choice == 'backup') {
                      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ExportBackupScreen()));
                      return;
                    }
                  }
                  await s.resetDemo();
                  if (context.mounted) showToast(context, context.l10n.demoLoaded);
                },
                child: Text(context.l10n.loadDemo),
              ),
            ],
          ),
        ),
        SettingsSection(
          title: context.l10n.eraseAll,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(context.l10n.eraseExplain, style: body),
              const SizedBox(height: 12),
              OutlinedButton(
                style: OutlinedButton.styleFrom(foregroundColor: k.mandarin),
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (c) => AlertDialog(
                      title: Text(context.l10n.eraseConfirmTitle),
                      content: Text(context.l10n.eraseConfirmText),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(context.l10n.cancel)),
                        TextButton(onPressed: () => Navigator.pop(c, true), child: Text(context.l10n.eraseAll)),
                      ],
                    ),
                  );
                  if (ok != true || !context.mounted) return;
                  Navigator.of(context).popUntil((r) => r.isFirst);
                  await s.startOver();
                },
                child: Text(context.l10n.eraseAndRestart),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Export or import, with its direction drawn so the two are not confused.
class _BackupCard extends StatelessWidget {
  const _BackupCard({required this.export, required this.onTap});

  final bool export;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Material(
      color: export ? k.accent.withValues(alpha: 0.12) : k.chip,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: export ? k.accentText.withValues(alpha: 0.35) : k.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  SizedBox(width: 96, child: BackupDirection(export: export, compact: true)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      export ? context.l10n.exportBackup : context.l10n.importBackup,
                      style: lubioText(14, weight: FontWeight.w600, color: k.text),
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: k.textMuted),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                export ? context.l10n.exportDirection : context.l10n.importDirection,
                style: lubioText(12, color: k.textSecondary, height: 1.35),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AboutSettingsPage extends StatelessWidget {
  const AboutSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final body = lubioText(13, color: k.textSecondary, height: 1.5);
    return SettingsPage(
      title: context.l10n.about,
      children: [
        SettingsSection(
          title: context.l10n.aboutVersion(appVersion),
          child: Text(
            context.l10n.aboutText,
            style: body,
          ),
        ),
        SettingsSection(
          title: context.l10n.warning,
          child: Text(
            context.l10n.aboutDisclaimer,
            style: body,
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Building blocks shared with the first-run tour

class SettingsSection extends StatelessWidget {
  const SettingsSection({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: BentoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [Overline(title), const SizedBox(height: 10), child],
      ),
    ),
  );
}

/// "Autorisations 2 / 3" row: tapping it opens the checklist.
class PermissionStatusTile extends StatelessWidget {
  const PermissionStatusTile({super.key, required this.permissions});

  final Permissions permissions;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final ok = permissions.essentialOk;
    final color = ok ? k.accentText : k.mandarin;
    return Material(
      color: color.withValues(alpha: 0.1),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: color.withValues(alpha: 0.3))),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => showPermissionSheet(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Icon(ok ? Icons.verified_rounded : Icons.warning_amber_rounded, size: 20, color: color),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ok ? context.l10n.permissionsGranted : context.l10n.permissionsToGrant,
                      style: lubioText(13, weight: FontWeight.w600, color: k.text),
                    ),
                    Text(
                      context.l10n.permissionsSteps(permissions.done),
                      style: lubioText(11, color: k.textSecondary),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: k.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}

class ThemePicker extends StatelessWidget {
  const ThemePicker({super.key, this.showLabel = true});

  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showLabel) ...[
          Text(context.l10n.theme, style: lubioText(13, weight: FontWeight.w500, color: k.text)),
          const SizedBox(height: 8),
        ],
        SegmentedChoice<ThemeMode>(
          choices: [
            SegmentOption(ThemeMode.system, context.l10n.themeSystem, icon: Icons.brightness_auto_outlined),
            SegmentOption(ThemeMode.light, context.l10n.themeLight, icon: Icons.light_mode_outlined),
            SegmentOption(ThemeMode.dark, context.l10n.themeDark, icon: Icons.dark_mode_outlined),
          ],
          selected: s.themeMode,
          onChanged: s.setThemeMode,
        ),
        const SizedBox(height: 8),
        Text(
          context.l10n.themeHint,
          style: lubioText(11, color: k.textMuted),
        ),
      ],
    );
  }
}

class AccentPicker extends StatelessWidget {
  const AccentPicker({super.key, this.showLabel = true});

  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    final choices = [
      if (s.systemAccentAvailable) AccentChoice.system,
      for (final c in AccentChoice.values)
        if (c != AccentChoice.system) c,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showLabel) ...[
          Text(context.l10n.accentColor, style: lubioText(13, weight: FontWeight.w500, color: k.text)),
          const SizedBox(height: 10),
        ],
        Row(
          children: [
            for (final c in choices)
              Expanded(
                child: _Swatch(
                  color: (c == AccentChoice.system ? s.systemAccent! : c.preset!).fill,
                  label: accentLabel(context.l10n, c),
                  system: c == AccentChoice.system,
                  selected: s.accentChoice == c,
                  onTap: () => s.setAccent(c),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          s.systemAccentAvailable
              ? context.l10n.accentHintSystem
              : context.l10n.accentHint,
          style: lubioText(11, color: k.textMuted, height: 1.4),
        ),
      ],
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.color, required this.label, required this.selected, required this.onTap, this.system = false});

  final Color color;
  final String label;
  final bool selected;
  final bool system;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Semantics(
      button: true,
      selected: selected,
      label: context.l10n.accentSemantics(label),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: selected ? k.text : Colors.transparent, width: 2),
              ),
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                child: selected
                    ? const Icon(Icons.check_rounded, size: 18, color: LubioColors.ink)
                    : system
                    ? const Icon(Icons.wallpaper_rounded, size: 16, color: LubioColors.ink)
                    : null,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: lubioText(10, weight: selected ? FontWeight.w600 : FontWeight.w400, color: selected ? k.text : k.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class LanguagePicker extends StatelessWidget {
  const LanguagePicker({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    final l = context.l10n;
    final current = s.language == 'system'
        ? l.languageAuto(languageNames[s.locale.languageCode] ?? s.locale.languageCode)
        : languageNames[s.language] ?? s.language;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: k.inner,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: k.border)),
          child: ListTile(
            leading: Icon(Icons.translate_rounded, color: k.textSecondary),
            title: Text(current, style: lubioText(14, weight: FontWeight.w600, color: k.text)),
            trailing: Icon(Icons.expand_more_rounded, color: k.textSecondary),
            onTap: () => _choose(context, s),
          ),
        ),
        const SizedBox(height: 8),
        Text(l.languageHint, style: lubioText(11, color: k.textMuted, height: 1.4)),
        if (s.locale.languageCode != 'fr' && s.locale.languageCode != 'en') ...[
          const SizedBox(height: 4),
          Text(l.translationNote, style: lubioText(11, color: k.textMuted, height: 1.4)),
        ],
      ],
    );
  }

  Future<void> _choose(BuildContext context, AppState s) {
    final l = context.l10n;
    final system = resolveLocale('system').languageCode;
    final codes = [...translatedLanguages]..sort((a, b) => languageNames[a]!.compareTo(languageNames[b]!));
    // Each language is written in its own script.
    loadScriptFonts(null);
    return showLubioSheet<void>(
      context,
      title: l.language,
      child: RadioGroup<String>(
        groupValue: s.language,
        onChanged: (v) {
          if (v == null) return;
          Navigator.of(context).pop();
          s.setLanguage(v);
        },
        child: Column(
          children: [
            RadioListTile<String>(
              contentPadding: EdgeInsets.zero,
              value: 'system',
              title: Text(l.languageAuto(languageNames[system] ?? system)),
            ),
            for (final code in codes)
              RadioListTile<String>(contentPadding: EdgeInsets.zero, value: code, title: Text(languageNames[code]!)),
          ],
        ),
      ),
    );
  }
}
