import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../config.dart';
import '../../logic/badges.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../widgets/common.dart';
import '../widgets/glass_logo.dart';
import 'history_screen.dart';
import 'settings_screen.dart';
import 'wrapped_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final st = s.stats;
    final year = st.currentYear;
    final count = st.yearCount;
    final rank = rankFor(count);
    final next = nextRank(count);
    final wy = s.wrappedYear;

    return Scaffold(
      appBar: AppBar(
        title: const Row(children: [
          SpritzGlass(size: 34),
          SizedBox(width: 6),
          Text(AppConfig.appName),
        ]),
        actions: [
          IconButton(
            tooltip: 'Verlauf',
            icon: const Icon(Icons.history),
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const HistoryScreen())),
          ),
          IconButton(
            tooltip: 'Einstellungen',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await s.syncNow();
          await s.refreshLive();
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            if (wy != null && st.countInYear(wy) > 0) ...[
              _WrappedBanner(year: wy),
              const SizedBox(height: 12),
            ],
            _Hero(count: count, year: year, rank: rank, next: next),
            const SizedBox(height: 8),
            const Center(child: PlusButton()),
            const SizedBox(height: 4),
            _TodayLine(),
            if (s.onlineEnabled) ...[
              const SizedBox(height: 12),
              const _LiveCard(),
            ],
            const SizedBox(height: 16),
            // Zwei Kacheln pro Zeile, Höhe richtet sich nach dem Inhalt
            // (kein Überlauf bei großer Systemschrift)
            _TileGrid(
              children: [
                StatTile(
                  emoji: '📈',
                  label: 'Ø pro Tag',
                  value: fmtAvg(st.avgPerDay(year)),
                  hint: 'über ${plural(st.daysElapsed(year), 'Tag', 'Tage')}',
                ),
                StatTile(
                  emoji: '🗓️',
                  label: 'Letzte 30 Tage',
                  value: '${st.last30}',
                  hint: 'Ø ${fmtAvg(st.last30 / 30)} pro Tag',
                ),
                StatTile(
                  emoji: '🔥',
                  label: 'Tages-Streak',
                  value: '${st.currentDailyStreak}',
                  hint: 'Rekord: ${plural(st.longestDailyStreak(), 'Tag', 'Tage')}',
                  accent: SpritzColors.terracotta,
                ),
                StatTile(
                  emoji: '📆',
                  label: 'Wochen-Streak',
                  value: '${st.currentWeeklyStreak}',
                  hint: 'Rekord: ${plural(st.longestWeeklyStreak(), 'Woche', 'Wochen')}',
                  accent: SpritzColors.sea,
                ),
              ],
            ),
            // Konsum-Vergleich steht in der Statistik – Startseite bleibt schlank
            const SizedBox(height: 20),
            Center(
              child: Text(
                'Genieße verantwortungsvoll. Kein Alkohol am Steuer 🚗',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero(
      {required this.count,
      required this.year,
      required this.rank,
      required this.next});
  final int count;
  final int year;
  final Rank rank;
  final Rank? next;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final progress = next == null
        ? 1.0
        : (count - rank.min) / (next!.min - rank.min);
    return Column(children: [
      TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: count.toDouble()),
        duration: const Duration(milliseconds: 650),
        curve: Curves.easeOutCubic,
        builder: (_, v, _) => Text(
          '${v.round()}',
          style: playfair(96, color: cs.primary, weight: 800).copyWith(height: 1),
        ),
      ),
      Text('Spritz in $year',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(color: cs.onSurfaceVariant)),
      const SizedBox(height: 10),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: cs.primary.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(30),
        ),
        child: Column(children: [
          Text('${rank.emoji} ${rank.title}',
              style: TextStyle(fontWeight: FontWeight.w700, color: cs.primary)),
          if (next != null) ...[
            const SizedBox(height: 6),
            SizedBox(
              width: 180,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                    value: progress.clamp(0, 1), minHeight: 5),
              ),
            ),
            const SizedBox(height: 4),
            Text('noch ${next!.min - count} bis ${next!.emoji} ${next!.title}',
                style: Theme.of(context).textTheme.labelSmall),
          ],
        ]),
      ),
    ]);
  }
}

