import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../logic/day_utils.dart';
import '../../logic/stats.dart';
import '../../theme.dart';

/// Zeichnet ein kleines Spritz-Glas mit Füllstand [fill] in [rect].
void paintMiniGlass(Canvas canvas, Rect rect, double fill,
    {Color outline = const Color(0xFF7A3B1E), Color? liquid, double alpha = 1}) {
  final w = rect.width, h = rect.height;
  final bowlH = h * 0.62;
  final bowl = Path()
    ..moveTo(rect.left + w * 0.08, rect.top)
    ..lineTo(rect.right - w * 0.08, rect.top)
    ..cubicTo(rect.right - w * 0.08, rect.top + bowlH * 0.75, rect.left + w * 0.72,
        rect.top + bowlH, rect.left + w / 2, rect.top + bowlH)
    ..cubicTo(rect.left + w * 0.28, rect.top + bowlH, rect.left + w * 0.08,
        rect.top + bowlH * 0.75, rect.left + w * 0.08, rect.top)
    ..close();
  canvas.drawPath(
      bowl, Paint()..color = Colors.white.withValues(alpha: 0.55 * alpha));
  if (fill > 0) {
    canvas.save();
    canvas.clipPath(bowl);
    final top = rect.top + bowlH * (1 - fill.clamp(0, 1) * 0.85);
    canvas.drawRect(Rect.fromLTRB(rect.left, top, rect.right, rect.top + bowlH),
        Paint()..color = (liquid ?? SpritzColors.orange).withValues(alpha: alpha));
    canvas.restore();
  }
  final stroke = Paint()
    ..color = outline.withValues(alpha: alpha)
    ..style = PaintingStyle.stroke
    ..strokeWidth = math.max(1, w * 0.07)
    ..strokeCap = StrokeCap.round;
  canvas.drawPath(bowl, stroke);
  final cx = rect.left + w / 2;
  canvas.drawLine(Offset(cx, rect.top + bowlH), Offset(cx, rect.bottom - h * 0.06),
      stroke);
  canvas.drawLine(Offset(rect.left + w * 0.25, rect.bottom - h * 0.04),
      Offset(rect.right - w * 0.25, rect.bottom - h * 0.04), stroke);
}

/// Balkendiagramm aus gestapelten Gläsern.
class GlassChart extends StatefulWidget {
  const GlassChart({
    super.key,
    required this.buckets,
    required this.labelFor,
    required this.describe,
    this.height = 230,
  });

  final List<Bucket> buckets;
  final String Function(Bucket b, int index) labelFor;
  final String Function(Bucket b) describe;
  final double height;

  @override
  State<GlassChart> createState() => _GlassChartState();
}

class _GlassChartState extends State<GlassChart> {
  int? _selected;
  final _scroll = ScrollController();

  static const _maxIcons = 9;

