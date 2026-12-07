// Erzeugt Store-Grafiken aus dem gezeichneten Logo:
//   flutter test tool/store_assets_test.dart
// Ergebnis: store/icon-512.png, store/feature-1024x500.png
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spritzino/ui/widgets/glass_logo.dart';

Future<void> _save(ui.Picture p, int w, int h, String path) async {
  final img = await p.toImage(w, h);
  final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
  final f = File(path)..createSync(recursive: true);
  f.writeAsBytesSync(bytes!.buffer.asUint8List());
}

void main() {
  testWidgets('Store-Grafiken', (tester) async {
    await tester.runAsync(() async {
      final font = FontLoader('Playfair')
        ..addFont(File('assets/fonts/PlayfairDisplay.ttf')
            .readAsBytes()
            .then((b) => ByteData.view(b.buffer)));
      await font.load();

      // App-Icon 512×512
      var rec = ui.PictureRecorder();
      var c = Canvas(rec);
      SpritzGlassPainter(background: true).paint(c, const Size(512, 512));
      await _save(rec.endRecording(), 512, 512, 'store/icon-512.png');

      // Feature-Grafik 1024×500
      rec = ui.PictureRecorder();
      c = Canvas(rec);
      const rect = Rect.fromLTWH(0, 0, 1024, 500);
      c.drawRect(
          rect,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFFFB45C), Color(0xFFF26A1B), Color(0xFFD9480F)],
            ).createShader(rect));
      c.drawCircle(const Offset(250, 250), 190,
          Paint()..color = const Color(0x55FFE7A0));
      c.save();
      c.translate(70, 70);
      SpritzGlassPainter().paint(c, const Size(360, 360));
      c.restore();
      void text(String s, double size, double y, {double weight = 700}) {
        final tp = TextPainter(
          text: TextSpan(
            text: s,
            style: TextStyle(
              fontFamily: 'Playfair',
              fontSize: size,
              color: Colors.white,
              fontVariations: [FontVariation('wght', weight)],
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: 520);
        tp.paint(c, Offset(470, y));
      }

      text('Spritzino', 104, 120, weight: 800);
      text('Dein Spritz-Jahr in Zahlen', 38, 270, weight: 500);
      text('Zählen · Streaks · Freunde', 28, 330, weight: 500);
      await _save(rec.endRecording(), 1024, 500, 'store/feature-1024x500.png');
    });
  });
}