/// Der große Plus-Button mit Glas-Animation.
class PlusButton extends StatefulWidget {
  const PlusButton({super.key});

  @override
  State<PlusButton> createState() => _PlusButtonState();
}

class _PlusButtonState extends State<PlusButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900));
  bool _busy = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _add({DateTime? at}) async {
    if (_busy) return;
    _busy = true;
    final state = context.read<AppState>();
    final r = await state.addDrink(at: at);
    _busy = false;
    if (!mounted) return;
    switch (r.outcome) {
      case AddOutcome.added:
        if (state.settings.hapticsEnabled) HapticFeedback.mediumImpact();
        _c.forward(from: 0);
        final d = r.drink!;
        showSnack(
          context,
          at == null
              ? '+1 Spritz! Salute 🥂'
              : 'Nachgetragen: ${fmtWeekdayDate(d.drunkAt)}, ${fmtTime(d.drunkAt)}',
          actionLabel: 'Rückgängig',
          onAction: () => state.deleteDrink(d),
          duration: const Duration(seconds: 5),
        );
      case AddOutcome.rateLimited:
        if (state.settings.hapticsEnabled) HapticFeedback.heavyImpact();
        showSnack(context,
            'Langsam! Maximal ${AppConfig.rateLimitCount} Spritz in ${AppConfig.rateLimitWindow.inMinutes} Minuten 😉');
      case AddOutcome.tooOld:
        showSnack(context, 'Nachtragen geht nur bis 3 Tage zurück.');
      case AddOutcome.future:
        showSnack(context, 'Spritz aus der Zukunft? Netter Versuch 😄');
    }
  }

  Future<void> _backfill() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: now.subtract(AppConfig.maxBackfill),
      lastDate: now,
      helpText: 'Spritz nachtragen – Datum',
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 19, minute: 0),
      helpText: 'Uhrzeit',
    );
    if (time == null) return;
    await _add(
        at: DateTime(date.year, date.month, date.day, time.hour, time.minute));
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Einen Spritz hinzufügen',
      child: GestureDetector(
        onTap: _add,
        onLongPress: _backfill,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = _c.value;
            final scale = 1 + 0.12 * math.sin(t * math.pi) * (1 - t);
            final fill = t == 0 ? 1.0 : Curves.easeOut.transform(t);
            return Transform.scale(
              scale: scale,
              child: Container(
                width: 168,
                height: 168,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: SpritzColors.spritzGradient,
                  boxShadow: [
                    BoxShadow(
                      color: SpritzColors.orange.withValues(alpha: 0.45),
                      blurRadius: 24 + 16 * math.sin(t * math.pi),
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Stack(alignment: Alignment.center, children: [
                  // Weißer Kreis genau in der Mitte, Glas und Beschriftung darin
                  Container(
                    width: 136,
                    height: 136,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.94),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SpritzGlass(size: 84, fill: fill),
                        const Text('+1 Spritz',
                            style: TextStyle(
                                color: SpritzColors.orangeDeep,
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                                letterSpacing: 0.3)),
                      ],
                    ),
                  ),
                  if (t > 0 && t < 1)
                    ...List.generate(6, (i) {
                      final a = i * math.pi / 3 + 0.4;
                      final r = 70 + 40 * t;
                      return Transform.translate(
                        offset: Offset(math.cos(a) * r, math.sin(a) * r - 10),
                        child: Opacity(
                          opacity: (1 - t).clamp(0, 1),
                          child: Text(i.isEven ? '🫧' : '🍊',
                              style: const TextStyle(fontSize: 20)),
                        ),
                      );
                    }),
                ]),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _TodayLine extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>().stats;
    final cs = Theme.of(context).colorScheme;
    final today = st.todayCount;
    String text;
    if (st.dailyStreakAtRisk) {
      final n = st.currentDailyStreak;
      text =
          'Heute noch kein Spritz – deine ${n == 1 ? '1-Tag' : '$n-Tage'}-Streak wartet 🔥';
    } else if (today == 0) {
      text = 'Tippen = +1 · Gedrückt halten = nachtragen';
    } else {
      text = 'Heute: $today Spritz 🍊';
    }
    return Text(text,
        textAlign: TextAlign.center,
        style: Theme.of(context)
            .textTheme
            .bodyMedium
            ?.copyWith(color: cs.onSurfaceVariant));
  }
}

