import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Das Spritzino-Logo: ein einfach gezeichnetes Spritz-Glas mit
/// Orangenscheibe und Strohhalm. Gleiche Geometrie wie das Android-Icon
/// (res/drawable/ic_launcher_foreground.xml, Viewport 108×108).
class SpritzGlass extends StatelessWidget {
  const SpritzGlass({
    super.key,
    this.size = 96,
    this.fill = 1,
    this.background = false,
  });

  final double size;

  /// Füllstand 0..1 (für Animationen)
  final double fill;
  final bool background;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: CustomPaint(
            painter: SpritzGlassPainter(fill: fill, background: background)),
      );
}

class SpritzGlassPainter extends CustomPainter {
  SpritzGlassPainter({this.fill = 1, this.background = false});
  final double fill;
  final bool background;

  static const outline = Color(0xFF7A3B1E);
  static const sea = Color(0xFF0E7C86);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide / 108;
    canvas.save();
    canvas.translate((size.width - 108 * s) / 2, (size.height - 108 * s) / 2);
    canvas.scale(s);

    if (background) {
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              const Rect.fromLTWH(0, 0, 108, 108), const Radius.circular(24)),
          Paint()..color = const Color(0xFFFFE7C2));
      canvas.drawCircle(
          const Offset(54, 54), 36, Paint()..color = const Color(0xFFFFD27A));
    }

    // Die Zeichnung (Strohhalm oben bis Fuß unten, Glasrand bis Orangenscheibe)
    // reicht von x 34–80.7 und y 13–84.2: auf die Mitte (54/54) schieben.
    canvas.translate(-3.35, 5.4);

    final stroke = Paint()
      ..color = outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    // Strohhalm
    canvas.drawLine(
        const Offset(47, 46),
        const Offset(40, 13),
        Paint()
          ..color = sea
          ..strokeWidth = 3.6
          ..strokeCap = StrokeCap.round);

    // Glaskörper
    final bowl = Path()
      ..moveTo(34, 28)
      ..lineTo(74, 28)
      ..cubicTo(74, 50, 67, 62, 54, 62)
      ..cubicTo(41, 62, 34, 50, 34, 28)
      ..close();
    canvas.drawPath(bowl, Paint()..color = Colors.white.withValues(alpha: 0.6));

    // Flüssigkeit
    if (fill > 0) {
      final top = 60.6 - (60.6 - 36) * fill.clamp(0, 1);
      canvas.save();
      canvas.clipPath(bowl);
      final liquid = Rect.fromLTRB(30, top, 78, 64);
      canvas.drawRect(
          liquid,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFF8A26), Color(0xFFF26A1B), Color(0xFFD9480F)],
            ).createShader(liquid));
      // heller Rand an der Oberfläche
      canvas.drawRect(Rect.fromLTRB(30, top, 78, top + 2.6),
          Paint()..color = const Color(0xFFFFB25C));
      // Eiswürfel
      final ice = Paint()..color = Colors.white.withValues(alpha: 0.38);
      if (fill > 0.5) {
        _cube(canvas, const Offset(45, 45), -0.25, ice);
        _cube(canvas, const Offset(59, 46.5), 0.3, ice);
      }
      // Bläschen
      final bubble = Paint()..color = Colors.white.withValues(alpha: 0.75);
      for (final b in const [
        (48.0, 54.0, 1.2),
        (60.0, 53.0, 1.0),
        (53.0, 57.0, 0.9),
        (64.0, 50.0, 0.8),
        (42.0, 50.0, 0.8),
      ]) {
        if (b.$2 > top + 2) canvas.drawCircle(Offset(b.$1, b.$2), b.$3, bubble);
      }
      canvas.restore();
    }

    // Glanzlicht
    canvas.drawPath(
        Path()
          ..moveTo(38.5, 32)
          ..cubicTo(38.5, 43, 40.5, 50, 45, 55.5),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.75)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round);

    canvas.drawPath(bowl, stroke);

    // Stiel und Fuß
    final glass = Paint()..color = Colors.white.withValues(alpha: 0.9);
    final stem = RRect.fromLTRBR(52.2, 61.5, 55.8, 80, const Radius.circular(1.4));
    canvas.drawRRect(stem, glass);
    canvas.drawRRect(stem, stroke);
    final foot = Rect.fromCenter(center: const Offset(54, 81), width: 26, height: 6.4);
    canvas.drawOval(foot, glass);
    canvas.drawOval(foot, stroke);

    // Orangenscheibe am Rand
    const c = Offset(72.5, 29);
    canvas.drawCircle(c, 8.2, Paint()..color = const Color(0xFFF28C28));
    canvas.drawCircle(c, 6.6, Paint()..color = const Color(0xFFFFC15A));
    final seg = Paint()
      ..color = Colors.white.withValues(alpha: 0.9)
      ..strokeWidth = 0.9
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      canvas.drawLine(c + Offset(math.cos(a), math.sin(a)) * 1.2,
          c + Offset(math.cos(a), math.sin(a)) * 6.0, seg);
    }
    canvas.drawCircle(c, 8.2, stroke..strokeWidth = 1.8);

    canvas.restore();
  }

  void _cube(Canvas canvas, Offset center, double angle, Paint p) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: 8.5, height: 8.5),
            const Radius.circular(1.8)),
        p);
    canvas.restore();
  }

  @override
  bool shouldRepaint(SpritzGlassPainter old) =>
      old.fill != fill || old.background != background;
}
