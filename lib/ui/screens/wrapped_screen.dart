import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../config.dart';
import '../../logic/badges.dart' as b;
import '../../state/app_state.dart';
import '../../theme.dart';
import '../widgets/common.dart';
import '../widgets/fun_facts.dart';
import '../widgets/glass_logo.dart';

/// "Spritz Wrapped" – der Jahresrückblick als Story.
class WrappedScreen extends StatefulWidget {
  const WrappedScreen({super.key, required this.year});
  final int year;

  @override
  State<WrappedScreen> createState() => _WrappedScreenState();
}

class _WrappedScreenState extends State<WrappedScreen> {
  final _page = PageController();
  final _shareKey = GlobalKey();
  int _index = 0;

  static const _gradients = [
    [Color(0xFFFFA24C), Color(0xFFD9480F)],
    [Color(0xFF0E7C86), Color(0xFF0A4F5C)],
    [Color(0xFFF6C344), Color(0xFFF26A1B)],
    [Color(0xFFC8553D), Color(0xFF7A2E1F)],
    [Color(0xFF9B59B6), Color(0xFF4A235A)],
    [Color(0xFFF26A1B), Color(0xFF0E7C86)],
  ];

  Future<void> _share() async {
    try {
      final boundary = _shareKey.currentContext!.findRenderObject()
          as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/spritz-wrapped-${widget.year}.png');
      await f.writeAsBytes(bytes!.buffer.asUint8List());
      await SharePlus.instance.share(ShareParams(
        files: [XFile(f.path, mimeType: 'image/png')],
        text: 'Mein Spritz-Jahr ${widget.year} 🍊🥂 #${AppConfig.appName}',
      ));
    } catch (e) {
      if (mounted) showSnack(context, 'Teilen fehlgeschlagen: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final st = s.stats;
    final y = widget.year;
    final total = st.countInYear(y);
    final months = st.perMonth(y);
    final bestMonthIdx = months.indexOf(months.reduce((a, c) => a > c ? a : c));
    final weekdays = st.perWeekday(y);
    final bestWd = weekdays.indexOf(weekdays.reduce((a, c) => a > c ? a : c));
    final hours = st.perHour(y);
    final bestHour = hours.indexOf(hours.reduce((a, c) => a > c ? a : c));
    final bestDay = st.bestDay(y);
    final places = st.places(y);
    final badges = s.badgesFor(y).where((x) => x.achieved).toList();
    final rank = b.rankFor(total);
    const wdNames = ['Montag', 'Dienstag', 'Mittwoch', 'Donnerstag', 'Freitag', 'Samstag', 'Sonntag'];
    final monthName =
        DateFormat.MMMM('de_DE').format(DateTime(y, bestMonthIdx + 1));

    final pages = <Widget>[
      _StoryPage(colors: _gradients[0], children: [
        const SpritzGlass(size: 140),
        _big('Spritz\nWrapped $y'),
        _small('Dein Jahr in Orange. Wisch nach links →'),
      ]),
      _StoryPage(colors: _gradients[1], children: [
        _small('Du hast in $y'),
        _huge('$total'),
        _big('Spritz getrunken'),
        _small(
            '${st.activeDays(y) == 1 ? 'an 1 Tag' : 'an ${st.activeDays(y)} verschiedenen Tagen'} · Ø ${fmtAvg(st.avgPerDay(y))} pro Tag'),
      ]),
      _StoryPage(colors: _gradients[2], children: [
        _big('${fmt1(s.litres(total))} Liter'),
        _small(litreComparison(s.litres(total))),
        const SizedBox(height: 24),
        _big(fmtEur(s.euros(total))),
        _small(euroComparison(s.euros(total))),
        const SizedBox(height: 24),
        _big('${fmtInt(s.kcal(total))} kcal'),
        _small(kcalComparison(s.kcal(total))),
      ]),
      _StoryPage(colors: _gradients[3], children: [
        _small('Dein Spritz-Monat'),
        _big(monthName),
        _small('${months[bestMonthIdx]} Spritz'),
        const SizedBox(height: 24),
        _small('Lieblingstag'),
        _big(wdNames[bestWd]),
        const SizedBox(height: 24),
        _small('Liebste Uhrzeit'),
        _big('$bestHour–${bestHour + 1} Uhr'),
        if (bestDay != null) ...[
          const SizedBox(height: 24),
          _small('Rekordtag: ${fmtDate(bestDay.key.asLocalDate)} mit ${bestDay.value} Spritz'),
        ],
      ]),
      _StoryPage(colors: _gradients[4], children: [
        _small('Längste Tages-Streak'),
        _huge('${st.longestDailyStreak(y)}'),
        _big('Tage am Stück 🔥'),
        const SizedBox(height: 16),
        _small('Längste Wochen-Streak: ${plural(st.longestWeeklyStreak(y), 'Woche', 'Wochen')}'),
        const SizedBox(height: 24),
        _big('${badges.length} Abzeichen'),
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            for (final x in badges.take(12))
              Text(x.emoji, style: const TextStyle(fontSize: 30)),
          ],
        ),
        if (places.isNotEmpty) ...[
          const SizedBox(height: 24),
          _small('Lieblingsort'),
          _big('📍 ${places.first.name}'),
        ],
      ]),
      _StoryPage(colors: _gradients[5], children: [
        RepaintBoundary(
          key: _shareKey,
          child: _ShareCard(
            year: y,
            total: total,
            rank: rank,
            litres: s.litres(total),
            streak: st.longestDailyStreak(y),
            badges: badges.length,
            month: monthName,
          ),
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          style: FilledButton.styleFrom(
              backgroundColor: Colors.white, foregroundColor: SpritzColors.orangeDeep),
          icon: const Icon(Icons.share),
          label: const Text('Rückblick teilen'),
          onPressed: _share,
        ),
      ]),
    ];

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(children: [
        PageView(
          controller: _page,
          onPageChanged: (i) => setState(() => _index = i),
          children: pages,
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 4, 0),
            child: Row(children: [
              for (var i = 0; i < pages.length; i++)
                Expanded(
                  child: Container(
                    height: 3,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: i <= _index ? 0.95 : 0.35),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              IconButton(
                icon: const Icon(Icons.close, color: Colors.white),
                onPressed: () => Navigator.pop(context),
              ),
            ]),
          ),
        ),
      ]),
    );
  }

  static Widget _huge(String t) => Text(t,
      textAlign: TextAlign.center,
      style: playfair(110, color: Colors.white, weight: 800).copyWith(height: 1));
  static Widget _big(String t) => Text(t,
      textAlign: TextAlign.center, style: playfair(36, color: Colors.white));
  static Widget _small(String t) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Text(t,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 17)),
      );
}