class _LiveCard extends StatelessWidget {
  const _LiveCard();

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final n = s.drinkingNow;
    final cs = Theme.of(context).colorScheme;
    return Card(
      color: SpritzColors.sea.withValues(alpha: 0.1),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const _Pulse(),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                n == null
                    ? 'Verbinde mit der Spritz-Welt …'
                    // Zählt nur andere Nutzer, man selbst ist nie dabei
                    : n == 0
                        ? 'Gerade trinkt sonst niemand einen Spritz'
                        : n == 1
                            ? 'Gerade trinkt noch 1 andere Person einen Spritz'
                            : 'Gerade trinken noch $n andere einen Spritz',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ]),
          for (final f in s.friendsNow)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(children: [
                const Text('🍹', style: TextStyle(fontSize: 18)),
                const SizedBox(width: 8),
                Expanded(
                    child: Text('${f.name} · seit ${fmtTime(f.lastDrinkAt)}',
                        style: TextStyle(color: cs.onSurface))),
                TextButton.icon(
                  icon: const Text('🥂'),
                  label: const Text('Prost!'),
                  onPressed: () async {
                    final err = await s.sendCheers(f);
                    if (context.mounted) {
                      showSnack(context, err ?? 'Du hast ${f.name} zugeprostet!');
                    }
                  },
                ),
              ]),
            ),
          if (!s.hasProfile && s.onlineEnabled)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                  'Lege im Tab „Freunde“ einen Nutzernamen an, um in der Rangliste mitzuspielen.',
                  style: Theme.of(context).textTheme.bodySmall),
            ),
        ]),
      ),
    );
  }
}

class _Pulse extends StatefulWidget {
  const _Pulse();
  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1400))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, _) => Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: SpritzColors.orange,
            boxShadow: [
              BoxShadow(
                color: SpritzColors.orange.withValues(alpha: 1 - _c.value),
                blurRadius: 0,
                spreadRadius: 8 * _c.value,
              ),
            ],
          ),
        ),
      );
}

class _WrappedBanner extends StatelessWidget {
  const _WrappedBanner({required this.year});
  final int year;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => WrappedScreen(year: year))),
        child: Container(
          decoration: const BoxDecoration(gradient: SpritzColors.spritzGradient),
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            const Text('🎁', style: TextStyle(fontSize: 34)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Spritz Wrapped $year',
                    style: playfair(22, color: Colors.white)),
                const Text('Dein Jahresrückblick ist da – jetzt ansehen & teilen',
                    style: TextStyle(color: Colors.white)),
              ]),
            ),
            const Icon(Icons.chevron_right, color: Colors.white),
          ]),
        ),
      ),
    );
  }
}

/// Zweispaltiges Raster, dessen Zeilen so hoch sind wie die höchste Kachel.
class _TileGrid extends StatelessWidget {
  const _TileGrid({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += 2) {
      if (rows.isNotEmpty) rows.add(const SizedBox(height: 10));
      rows.add(IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: children[i]),
          const SizedBox(width: 10),
          Expanded(
              child: i + 1 < children.length
                  ? children[i + 1]
                  : const SizedBox()),
        ]),
      ));
    }
    return Column(children: rows);
  }
}
