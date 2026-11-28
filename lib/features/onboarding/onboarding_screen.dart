// SPDX-License-Identifier: GPL-3.0-or-later
//
// First-run tour: the user's own treatment, time and stock, reminders with
// their permissions, then appearance. Everything can be changed later.
// The tour only asks for facts (rhythm, day in the pack, stock); it never
// suggests a dose or a regimen.

import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../core/format/format.dart';
import '../../core/intake/intake_store.dart';
import '../../core/model/treatment.dart';
import '../../core/notifications/reminder_notifications.dart';
import '../../shared/widgets.dart';
import '../backup/backup_screens.dart';
import '../settings/permission_checklist.dart';
import '../settings/settings_screen.dart';
import '../../l10n/l10n.dart';
import '../../core/schedule/schedule.dart';
import '../../shared/pill_color_picker.dart';
import '../settings/launcher_icon_picker.dart';
import '../../core/platform/system_bridge.dart';

enum _Rhythm { c21, c24, continuous, other }

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _pages = 5;
  final _controller = PageController();
  final _name = TextEditingController();
  bool _nameSet = false;
  int _page = 0;

  _Rhythm _rhythm = _Rhythm.c21;
  int _active = 21, _pause = 7;
  int _dayInPack = 1;
  PillColor _color = PillColor.lime;
  TimeOfDay _time = const TimeOfDay(hour: 20, minute: 0);
  int? _stock;
  int _continuousPack = 28;
  int? _perBox;
  DateTime? _rxEnd;
  bool _reminders = ReminderNotifications.supported;

  int get _packLength => switch (_rhythm) {
    _Rhythm.c21 => 28,
    _Rhythm.c24 => 28,
    _Rhythm.continuous => _continuousPack,
    _Rhythm.other => _active + _pause,
  };

  (int, int) get _cycle => switch (_rhythm) {
    _Rhythm.c21 => (21, 7),
    _Rhythm.c24 => (24, 4),
    _Rhythm.continuous => (_continuousPack, 0),
    _Rhythm.other => (_active, _pause),
  };

  /// Pills left in the current pack, today's included (default stock).
  int get _defaultStock {
    final (active, _) = _cycle;
    return (active - (_dayInPack - 1)).clamp(0, 999);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_nameSet) {
      _name.text = context.l10n.defaultPillName;
      _nameSet = true;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _name.dispose();
    super.dispose();
  }

  void _go(int page) {
    FocusScope.of(context).unfocus();
    // An emptied name comes back as the default one.
    if (_name.text.trim().isEmpty) _name.text = context.l10n.defaultPillName;
    setState(() => _page = page);
    _controller.animateToPage(page, duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);
  }

  Future<void> _finish() async {
    final s = AppScope.of(context);
    final now = DateTime.now();
    final (active, pause) = _cycle;
    final name = _name.text.trim().isEmpty ? context.l10n.defaultPillName : _name.text.trim();
    await s.finishOnboarding(
      Treatment(
        id: mainTreatmentId,
        name: name,
        alias: 'Routine #01',
        kind: pause == 0 ? RhythmKind.daily : RhythmKind.cyclic,
        startDate: dayKey(DateTime(now.year, now.month, now.day - (_dayInPack - 1))),
        activeDays: active,
        pauseDays: pause,
        minutes: _time.hour * 60 + _time.minute,
        color: _color,
        stockCount: (_stock ?? _defaultStock).toDouble(),
        stockPerBox: _perBox ?? active,
        packSize: pause == 0 ? active : null,
        stockDate: dayKey(now),
        prescriptionEnd: _rxEnd == null ? null : dayKey(_rxEnd!),
      ),
      reminders: _reminders,
    );
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final pad = MediaQuery.of(context).padding;
    return Scaffold(
      body: Padding(
        padding: EdgeInsets.only(top: pad.top + 12, bottom: pad.bottom + 16),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                children: [
                  SizedBox(
                    width: 40,
                    child: _page == 0
                        ? null
                        : IconButton(
                            tooltip: context.l10n.back,
                            onPressed: () => _go(_page - 1),
                            icon: Icon(Icons.arrow_back_rounded, color: k.textSecondary),
                          ),
                  ),
                  Expanded(
                    child: Semantics(
                      label: context.l10n.stepOf(_page + 1, _pages),
                      excludeSemantics: true,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var i = 0; i < _pages; i++)
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 250),
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              width: i == _page ? 22 : 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: i <= _page ? k.accent : k.chip,
                                borderRadius: BorderRadius.circular(99),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 40),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _controller,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _welcome(context),
                  _treatment(context),
                  _timeAndStock(context),
                  _remindersPage(context),
                  _appearance(context),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: _page == 0
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        LimeButton(label: context.l10n.setupTreatment, expand: true, onTap: () => _go(1)),
                        const SizedBox(height: 6),
                        TextButton(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => const ImportBackupScreen()),
                          ),
                          child: Text(
                            context.l10n.haveBackup,
                            style: lubioText(13, weight: FontWeight.w600, color: k.accentText),
                          ),
                        ),
                        TextButton(
                          onPressed: () => AppScope.of(context).resetDemo(),
                          child: Text(context.l10n.exploreDemo, style: lubioText(13, weight: FontWeight.w500, color: k.textSecondary)),
                        ),
                      ],
                    )
                  : SizedBox(
                      width: double.infinity,
                      child: LimeButton(
                        label: _page == _pages - 1 ? context.l10n.start : context.l10n.continueLabel,
                        expand: true,
                        onTap: _page == _pages - 1 ? _finish : () => _go(_page + 1),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _scroll(List<Widget> children) => ListView(
    padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
    children: children,
  );

  Widget _title(BuildContext context, String overline, String title, [String? subtitle]) {
    final k = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Overline(overline),
          const SizedBox(height: 4),
          Text(title, style: lubioText(26, weight: FontWeight.w700, display: true, color: k.text, letterSpacing: -0.4, height: 1.15)),
          if (subtitle != null) ...[
            const SizedBox(height: 8),
            Text(subtitle, style: lubioText(13, color: k.textSecondary, height: 1.45)),
          ],
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Pages

  Widget _welcome(BuildContext context) {
    final k = context.tokens;
    Widget point(IconData icon, String title, String text) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: k.accent.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, size: 20, color: k.accentText),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: lubioText(14, weight: FontWeight.w600, color: k.text)),
                Text(text, style: lubioText(12, color: k.textSecondary, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
    return _scroll([
      const SizedBox(height: 12),
      Center(child: PillTile(color: _color, size: 88)),
      const SizedBox(height: 24),
      Center(child: Text('Lubio', style: lubioText(34, weight: FontWeight.w700, display: true, color: k.text, letterSpacing: -0.6))),
      Center(child: Text(context.l10n.tagline, style: lubioText(14, color: k.textSecondary))),
      const SizedBox(height: 28),
      point(Icons.notifications_active_outlined, context.l10n.welcomeReminderTitle, context.l10n.welcomeReminderText),
      point(Icons.grid_view_rounded, context.l10n.welcomeBlisterTitle, context.l10n.welcomeBlisterText),
      point(Icons.lock_outline_rounded, context.l10n.welcomePrivacyTitle, context.l10n.welcomePrivacyText),
      const SizedBox(height: 8),
      Text(
        context.l10n.welcomeDisclaimer,
        textAlign: TextAlign.center,
        style: lubioText(11, color: k.textMuted, height: 1.4),
      ),
    ]);
  }

  Widget _treatment(BuildContext context) {
    final k = context.tokens;
    final label = lubioText(12, weight: FontWeight.w500, color: k.textSecondary);
    return _scroll([
      _title(context, context.l10n.stepN(1), context.l10n.obTreatmentTitle, context.l10n.obTreatmentSubtitle),
      Text(context.l10n.name, style: label),
      const SizedBox(height: 6),
      TextField(controller: _name, style: lubioText(15, color: k.text), decoration: _inputDecoration(k)),
      const SizedBox(height: 18),
      Text(context.l10n.packRhythm, style: label),
      const SizedBox(height: 6),
      SegmentedChoice<_Rhythm>(
        choices: [
          const SegmentOption(_Rhythm.c21, '21 + 7'),
          const SegmentOption(_Rhythm.c24, '24 + 4'),
          SegmentOption(_Rhythm.continuous, context.l10n.continuous),
          SegmentOption(_Rhythm.other, context.l10n.other),
        ],
        selected: _rhythm,
        onChanged: (r) => setState(() {
          _rhythm = r;
          _dayInPack = _dayInPack.clamp(1, _packLength);
        }),
      ),
      const SizedBox(height: 6),
      Text(
        switch (_rhythm) {
          _Rhythm.c21 => context.l10n.rhythm21,
          _Rhythm.c24 => context.l10n.rhythm24,
          _Rhythm.continuous => context.l10n.rhythmContinuous,
          _Rhythm.other => context.l10n.rhythmOther(_active, _pause),
        },
        style: lubioText(11, color: k.textMuted),
      ),
      if (_rhythm == _Rhythm.continuous) ...[
        const SizedBox(height: 10),
        _StepperRow(
          label: context.l10n.tabletsPerPack,
          value: _continuousPack,
          min: 7,
          max: maxPackDays,
          onChanged: (v) => setState(() {
            _continuousPack = v;
            _dayInPack = _dayInPack.clamp(1, _packLength);
          }),
        ),
      ],
      if (_rhythm == _Rhythm.other) ...[
        const SizedBox(height: 10),
        _StepperRow(label: context.l10n.activeDays, value: _active, min: 1, max: 90, onChanged: (v) => setState(() => _active = v)),
        _StepperRow(label: context.l10n.pauseDays, value: _pause, min: 0, max: 30, onChanged: (v) => setState(() => _pause = v)),
      ],
      const SizedBox(height: 18),
      Text(context.l10n.whereAreYou, style: label),
      const SizedBox(height: 6),
      _StepperRow(
        label: context.l10n.dayOfPack,
        value: _dayInPack,
        min: 1,
        max: _packLength,
        suffix: '/ $_packLength',
        onChanged: (v) => setState(() => _dayInPack = v),
      ),
      Text(
        _dayInPack > _cycle.$1 ? context.l10n.todayIsBreak : context.l10n.day1Hint,
        style: lubioText(11, color: k.textMuted),
      ),
      const SizedBox(height: 18),
      Text(context.l10n.pillColor, style: label),
      const SizedBox(height: 8),
      PillColorPicker(value: _color, onChanged: (c) => setState(() => _color = c)),
    ]);
  }

  Widget _timeAndStock(BuildContext context) {
    final k = context.tokens;
    final label = lubioText(12, weight: FontWeight.w500, color: k.textSecondary);
    return _scroll([
      _title(context, context.l10n.stepN(2), context.l10n.obTimeTitle, context.l10n.obTimeSubtitle),
      Text(context.l10n.doseTime, style: label),
      const SizedBox(height: 6),
      _TapField(
        text: minutesLabel(_time.hour * 60 + _time.minute),
        big: true,
        onTap: () async {
          final picked = await showTimePicker(context: context, initialTime: _time);
          if (picked != null) setState(() => _time = picked);
        },
      ),
      const SizedBox(height: 18),
      Text(context.l10n.pillsLeft, style: label),
      const SizedBox(height: 6),
      _StepperRow(
        label: context.l10n.inStockLabel,
        value: _stock ?? _defaultStock,
        min: 0,
        max: 999,
        step: 1,
        bigStep: _cycle.$1,
        onChanged: (v) => setState(() => _stock = v),
      ),
      // Stock counts from the start of today: today's pill, not taken yet, is in it.
      if (_dayInPack <= _cycle.$1) Text(context.l10n.stockIncludesToday, style: lubioText(11, color: k.textMuted)),
      Text(context.l10n.boxButtonsHint, style: lubioText(11, color: k.textMuted)),
      const SizedBox(height: 12),
      _StepperRow(
        label: context.l10n.tabletsPerBox,
        value: _perBox ?? _cycle.$1,
        min: 1,
        max: 999,
        bigStep: _cycle.$1,
        onChanged: (v) => setState(() => _perBox = v),
      ),
      Text(context.l10n.obBoxHint, style: lubioText(11, color: k.textMuted)),
      const SizedBox(height: 18),
      Text(context.l10n.prescriptionEndOptional, style: label),
      const SizedBox(height: 6),
      _TapField(
        text: _rxEnd == null ? context.l10n.noDate : longDate(_rxEnd!),
        muted: _rxEnd == null,
        trailing: _rxEnd == null
            ? null
            : IconButton(
                tooltip: context.l10n.removeDate,
                onPressed: () => setState(() => _rxEnd = null),
                icon: Icon(Icons.close_rounded, size: 18, color: k.textSecondary),
              ),
        onTap: () async {
          final now = DateTime.now();
          final picked = await showDatePicker(
            context: context,
            firstDate: now,
            lastDate: DateTime(now.year + 3),
            initialDate: _rxEnd ?? DateTime(now.year, now.month + 3, now.day),
          );
          if (picked != null) setState(() => _rxEnd = picked);
        },
      ),
      Text(context.l10n.rxWarnHint, style: lubioText(11, color: k.textMuted)),
    ]);
  }

  Widget _remindersPage(BuildContext context) {
    final k = context.tokens;
    final supported = ReminderNotifications.supported;
    return _scroll([
      _title(
        context,
        context.l10n.stepN(3),
        context.l10n.reminders,
        supported
            ? context.l10n.obRemindersSubtitle(minutesLabel(_time.hour * 60 + _time.minute))
            : context.l10n.obRemindersWeb,
      ),
      BentoCard(
        child: SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(context.l10n.enableReminders),
          value: _reminders,
          onChanged: supported ? (v) => setState(() => _reminders = v) : null,
        ),
      ),
      if (_reminders && supported) ...[
        const SizedBox(height: 16),
        Text(context.l10n.whatAndroidAsks, style: lubioText(14, weight: FontWeight.w600, color: k.text)),
        const SizedBox(height: 10),
        const PermissionChecklist(),
      ],
    ]);
  }

  Widget _appearance(BuildContext context) {
    final s = AppScope.of(context);
    return _scroll([
      _title(context, context.l10n.stepN(4), context.l10n.appearance, context.l10n.obAppearanceSubtitle),
      SettingsSection(
        title: context.l10n.themeAndColour,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [ThemePicker(), SizedBox(height: 16), AccentPicker()],
        ),
      ),
      SettingsSection(
        title: context.l10n.stealthMode,
        child: SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(context.l10n.hideTreatmentName),
          subtitle: Text(context.l10n.stealthObSubtitle, style: lubioText(12, color: context.tokens.textSecondary)),
          value: s.stealth,
          onChanged: (_) => s.toggleStealth(),
        ),
      ),
      if (SystemBridge.canChangeLauncherIcon)
        SettingsSection(title: context.l10n.appIcon, child: const LauncherIconPicker()),
      SettingsSection(
        title: context.l10n.lock,
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(lockLabel(context.l10n, s.lockMode)),
          subtitle: Text(
            context.l10n.lockObSubtitle,
            style: lubioText(12, color: context.tokens.textSecondary),
          ),
          trailing: Icon(Icons.chevron_right_rounded, color: context.tokens.textMuted),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PrivacySettingsPage())),
        ),
      ),
    ]);
  }
}

