// SPDX-License-Identifier: GPL-3.0-or-later
//
// Building blocks of the mockup: bento cards, 3D pills, badges, slide-to-take,
// floating glass navigation bar and bottom sheets.

import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import '../core/model/treatment.dart';
import '../l10n/l10n.dart';

// -----------------------------------------------------------------------------
// Bento card

class BentoCard extends StatelessWidget {
  const BentoCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.glow,
    this.onTap,
  });

  final Widget child;
  final EdgeInsets padding;

  /// Accent colour of the gradient glow of the hero card (null = plain card).
  final Color? glow;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final radius = BorderRadius.circular(24);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      decoration: BoxDecoration(
        color: glow == null ? k.card : null,
        gradient: glow == null
            ? null
            : LinearGradient(
                // 165deg, accent fading out at 55 % (as in the mockup).
                begin: const Alignment(-0.27, -1),
                end: const Alignment(0.27, 1),
                stops: const [0, 0.55],
                colors: [glow!.withValues(alpha: k.dark ? 0.11 : 0.16), k.card],
              ),
        borderRadius: radius,
        border: Border.all(
          color: glow == null ? k.border : glow!.withValues(alpha: k.dark ? 0.28 : 0.45),
        ),
        boxShadow: glow == null
            ? null
            : [BoxShadow(color: glow!.withValues(alpha: 0.14), blurRadius: 32, offset: const Offset(0, 12), spreadRadius: -10)],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 3D pill

class PillDot extends StatelessWidget {
  const PillDot({super.key, required this.color, this.size = 16, this.capsule = false, this.opacity = 1});

  final PillColor color;
  final double size;

  /// Oval capsule (on-demand treatments) instead of a round tablet.
  final bool capsule;
  final double opacity;

  static (Color, Color) gradientOf(PillColor c) {
    switch (c.name) {
      case 'lime':
        return (const Color(0xFFE3FF9E), const Color(0xFFA8D63E));
      case 'cobalt':
        return (const Color(0xFF8CB5FF), const Color(0xFF3B73E0));
      case 'mandarin':
        return (const Color(0xFFFFB78E), const Color(0xFFE56B27));
      case 'white':
        return (const Color(0xFFFFFFFF), const Color(0xFFB8BDC9));
    }
    // Custom colour: lighter highlight, darker edge.
    final hsl = HSLColor.fromColor(Color(c.argb));
    return (
      hsl.withLightness((hsl.lightness + 0.18).clamp(0, 0.97)).toColor(),
      hsl.withLightness((hsl.lightness - 0.14).clamp(0.05, 1)).toColor(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final (light, deep) = gradientOf(color);
    return Opacity(
      opacity: opacity,
      child: Container(
        width: capsule ? size * 2 : size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size),
          gradient: RadialGradient(
            center: const Alignment(-0.4, -0.4),
            radius: 0.9,
            colors: [light, deep],
          ),
          boxShadow: [
            BoxShadow(color: deep.withValues(alpha: 0.35), blurRadius: size / 2, offset: Offset(0, size / 6)),
          ],
        ),
      ),
    );
  }
}

/// Pill in a recessed square, as in the hero card and the protocol list.
/// Dose taken outside the window: the pill with a warning ring, so that it
/// stays readable whatever the colour of the pill.
class LateDot extends StatelessWidget {
  const LateDot({super.key, required this.color, this.size = 16});

  final PillColor color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.all(size * 0.12),
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: context.tokens.mandarin, width: size * 0.14),
    ),
    child: PillDot(color: color, size: size * 0.62),
  );
}

/// Pause day of a pack: a neutral, flat dot.
class PauseDot extends StatelessWidget {
  const PauseDot({super.key, this.size = 14});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(shape: BoxShape.circle, color: context.tokens.textMuted.withValues(alpha: 0.35)),
  );
}

class PillTile extends StatelessWidget {
  const PillTile({super.key, required this.color, this.size = 56, this.capsule = false});

  final PillColor color;
  final double size;
  final bool capsule;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: k.inner,
        borderRadius: BorderRadius.circular(size * 0.3),
        border: Border.all(color: k.border),
      ),
      alignment: Alignment.center,
      child: PillDot(color: color, size: capsule ? size * 0.22 : size * 0.48, capsule: capsule),
    );
  }
}

// -----------------------------------------------------------------------------
// Badges

class Badge2 extends StatelessWidget {
  const Badge2({super.key, required this.label, required this.color, this.pulse = false, this.solid = false});

  final String label;
  final Color color;
  final bool pulse;

  /// Rounded-rectangle "tag" style (uppercase small labels) instead of a pill.
  final bool solid;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(horizontal: solid ? 8 : 10, vertical: solid ? 3 : 5),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.15),
      borderRadius: BorderRadius.circular(solid ? 6 : 99),
      border: solid ? null : Border.all(color: color.withValues(alpha: 0.25)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (pulse) ...[_PulseDot(color: color), const SizedBox(width: 6)],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: lubioText(solid ? 10 : 11, weight: solid ? FontWeight.w700 : FontWeight.w600, color: color, tabular: true),
          ),
        ),
      ],
    ),
  );
}

