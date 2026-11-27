// SPDX-License-Identifier: GPL-3.0-or-later
//
// Regularity detail: share of planned doses validated, offset of each dose
// from the planned time (with the user's window), and a day-by-day table.
// Facts only: no score judgement, no advice.

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../core/format/format.dart';
import '../../core/intake/intake_store.dart';
import '../../core/model/treatment.dart';
import '../../core/schedule/schedule.dart';
import '../../shared/widgets.dart';
import '../../l10n/l10n.dart';

class RegularityScreen extends StatefulWidget {
  const RegularityScreen({super.key, required this.treatmentId});

  final String treatmentId;

  @override
  State<RegularityScreen> createState() => _RegularityScreenState();
}

class _RegularityScreenState extends State<RegularityScreen> {
  int _days = 30;
  int? _selected;
  bool _showTable = false;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final k = context.tokens;
    final t = s.byId(widget.treatmentId);
    if (t == null) return const Scaffold();
    final points = s.historyOf(t, _days);
    final st = historyStats(points);
    final pct = decimal(st.ratio * 100);
    final sel = _selected != null && _selected! < points.length ? points[_selected!] : null;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: k.app,
        surfaceTintColor: Colors.transparent,
        title: Text(context.l10n.regularity, style: lubioText(18, weight: FontWeight.w700, display: true, color: k.text)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 32),
        children: [
          Text(s.displayName(t), style: lubioText(13, color: k.textSecondary)),
          const SizedBox(height: 10),
          SegmentedChoice<int>(
            choices: [SegmentOption(30, context.l10n.nDaysShort(30)), SegmentOption(90, context.l10n.nDaysShort(90))],
            selected: _days,
            onChanged: (d) => setState(() {
              _days = d;
              _selected = null;
            }),
          ),
          const SizedBox(height: 14),
          BentoCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.l10n.dosesConfirmed, style: lubioText(12, color: k.textSecondary)),
                Text('$pct %', style: lubioText(36, weight: FontWeight.w700, display: true, color: k.text, tabular: true, letterSpacing: -0.5)),
                Text(
                  st.planned == 0
                      ? context.l10n.noDosePlanned
                      : context.l10n.dosesOfPlanned(st.inWindow + st.outsideWindow, st.planned),
                  style: lubioText(12, color: k.textSecondary, height: 1.4),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(child: _Count(marker: _Marker.inWindow, value: st.inWindow, label: context.l10n.withinWindow)),
                    Expanded(child: _Count(marker: _Marker.outside, value: st.outsideWindow, label: context.l10n.legendOutside)),
                    Expanded(child: _Count(marker: _Marker.notTaken, value: st.notTaken, label: context.l10n.notTaken)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          BentoCard(
            padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(context.l10n.offsetTitle, style: lubioText(14, weight: FontWeight.w600, color: k.text)),
                Text(
                  context.l10n.offsetSubtitle(minutesLabel(t.minutes), durationLabel(Duration(minutes: t.toleranceMinutes))),
                  style: lubioText(11, color: k.textSecondary),
                ),
                const SizedBox(height: 12),
                _OffsetChart(
                  points: points,
                  tolerance: t.toleranceMinutes,
                  selected: _selected,
                  onSelect: (i) => setState(() => _selected = i == _selected ? null : i),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 14,
                  runSpacing: 6,
                  children: [
                    _LegendItem(marker: _Marker.inWindow, label: context.l10n.withinWindow),
                    _LegendItem(marker: _Marker.outside, label: context.l10n.legendOutside),
                    _LegendItem(marker: _Marker.notTaken, label: context.l10n.notTaken),
                  ],
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 200),
                  child: sel == null
                      ? Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text(context.l10n.tapPoint, style: lubioText(11, color: k.textMuted)),
                        )
                      : Padding(padding: const EdgeInsets.only(top: 12), child: _DoseDetail(p: sel, t: t)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          BentoCard(
            child: Column(
              children: [
                _StatRow(label: context.l10n.longestStreak, value: context.l10n.nDoses(st.longestStreak)),
                _StatRow(
                  label: context.l10n.medianOffset,
                  value: st.medianOffsetMinutes == null ? '—' : durationLabel(Duration(minutes: st.medianOffsetMinutes!)),
                ),
                _StatRow(
                  label: context.l10n.fromNotification,
                  value: '${st.fromNotification} / ${st.inWindow + st.outsideWindow}',
                  last: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          BentoCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                  title: Text(context.l10n.dayByDay, style: lubioText(14, weight: FontWeight.w600, color: k.text)),
                  trailing: Icon(_showTable ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: k.textSecondary),
                  onTap: () => setState(() => _showTable = !_showTable),
                ),
                if (_showTable)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Column(
                      children: [for (final p in points.reversed) _TableRow(p: p)],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            context.l10n.regularityDisclaimer,
            textAlign: TextAlign.center,
            style: lubioText(11, color: k.textMuted, height: 1.4),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Markers: shape + colour, so the status never relies on colour alone.

enum _Marker { inWindow, outside, notTaken }

_Marker? _markerOf(CellStatus s) => switch (s) {
  CellStatus.taken => _Marker.inWindow,
  CellStatus.late => _Marker.outside,
  CellStatus.missed => _Marker.notTaken,
  _ => null,
};

Color _markerColor(LubioTokens k, _Marker m) => switch (m) {
  _Marker.inWindow => k.accentText,
  _Marker.outside => k.mandarin,
  _Marker.notTaken => k.textMuted,
};

void _paintMarker(Canvas canvas, Offset c, _Marker m, Color color, {double r = 4.5}) {
  final fill = Paint()..color = color;
  switch (m) {
    case _Marker.inWindow:
      canvas.drawCircle(c, r, fill);
    case _Marker.outside:
      final path = Path()
        ..moveTo(c.dx, c.dy - r * 1.25)
        ..lineTo(c.dx + r * 1.25, c.dy)
        ..lineTo(c.dx, c.dy + r * 1.25)
        ..lineTo(c.dx - r * 1.25, c.dy)
        ..close();
      canvas.drawPath(path, fill);
    case _Marker.notTaken:
      final p = Paint()
        ..color = color
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(c.translate(-r * 0.8, -r * 0.8), c.translate(r * 0.8, r * 0.8), p);
      canvas.drawLine(c.translate(r * 0.8, -r * 0.8), c.translate(-r * 0.8, r * 0.8), p);
  }
}

class _MarkerIcon extends StatelessWidget {
  const _MarkerIcon(this.marker);

  final _Marker marker;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return CustomPaint(
      size: const Size(12, 12),
      painter: _MarkerPainter(marker, _markerColor(k, marker)),
    );
  }
}

class _MarkerPainter extends CustomPainter {
  _MarkerPainter(this.marker, this.color);

  final _Marker marker;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => _paintMarker(canvas, size.center(Offset.zero), marker, color);

  @override
  bool shouldRepaint(_MarkerPainter old) => old.marker != marker || old.color != color;
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.marker, required this.label});

  final _Marker marker;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      _MarkerIcon(marker),
      const SizedBox(width: 6),
      Text(label, style: lubioText(11, color: context.tokens.textSecondary)),
    ],
  );
}

class _Count extends StatelessWidget {
  const _Count({required this.marker, required this.value, required this.label});

  final _Marker marker;
  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _MarkerIcon(marker),
            const SizedBox(width: 6),
            Text('$value', style: lubioText(20, weight: FontWeight.w700, display: true, color: k.text, tabular: true)),
          ],
        ),
        Text(label, style: lubioText(11, color: k.textSecondary)),
      ],
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow({required this.label, required this.value, this.last = false});