  @override
  void didUpdateWidget(GlassChart old) {
    super.didUpdateWidget(old);
    if (old.buckets.length != widget.buckets.length ||
        old.buckets.firstOrNull?.start != widget.buckets.firstOrNull?.start) {
      _selected = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.jumpTo(_scroll.position.maxScrollExtent);
        }
      });
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final maxCount = widget.buckets.fold<int>(0, (m, b) => math.max(m, b.count));
    final perIcon = math.max(1, (maxCount / _maxIcons).ceil());
    final sel = _selected != null && _selected! < widget.buckets.length
        ? widget.buckets[_selected!]
        : null;

    return LayoutBuilder(builder: (context, c) {
      final n = widget.buckets.length;
      final barW = math.max(26.0, math.min(48.0, c.maxWidth / math.max(1, n)));
      final width = math.max(c.maxWidth, barW * n);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 22,
            child: Row(children: [
              Expanded(
                child: Text(
                  sel == null
                      ? 'Tippe auf einen Balken für Details'
                      : '${widget.describe(sel)}: ${sel.count} Spritz',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: sel == null ? cs.onSurfaceVariant : cs.primary,
                      fontWeight: sel == null ? null : FontWeight.w700),
                ),
              ),
              Text(perIcon == 1 ? '1 Glas = 1 Spritz' : '1 Glas = $perIcon Spritz',
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: cs.onSurfaceVariant)),
            ]),
          ),
          SizedBox(
            height: widget.height,
            child: SingleChildScrollView(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              child: GestureDetector(
                onTapDown: (d) {
                  final i = (d.localPosition.dx / barW).floor();
                  setState(() => _selected = i == _selected ? null : i);
                },
                child: CustomPaint(
                  size: Size(width, widget.height),
                  painter: _GlassBarsPainter(
                    buckets: widget.buckets,
                    perIcon: perIcon,
                    barW: barW,
                    selected: _selected,
                    labels: [
                      for (var i = 0; i < n; i++)
                        widget.labelFor(widget.buckets[i], i)
                    ],
                    textColor: cs.onSurfaceVariant,
                    highlight: cs.primary,
                    grid: cs.outlineVariant.withValues(alpha: 0.5),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    });
  }
}

class _GlassBarsPainter extends CustomPainter {
  _GlassBarsPainter({
    required this.buckets,
    required this.perIcon,
    required this.barW,
    required this.selected,
    required this.labels,
    required this.textColor,
    required this.highlight,
    required this.grid,
  });

  final List<Bucket> buckets;
  final int perIcon;
  final double barW;
  final int? selected;
  final List<String> labels;
  final Color textColor;
  final Color highlight;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    const labelH = 20.0, countH = 16.0;
    final chartBottom = size.height - labelH;
    final chartTop = countH;
    final iconW = math.min(barW * 0.62, 22.0);
    final iconH = math.min((chartBottom - chartTop) / 9.5, iconW * 1.35);

    canvas.drawLine(Offset(0, chartBottom), Offset(size.width, chartBottom),
        Paint()
          ..color = grid
          ..strokeWidth = 1);

    // Beschriftungen nur so dicht setzen, dass sie sich nicht überlappen.
    var maxLabelW = 0.0;
    for (final l in labels) {
      final tp = TextPainter(
          text: TextSpan(text: l, style: const TextStyle(fontSize: 10)),
          textDirection: TextDirection.ltr)
        ..layout();
      maxLabelW = math.max(maxLabelW, tp.width);
    }
    final labelEvery = math.max(1, ((maxLabelW + 6) / barW).ceil());
    for (var i = 0; i < buckets.length; i++) {
      final b = buckets[i];
      final x = i * barW + (barW - iconW) / 2;
      final isSel = i == selected;
      if (isSel) {
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromLTWH(i * barW + 2, 0, barW - 4, chartBottom),
                const Radius.circular(8)),
            Paint()..color = highlight.withValues(alpha: 0.1));
      }
      final full = b.count ~/ perIcon;
      final rest = (b.count % perIcon) / perIcon;
      var y = chartBottom - iconH - 2;
      for (var k = 0; k < full; k++) {
        paintMiniGlass(canvas, Rect.fromLTWH(x, y, iconW, iconH), 1);
        y -= iconH * 0.92;
      }
      if (rest > 0) {
        paintMiniGlass(canvas, Rect.fromLTWH(x, y, iconW, iconH), rest);
        y -= iconH * 0.92;
      }
      if (b.count > 0) {
        _text(canvas, '${b.count}', Offset(i * barW + barW / 2, y + iconH * 0.92 - 14),
            isSel ? highlight : textColor, 11, bold: true);
      }
      // Ausgewählter Balken: Beschriftung nur, wenn sie keine reguläre verdeckt.
      final r = i % labelEvery;
      final gap = math.min(r, labelEvery - r) * barW;
      if (r == 0 || (isSel && gap >= maxLabelW + 6)) {
        _text(canvas, labels[i], Offset(i * barW + barW / 2, chartBottom + 4),
            isSel ? highlight : textColor, 10);
      }
    }
  }

  void _text(Canvas c, String s, Offset center, Color color, double size,
      {bool bold = false}) {
    final tp = TextPainter(
      text: TextSpan(
          text: s,
          style: TextStyle(
              color: color,
              fontSize: size,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w400)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, Offset(center.dx - tp.width / 2, center.dy));
  }

  @override
  bool shouldRepaint(_GlassBarsPainter o) =>
      o.buckets != buckets || o.selected != selected || o.perIcon != perIcon;
}

/// Kalender-Heatmap eines Jahres (Spalten = Wochen, Zeilen = Mo–So).
class YearHeatmap extends StatelessWidget {
  const YearHeatmap({super.key, required this.year, required this.perDay, required this.today});
  final int year;
  final Map<Day, int> perDay;
  final Day today;