InputDecoration _inputDecoration(LubioTokens k) => InputDecoration(
  filled: true,
  fillColor: k.inner,
  isDense: true,
  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: k.border)),
  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: k.accentText)),
);

class _TapField extends StatelessWidget {
  const _TapField({required this.text, required this.onTap, this.big = false, this.muted = false, this.trailing});

  final String text;
  final VoidCallback onTap;
  final bool big;
  final bool muted;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: k.inner,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: k.border)),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.fromLTRB(14, big ? 10 : 6, 6, big ? 10 : 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    text,
                    style: lubioText(big ? 26 : 15, weight: big ? FontWeight.w700 : FontWeight.w500, display: big, color: muted ? k.textMuted : k.text, tabular: true),
                  ),
                ),
                trailing ?? Padding(padding: const EdgeInsets.all(12), child: Icon(Icons.edit_outlined, size: 18, color: k.textSecondary)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "− value +" row, with optional "± box" buttons for a larger step.
class _StepperRow extends StatelessWidget {
  const _StepperRow({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.suffix,
    this.step = 1,
    this.bigStep,
  });

  final String label;
  final int value, min, max, step;
  final int? bigStep;
  final String? suffix;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    Widget btn(String text, int delta) {
      final next = (value + delta).clamp(min, max);
      return Padding(
        padding: const EdgeInsets.only(left: 2),
        child: ChipButton(label: text, onTap: next == value ? null : () => onChanged(next)),
      );
    }

    final labelText = Text(label, style: lubioText(13, color: k.textSecondary));
    final controls = <Widget>[
      if (bigStep != null) btn(context.l10n.minusBox, -bigStep!),
      btn('−', -step),
      Semantics(
        liveRegion: true,
        child: Container(
          constraints: const BoxConstraints(minWidth: 52),
          alignment: Alignment.center,
          child: Text(
            suffix == null ? '$value' : '$value $suffix',
            style: lubioText(16, weight: FontWeight.w700, color: k.text, tabular: true),
          ),
        ),
      ),
      btn('+', step),
      if (bigStep != null) btn(context.l10n.plusBox, bigStep!),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Container(
        padding: EdgeInsets.fromLTRB(14, bigStep == null ? 2 : 10, 2, 2),
        decoration: BoxDecoration(color: k.inner, borderRadius: BorderRadius.circular(14), border: Border.all(color: k.border)),
        // With the "± box" buttons, the label goes above them.
        child: bigStep == null
            ? Row(children: [Expanded(child: labelText), const SizedBox(width: 6), ...controls])
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  labelText,
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: controls),
                ],
              ),
      ),
    );
  }
}