class _PulseDot extends StatefulWidget {
  const _PulseDot({required this.color});

  final Color color;

  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dot = Container(
      width: 6,
      height: 6,
      decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
    );
    if (MediaQuery.of(context).disableAnimations) return dot;
    return FadeTransition(opacity: Tween(begin: 1.0, end: 0.45).animate(_c), child: dot);
  }
}

/// Neutral chip ("Cycle J14 / 28", "Touchez un jour"…).
class SoftChip extends StatelessWidget {
  const SoftChip(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: k.chip, borderRadius: BorderRadius.circular(99)),
      child: Text(label, style: lubioText(11, weight: FontWeight.w500, color: k.textSecondary, tabular: true)),
    );
  }
}

// -----------------------------------------------------------------------------
// Slide to take

/// Drag the thumb to the end to confirm. Screen readers get a plain button.
class SlideToConfirm extends StatefulWidget {
  const SlideToConfirm({super.key, required this.label, required this.onConfirmed});

  final String label;
  final VoidCallback onConfirmed;

  @override
  State<SlideToConfirm> createState() => _SlideToConfirmState();
}

class _SlideToConfirmState extends State<SlideToConfirm> {
  static const _thumb = 46.0, _pad = 4.0, _height = 56.0;
  double _dx = 0;
  bool _dragging = false;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return LayoutBuilder(
      builder: (context, c) {
        final max = c.maxWidth - _thumb - _pad * 2;
        // Right to left: the thumb starts on the right and slides left.
        final sign = Directionality.of(context) == TextDirection.rtl ? -1 : 1;
        return Semantics(
          button: true,
          label: widget.label,
          onTap: widget.onConfirmed,
          excludeSemantics: true,
          child: Container(
            height: _height,
            decoration: BoxDecoration(
              color: k.chip,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: k.border),
            ),
            child: Stack(
              alignment: AlignmentDirectional.centerStart,
              children: [
                AnimatedContainer(
                  duration: _dragging ? Duration.zero : const Duration(milliseconds: 250),
                  width: _dx > 0 ? _dx + _thumb + _pad * 2 : 0,
                  decoration: BoxDecoration(
                    color: k.accent.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                Center(
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(start: 24),
                    child: Text(
                      widget.label,
                      style: lubioText(12, weight: FontWeight.w600, color: k.textSecondary, letterSpacing: 0.3),
                    ),
                  ),
                ),
                AnimatedPositionedDirectional(
                  duration: _dragging ? Duration.zero : const Duration(milliseconds: 250),
                  curve: Curves.easeOutCubic,
                  start: _pad + _dx,
                  top: _pad,
                  child: GestureDetector(
                    onHorizontalDragStart: (_) => setState(() => _dragging = true),
                    onHorizontalDragUpdate: (d) => setState(() => _dx = (_dx + sign * d.delta.dx).clamp(0, max)),
                    onHorizontalDragEnd: (_) {
                      final done = _dx >= max * 0.88;
                      setState(() {
                        _dragging = false;
                        _dx = 0;
                      });
                      if (done) widget.onConfirmed();
                    },
                    child: Container(
                      width: _thumb,
                      height: _thumb,
                      decoration: BoxDecoration(
                        color: k.accent,
                        borderRadius: BorderRadius.circular(13),
                        boxShadow: [BoxShadow(color: k.accent.withValues(alpha: 0.35), blurRadius: 14, offset: const Offset(0, 4))],
                      ),
                      child: const Icon(Icons.arrow_forward_rounded, color: LubioColors.ink, size: 22),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// -----------------------------------------------------------------------------
// Floating glass navigation

class GlassNavItem {
  const GlassNavItem(this.icon, this.label);

  final IconData icon;
  final String label;
}

class GlassNavBar extends StatelessWidget {
  const GlassNavBar({super.key, required this.items, required this.index, required this.onChanged});

  final List<GlassNavItem> items;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: Container(
          height: 66,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: k.card.withValues(alpha: 0.82),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: k.dark ? const Color(0x1AFFFFFF) : const Color(0x1A0D0E11)),
          ),
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: Semantics(
                    selected: i == index,
                    button: true,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => onChanged(i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        // Fills the bar: the whole height stays tappable.
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: i == index ? k.chip : Colors.transparent,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        // Very large fonts: the label shrinks to fit the bar.
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(items[i].icon, size: 20, color: i == index ? k.accentText : k.textMuted),
                            const SizedBox(height: 3),
                            Text(
                              items[i].label,
                              style: lubioText(11, weight: FontWeight.w500, color: i == index ? k.text : k.textMuted),
                            ),
                          ],
                        ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Sheets, buttons, toast

Future<T?> showLubioSheet<T>(BuildContext context, {required String title, String? subtitle, required Widget child}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
    builder: (context) {
      final k = context.tokens;
      return Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 28 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: lubioText(18, weight: FontWeight.w700, display: true, color: k.text)),
                      if (subtitle != null)
                        Text(subtitle, style: lubioText(12, color: k.textSecondary)),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: IconButton.styleFrom(backgroundColor: k.chip),
                  icon: Icon(Icons.close_rounded, size: 18, color: k.textSecondary),
                  tooltip: context.l10n.close,
                ),
              ],
            ),
            const SizedBox(height: 16),
            child,
          ],
        ),
      );
    },
  );
}

enum SheetButtonStyle { primary, warning, neutral }

class SheetButton extends StatelessWidget {
  const SheetButton({super.key, required this.label, required this.trailing, required this.onTap, this.style = SheetButtonStyle.neutral});

  final String label;
  final String trailing;
  final VoidCallback onTap;
  final SheetButtonStyle style;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final (bg, fg, border) = switch (style) {
      SheetButtonStyle.primary => (k.accent, LubioColors.ink, Colors.transparent),
      SheetButtonStyle.warning => (k.mandarin.withValues(alpha: 0.15), k.mandarin, k.mandarin.withValues(alpha: 0.3)),
      SheetButtonStyle.neutral => (k.chip, k.text, k.border),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: border)),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(child: Text(label, style: lubioText(14, weight: FontWeight.w600, color: fg))),
                Text(trailing, style: lubioText(14, weight: FontWeight.w600, color: fg)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Lime call-to-action ("+ Nouveau", "Ajouter au planning").
class LimeButton extends StatelessWidget {
  const LimeButton({super.key, required this.label, required this.onTap, this.expand = false});

  final String label;
  final VoidCallback? onTap;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final enabled = onTap != null;
    final button = Material(
      color: enabled ? k.accent : k.chip,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 14, vertical: expand ? 15 : 9),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: lubioText(expand ? 14 : 12, weight: FontWeight.w700, color: enabled ? LubioColors.ink : k.textMuted),
          ),
        ),
      ),
    );
    return expand ? button : MinTapTarget(label: label, onTap: onTap, child: button);
  }
}