  static const _months = ['Jan', 'Feb', 'Mär', 'Apr', 'Mai', 'Jun', 'Jul', 'Aug', 'Sep', 'Okt', 'Nov', 'Dez'];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final start = Day(year, 1, 1).weekStart;
    final end = Day(year, 12, 31);
    final weeks = end.difference(start) ~/ 7 + 1;
    const cell = 13.0, gap = 3.0;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      reverse: year == today.year,
      child: SizedBox(
        width: 24 + weeks * (cell + gap),
        height: 18 + 7 * (cell + gap) + 22,
        child: CustomPaint(
          painter: _HeatPainter(
            year: year,
            start: start,
            weeks: weeks,
            perDay: perDay,
            today: today,
            empty: cs.surfaceContainerHighest,
            text: cs.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _HeatPainter extends CustomPainter {
  _HeatPainter({
    required this.year,
    required this.start,
    required this.weeks,
    required this.perDay,
    required this.today,
    required this.empty,
    required this.text,
  });
  final int year;
  final Day start;
  final int weeks;
  final Map<Day, int> perDay;
  final Day today;
  final Color empty;
  final Color text;

  static const levels = [
    Color(0xFFFFD3A8),
    Color(0xFFFFA45C),
    Color(0xFFF26A1B),
    Color(0xFFB83A0B),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    const cell = 13.0, gap = 3.0, left = 24.0, top = 18.0;
    const wd = ['Mo', '', 'Mi', '', 'Fr', '', 'So'];
    for (var r = 0; r < 7; r++) {
      if (wd[r].isEmpty) continue;
      _t(canvas, wd[r], Offset(0, top + r * (cell + gap) + 1), 9);
    }
    var lastMonth = 0;
    for (var w = 0; w < weeks; w++) {
      for (var r = 0; r < 7; r++) {
        final d = start.addDays(w * 7 + r);
        if (d.year != year) continue;
        if (d.day == 1 || (w == 0 && lastMonth == 0)) {
          if (d.month != lastMonth) {
            _t(canvas, YearHeatmap._months[d.month - 1],
                Offset(left + w * (cell + gap), 0), 9);
            lastMonth = d.month;
          }
        }
        final n = perDay[d] ?? 0;
        final color = d > today
            ? empty.withValues(alpha: 0.35)
            : n == 0
                ? empty
                : levels[math.min(n, 4) - 1];
        final rect = RRect.fromRectAndRadius(
            Rect.fromLTWH(left + w * (cell + gap), top + r * (cell + gap), cell, cell),
            const Radius.circular(3));
        canvas.drawRRect(rect, Paint()..color = color);
        if (d == today) {
          canvas.drawRRect(
              rect,
              Paint()
                ..color = SpritzColors.sea
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.5);
        }
      }
    }
    // Legende
    final ly = top + 7 * (cell + gap) + 6;
    _t(canvas, 'weniger', Offset(left, ly), 9);
    var x = left + 44;
    for (final c in [empty, ...levels]) {
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(x, ly, 11, 11), const Radius.circular(2)),
          Paint()..color = c);
      x += 14;
    }
    _t(canvas, 'mehr', Offset(x + 4, ly), 9);
  }

  void _t(Canvas c, String s, Offset o, double size) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: TextStyle(color: text, fontSize: size)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, o);
  }

  @override
  bool shouldRepaint(_HeatPainter o) => o.perDay != perDay || o.year != year;
}

/// Einfaches Säulendiagramm für Verteilungen (Wochentage, Uhrzeiten).
class DistributionBars extends StatelessWidget {
  const DistributionBars({
    super.key,
    required this.values,
    required this.labels,
    this.height = 120,
    this.highlightMax = true,
  });

  final List<int> values;
  final List<String> labels;
  final double height;
  final bool highlightMax;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final maxV = values.fold<int>(0, math.max);
    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < values.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 1.5),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (values.length <= 12 && values[i] > 0)
                      Text('${values[i]}',
                          style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant)),
                    const SizedBox(height: 2),
                    Flexible(
                      child: FractionallySizedBox(
                        heightFactor: maxV == 0 ? 0.02 : math.max(0.02, values[i] / maxV),
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(5),
                            gradient: highlightMax && values[i] == maxV && maxV > 0
                                ? SpritzColors.spritzGradient
                                : null,
                            color: highlightMax && values[i] == maxV && maxV > 0
                                ? null
                                : SpritzColors.orangeLight.withValues(alpha: 0.55),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    // Beschriftung darf breiter als der Balken sein (z. B. „21“
                    // bei 24 schmalen Stunden-Balken), sonst wird sie abgeschnitten.
                    SizedBox(
                      height: 14,
                      child: OverflowBox(
                        maxWidth: 40,
                        child: Text(labels[i],
                            maxLines: 1,
                            softWrap: false,
                            style: TextStyle(
                                fontSize: 10, color: cs.onSurfaceVariant)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
