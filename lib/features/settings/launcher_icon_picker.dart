// SPDX-License-Identifier: GPL-3.0-or-later
//
// Icon and name of the app on the home screen: Lubio, or a discreet one.

import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../core/platform/system_bridge.dart';
import '../../l10n/l10n.dart';
import '../../shared/widgets.dart';

const launcherIcons = ['lubio', 'agenda', 'notes', 'weather', 'calc'];

String launcherLabel(L10n l, String name) => switch (name) {
  'agenda' => l.launcherAgenda,
  'notes' => l.launcherNotes,
  'weather' => l.launcherWeather,
  'calc' => l.launcherCalc,
  _ => 'Lubio',
};

class LauncherIconPicker extends StatelessWidget {
  const LauncherIconPicker({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    final l = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (final name in launcherIcons)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: s.launcherIcon == name,
                  label: launcherLabel(l, name),
                  excludeSemantics: true,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: !SystemBridge.canChangeLauncherIcon || s.launcherIcon == name
                        ? null
                        : () async {
                            await s.setLauncherIcon(name);
                            if (context.mounted) showToast(context, l.appIconChanged(launcherLabel(l, name)));
                          },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: s.launcherIcon == name ? k.accentText : Colors.transparent,
                                width: 2,
                              ),
                            ),
                            child: Image.asset('assets/launcher/$name.png', width: 44, height: 44),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            launcherLabel(l, name),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: lubioText(10, color: s.launcherIcon == name ? k.text : k.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          SystemBridge.canChangeLauncherIcon ? l.appIconHint : l.appIconAndroidOnly,
          style: lubioText(11, color: k.textMuted, height: 1.4),
        ),
      ],
    );
  }
}