/// Keeps a small button as drawn, but makes its touch area (and the one
/// TalkBack reports) at least 48 x 48 dp.
class MinTapTarget extends StatelessWidget {
  const MinTapTarget({
    super.key,
    required this.label,
    required this.onTap,
    required this.child,
    this.toggled,
  });

  final String label;
  final VoidCallback? onTap;
  final Widget child;
  final bool? toggled;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    toggled: toggled,
    label: label,
    onTap: onTap,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        child: Center(widthFactor: 1, heightFactor: 1, child: child),
      ),
    ),
  );
}

/// Small neutral button ("Annuler", "Exporter", "+ Prise").
class ChipButton extends StatelessWidget {
  const ChipButton({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return MinTapTarget(
      label: label,
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null ? 0.5 : 1,
        child: Material(
          color: k.dark ? const Color(0x1AFFFFFF) : const Color(0x140D0E11),
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Text(label, style: lubioText(12, weight: FontWeight.w600, color: k.text)),
            ),
          ),
        ),
      ),
    );
  }
}

void showToast(BuildContext context, String message, {String? actionLabel, VoidCallback? onAction}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        duration: Duration(milliseconds: onAction == null ? 2800 : 6000),
        action: onAction == null ? null : SnackBarAction(label: actionLabel ?? '', onPressed: onAction),
      ),
    );
}

/// Section header of each tab: small caps overline + title.
class TabHeader extends StatelessWidget {
  const TabHeader({super.key, required this.overline, required this.title, this.trailing});

  final String overline;
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(overline.toUpperCase(), style: lubioText(11, weight: FontWeight.w500, color: k.textSecondary, letterSpacing: 0.8)),
                Text(title, style: lubioText(22, weight: FontWeight.w700, display: true, color: k.text, letterSpacing: -0.3)),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Segmented choice

class SegmentOption<T> {
  const SegmentOption(this.value, this.label, {this.icon});

  final T value;
  final String label;
  final IconData? icon;
}

/// Segmented control whose segments are as wide as their label needs (a long
/// label such as "Système" never wraps), shrinking the text only as a last
/// resort on very narrow screens.
class SegmentedChoice<T> extends StatelessWidget {
  const SegmentedChoice({super.key, required this.choices, required this.selected, required this.onChanged});

  final List<SegmentOption<T>> choices;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: k.inner, borderRadius: BorderRadius.circular(16), border: Border.all(color: k.border)),
      child: Row(
        children: [
          for (final c in choices)
            Expanded(
              flex: c.label.length + (c.icon == null ? 0 : 3) + 4,
              child: Semantics(
                selected: c.value == selected,
                button: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(c.value),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    height: 40,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      color: c.value == selected ? k.accent : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (c.icon != null) ...[
                            Icon(c.icon, size: 16, color: c.value == selected ? LubioColors.ink : k.textSecondary),
                            const SizedBox(width: 6),
                          ],
                          Text(
                            c.label,
                            maxLines: 1,
                            style: lubioText(
                              13,
                              weight: c.value == selected ? FontWeight.w600 : FontWeight.w500,
                              color: c.value == selected ? LubioColors.ink : k.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Uppercase section title used in settings and sheets.
class Overline extends StatelessWidget {
  const Overline(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    style: lubioText(11, weight: FontWeight.w600, color: context.tokens.textSecondary, letterSpacing: 0.8),
  );
}