class _StoryPage extends StatelessWidget {
  const _StoryPage({required this.colors, required this.children});
  final List<Color> colors;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(28, 48, 28, 28),
              child: Column(mainAxisSize: MainAxisSize.min, children: children),
            ),
          ),
        ),
      );
}

class _ShareCard extends StatelessWidget {
  const _ShareCard({
    required this.year,
    required this.total,
    required this.rank,
    required this.litres,
    required this.streak,
    required this.badges,
    required this.month,
  });
  final int year;
  final int total;
  final b.Rank rank;
  final double litres;
  final int streak;
  final int badges;
  final String month;

  @override
  Widget build(BuildContext context) {
    Widget stat(String v, String l) => Expanded(
          child: Column(children: [
            Text(v, style: playfair(26, color: SpritzColors.orangeDeep)),
            Text(l,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: Color(0xFF6B4A3A))),
          ]),
        );
    return Container(
      width: 320,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: SpritzColors.cream,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const SpritzGlass(size: 84),
        Text('Mein Spritz-Jahr $year',
            style: playfair(24, color: SpritzColors.espresso)),
        const SizedBox(height: 6),
        Text('$total', style: playfair(72, color: SpritzColors.orange, weight: 800).copyWith(height: 1)),
        const Text('Spritz', style: TextStyle(fontSize: 16, color: Color(0xFF6B4A3A))),
        const SizedBox(height: 14),
        Row(children: [
          stat(fmt1(litres), 'Liter'),
          stat('$streak', 'Tage Streak'),
          stat('$badges', 'Abzeichen'),
        ]),
        const SizedBox(height: 12),
        Text('${rank.emoji} ${rank.title} · Top-Monat: $month',
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w700, color: SpritzColors.sea)),
        const SizedBox(height: 10),
        Text(AppConfig.appName,
            style: playfair(14, color: SpritzColors.orangeDeep)),
      ]),
    );
  }
}
