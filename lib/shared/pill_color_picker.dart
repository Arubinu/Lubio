// SPDX-License-Identifier: GPL-3.0-or-later
//
// Colour of a pill: the presets, or any colour chosen with three sliders.

import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import '../core/model/treatment.dart';
import '../l10n/l10n.dart';
import 'widgets.dart';

String pillColorLabel(L10n l, PillColor c) => switch (c.name) {
  'lime' => l.colorLime,
  'cobalt' => l.colorBlue,
  'mandarin' => l.colorOrange,
  'white' => l.colorWhite,
  _ => l.colorCustom,
};

class PillColorPicker extends StatelessWidget {
  const PillColorPicker({super.key, required this.value, required this.onChanged});

  final PillColor value;
  final ValueChanged<PillColor> onChanged;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final l = context.l10n;

    Widget ring({required bool selected, required String label, required VoidCallback onTap, required Widget child}) =>
        Semantics(
          selected: selected,
          button: true,
          label: label,
          excludeSemantics: true,
          child: GestureDetector(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: selected ? k.text : Colors.transparent, width: 2),
              ),
              child: child,
            ),
          ),
        );

    return Wrap(
      spacing: 10,
      runSpacing: 8,
      children: [
        for (final c in PillColor.presets)
          ring(
            selected: value == c,
            label: pillColorLabel(l, c),
            onTap: () => onChanged(c),
            child: PillDot(color: c, size: 28),
          ),
        ring(
          selected: value.isCustom,
          label: l.colorCustom,
          onTap: () async {
            final picked = await showCustomColorDialog(context, value);
            if (picked != null) onChanged(picked);
          },
          child: value.isCustom
              ? PillDot(color: value, size: 28)
              : Container(
                  width: 28,
                  height: 28,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: SweepGradient(
                      colors: [
                        Color(0xFFFF5F5F),
                        Color(0xFFFFD25F),
                        Color(0xFF7BE36B),
                        Color(0xFF5FD8FF),
                        Color(0xFF7A6BFF),
                        Color(0xFFFF6BD6),
                        Color(0xFFFF5F5F),
                      ],
                    ),
                  ),
                  child: const Icon(Icons.add_rounded, size: 18, color: LubioColors.ink),
                ),
        ),
      ],
    );
  }
}

/// Hue / saturation / lightness sliders with a live preview.
Future<PillColor?> showCustomColorDialog(BuildContext context, PillColor initial) {
  var hsl = HSLColor.fromColor(Color(initial.argb));
  if (!initial.isCustom) hsl = hsl.withSaturation(hsl.saturation.clamp(0.3, 1));
  return showDialog<PillColor>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final k = ctx.tokens;
        final l = ctx.l10n;
        final color = PillColor(hsl.toColor().toARGB32());
        Widget slider(String label, double value, double max, ValueChanged<double> onChanged, List<Color> track) =>
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: lubioText(12, color: k.textSecondary)),
                Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      height: 10,
                      margin: const EdgeInsets.symmetric(horizontal: 24),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(99),
                        gradient: LinearGradient(colors: track),
                      ),
                    ),
                    SliderTheme(
                      data: SliderTheme.of(ctx).copyWith(
                        trackHeight: 0,
                        activeTrackColor: Colors.transparent,
                        inactiveTrackColor: Colors.transparent,
                        thumbColor: k.text,
                        overlayColor: k.text.withValues(alpha: 0.1),
                      ),
                      child: Slider(value: value, max: max, label: label, onChanged: (v) => setState(() => onChanged(v))),
                    ),
                  ],
                ),
              ],
            );
        return AlertDialog(
          title: Text(l.colorCustom),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PillTile(color: color, size: 72),
              const SizedBox(height: 16),
              slider(l.colorHue, hsl.hue, 360, (v) => hsl = hsl.withHue(v), [
                for (var h = 0; h <= 360; h += 60) HSLColor.fromAHSL(1, h.toDouble(), hsl.saturation, hsl.lightness).toColor(),
              ]),
              slider(l.colorSaturation, hsl.saturation, 1, (v) => hsl = hsl.withSaturation(v), [
                hsl.withSaturation(0).toColor(),
                hsl.withSaturation(1).toColor(),
              ]),
              slider(l.colorLightness, hsl.lightness, 1, (v) => hsl = hsl.withLightness(v.clamp(0.15, 0.95)), [
                hsl.withLightness(0.15).toColor(),
                hsl.withLightness(0.55).toColor(),
                hsl.withLightness(0.95).toColor(),
              ]),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l.cancel)),
            TextButton(onPressed: () => Navigator.pop(ctx, color), child: Text(l.save)),
          ],
        );
      },
    ),
  );
}