  final String label;
  final String value;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(border: last ? null : Border(bottom: BorderSide(color: k.border))),
      child: Row(
        children: [
          Expanded(child: Text(label, style: lubioText(13, color: k.textSecondary))),
          Text(value, style: lubioText(13, weight: FontWeight.w600, color: k.text, tabular: true)),
        ],
      ),
    );
  }
}

String _offsetLabel(BuildContext context, int minutes) {
  if (minutes == 0) return context.l10n.reportOnTime;
  final sign = minutes > 0 ? '+' : '−';
  return '$sign${durationLabel(Duration(minutes: minutes.abs()))}';
}

class _DoseDetail extends StatelessWidget {
  const _DoseDetail({required this.p, required this.t});

  final DosePoint p;
  final Treatment t;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final m = _markerOf(p.status);
    final taken = p.offsetMinutes != null;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: k.inner, borderRadius: BorderRadius.circular(14), border: Border.all(color: k.border)),
      child: Row(
        children: [
          if (m != null) ...[_MarkerIcon(m), const SizedBox(width: 10)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(longDate(p.date), style: lubioText(13, weight: FontWeight.w600, color: k.text)),
                Text(
                  taken
                      ? context.l10n.takenAtOffset(hhmm(p.record!.takenAt), _offsetLabel(context, p.offsetMinutes!)) +
                            (p.record!.source == IntakeSource.notification ? context.l10n.fromNotificationSuffix : '')
                      : context.l10n.notTaken,
                  style: lubioText(12, color: k.textSecondary, tabular: true),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TableRow extends StatelessWidget {
  const _TableRow({required this.p});

  final DosePoint p;

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final m = _markerOf(p.status);
    final text = switch (p.status) {
      CellStatus.taken || CellStatus.late => '${hhmm(p.record!.takenAt)}  ${_offsetLabel(context, p.offsetMinutes!)}',
      CellStatus.today => context.l10n.statusToday,
      _ => context.l10n.statusMissed,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(width: 18, child: m == null ? null : _MarkerIcon(m)),
          const SizedBox(width: 8),
          Expanded(child: Text(longDate(p.date), style: lubioText(12, color: k.text))),
          Text(text, style: lubioText(12, color: k.textSecondary, tabular: true)),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Chart

class _OffsetChart extends StatelessWidget {
  const _OffsetChart({required this.points, required this.tolerance, required this.selected, required this.onSelect});

  final List<DosePoint> points;
  final int tolerance;
  final int? selected;
  final ValueChanged<int> onSelect;

  static const _height = 190.0;
  static const _axis = 40.0; // left labels
  static const _missRow = 22.0; // bottom row for "not taken"

  /// Y range in minutes (symmetric), whole hours, at least the window + 1 h.
  int get _range {
    var maxAbs = tolerance + 60;
    for (final p in points) {
      if (p.offsetMinutes != null) maxAbs = math.max(maxAbs, p.offsetMinutes!.abs());
    }
    return math.min(((maxAbs + 59) ~/ 60) * 60, 6 * 60);
  }

  @override
  Widget build(BuildContext context) {
    final k = context.tokens;
    final st = historyStats(points);
    return Semantics(
      label: context.l10n.chartSemantics(st.inWindow, st.outsideWindow, st.notTaken),
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, c) {
          final w = c.maxWidth;
          final range = _range;
          final plotW = w - _axis;
          double xOf(int i) => _axis + (points.length <= 1 ? plotW / 2 : 6 + (plotW - 12) * i / (points.length - 1));
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) {
              if (points.isEmpty) return;
              var best = 0;
              var bestDx = double.infinity;
              for (var i = 0; i < points.length; i++) {
                final dx = (xOf(i) - d.localPosition.dx).abs();
                if (dx < bestDx) {
                  bestDx = dx;
                  best = i;
                }
              }
              if (bestDx < 24) onSelect(best);
            },
            child: CustomPaint(
              size: Size(w, _height),
              painter: _ChartPainter(
                points: points,
                range: range,
                tolerance: tolerance,
                selected: selected,
                xOf: xOf,
                tokens: k,
                labelStyle: lubioText(10, color: k.textMuted, tabular: true),
                plannedLabel: context.l10n.chartPlanned,
                missLabel: context.l10n.statusMissed,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ChartPainter extends CustomPainter {
  _ChartPainter({
    required this.points,
    required this.range,
    required this.tolerance,
    required this.selected,
    required this.xOf,
    required this.tokens,
    required this.labelStyle,
    required this.plannedLabel,
    required this.missLabel,
  });

  final String plannedLabel;
  final String missLabel;

  final List<DosePoint> points;
  final int range;
  final int tolerance;
  final int? selected;
  final double Function(int) xOf;
  final LubioTokens tokens;
  final TextStyle labelStyle;

  @override
  void paint(Canvas canvas, Size size) {
    final k = tokens;
    final plotBottom = size.height - _OffsetChart._missRow - 8;
    const plotTop = 6.0;
    final left = _OffsetChart._axis;
    // Later = higher: positive offsets go up.
    double yOf(int minutes) {
      final m = minutes.clamp(-range, range);
      return plotTop + (plotBottom - plotTop) * (1 - (m + range) / (2 * range));
    }

    // Window band.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(left, yOf(tolerance), size.width, yOf(-tolerance)),
        const Radius.circular(6),
      ),
      Paint()..color = k.accent.withValues(alpha: k.dark ? 0.08 : 0.18),
    );

    // Grid + labels every hour (every 2 h on large ranges).
    final step = range > 3 * 60 ? 120 : 60;
    final grid = Paint()
      ..color = k.border
      ..strokeWidth = 1;
    for (var m = -range; m <= range; m += step) {
      final y = yOf(m);
      canvas.drawLine(Offset(left, y), Offset(size.width, y), m == 0 ? (Paint()..color = k.textMuted.withValues(alpha: 0.5)..strokeWidth = 1) : grid);
      final label = m == 0 ? plannedLabel : '${m > 0 ? '+' : '−'}${m.abs() ~/ 60} h';
      final tp = TextPainter(text: TextSpan(text: label, style: labelStyle), textDirection: TextDirection.ltr)..layout();
      tp.paint(canvas, Offset(left - tp.width - 6, y - tp.height / 2));
    }

    // "Not taken" row.
    final missY = size.height - _OffsetChart._missRow / 2;
    final tp = TextPainter(text: TextSpan(text: missLabel, style: labelStyle), textDirection: TextDirection.ltr)..layout();
    tp.paint(canvas, Offset(left - tp.width - 6, missY - tp.height / 2));

    // Selection guide.
    if (selected != null && selected! < points.length) {
      final x = xOf(selected!);
      canvas.drawLine(
        Offset(x, plotTop),
        Offset(x, size.height),
        Paint()
          ..color = k.text.withValues(alpha: 0.25)
          ..strokeWidth = 1,
      );
    }

    // Points: a 2 px surface ring keeps overlapping markers readable.
    for (var i = 0; i < points.length; i++) {
      final p = points[i];
      final m = _markerOf(p.status);
      if (m == null) continue; // today, still open
      final c = Offset(xOf(i), m == _Marker.notTaken ? missY : yOf(p.offsetMinutes!));
      final r = i == selected ? 6.0 : 4.5;
      if (m != _Marker.notTaken) {
        _paintMarker(canvas, c, m, k.card, r: r + 2);
      }
      _paintMarker(canvas, c, m, _markerColor(k, m), r: r);
    }
  }

  @override
  bool shouldRepaint(_ChartPainter old) =>
      old.points != points || old.selected != selected || old.range != range || old.tokens != tokens;
}
