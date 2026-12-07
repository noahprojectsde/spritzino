import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../logic/badges.dart' as b;
import '../../state/app_state.dart';
import '../../theme.dart';
import '../widgets/common.dart';

class BadgeMedal extends StatelessWidget {
  const BadgeMedal({super.key, required this.badge, this.size = 64});
  final b.Badge badge;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = badge.tier.color;
    final on = badge.achieved;
    return SizedBox.square(
      dimension: size,
      child: Stack(alignment: Alignment.center, children: [
        Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: on
                ? RadialGradient(colors: [
                    Color.lerp(color, Colors.white, 0.55)!,
                    color,
                  ])
                : null,
            color: on
                ? null
                : Theme.of(context).colorScheme.surfaceContainerHighest,
            border: Border.all(
                color: on ? Color.lerp(color, Colors.black, 0.25)! : Colors.transparent,
                width: size * 0.05),
            boxShadow: on
                ? [BoxShadow(color: color.withValues(alpha: 0.4), blurRadius: size * 0.2)]
                : null,
          ),
        ),
        Opacity(
          opacity: on ? 1 : 0.35,
          child: ColorFiltered(
            colorFilter: on
                ? const ColorFilter.mode(Colors.transparent, BlendMode.dst)
                : const ColorFilter.matrix([
                    0.33, 0.33, 0.33, 0, 0, //
                    0.33, 0.33, 0.33, 0, 0, //
                    0.33, 0.33, 0.33, 0, 0, //
                    0, 0, 0, 1, 0,
                  ]),
            child: Text(badge.emoji, style: TextStyle(fontSize: size * 0.45)),
          ),
        ),
        if (!on)
          Positioned(
            right: 0,
            bottom: 0,
            child: Icon(Icons.lock, size: size * 0.26,
                color: Theme.of(context).colorScheme.outline),
          ),
      ]),
    );
  }
}

class BadgesScreen extends StatefulWidget {
  const BadgesScreen({super.key});

  @override
  State<BadgesScreen> createState() => _BadgesScreenState();
}

class _BadgesScreenState extends State<BadgesScreen> {
  int? _year;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final st = s.stats;
    final year = _year ?? st.currentYear;
    final badges = s.badgesFor(year);
    final achieved = badges.where((x) => x.achieved).length;
    final count = st.countInYear(year);
    final rank = b.rankFor(count);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Abzeichen'),
        actions: [
          DropdownButton<int>(
            value: year,
            underline: const SizedBox(),
            items: [
              for (final y in st.years) DropdownMenuItem(value: y, child: Text('$y'))
            ],
            onChanged: (v) => setState(() => _year = v),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(children: [
                Text(rank.emoji, style: const TextStyle(fontSize: 44)),
                Text(rank.title, style: playfair(26, color: SpritzColors.orange)),
                const SizedBox(height: 4),
                Text('$achieved von ${badges.length} Abzeichen in $year'),
                const SizedBox(height: 12),
                _RankLadder(count: count),
              ]),
            ),
          ),
          const SizedBox(height: 16),
          for (final cat in b.BadgeCategory.values) ...[
            Text(cat.title, style: Theme.of(context).textTheme.titleLarge),
            Text(cat.subtitle,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant)),
            const SizedBox(height: 10),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.72,
              children: [
                for (final badge in badges.where((x) => x.category == cat))
                  _BadgeTile(badge: badge),
              ],
            ),
            const SizedBox(height: 20),
          ],
          Text(
            'Abzeichen gelten pro Kalenderjahr und starten am 1. Januar neu – genau wie dein Zähler.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _BadgeTile extends StatelessWidget {
  const _BadgeTile({required this.badge});
  final b.Badge badge;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => showModalBottomSheet(
          context: context,
          showDragHandle: true,
          builder: (_) => Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              BadgeMedal(badge: badge, size: 96),
              const SizedBox(height: 12),
              Text(badge.title, style: playfair(26, color: badge.tier.color)),
              Text('${badge.tier.label} · ${badge.category.title}'),
              const SizedBox(height: 8),
              Text(badge.description, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              if (badge.achieved)
                Text('Erreicht am ${fmtDate(badge.achievedOn!.asLocalDate)} 🎉',
                    style: const TextStyle(fontWeight: FontWeight.w700))
              else ...[
                LinearProgressIndicator(value: badge.fraction),
                const SizedBox(height: 6),
                Text('${badge.progress} / ${badge.target}'),
              ],
            ]),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(children: [
            BadgeMedal(badge: badge, size: 60),
            const SizedBox(height: 6),
            Text(badge.title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
            const Spacer(),
            if (!badge.achieved)
              Column(children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                      value: badge.fraction, minHeight: 4),
                ),
                const SizedBox(height: 2),
                Text('${badge.progress}/${badge.target}',
                    style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant)),
              ])
            else
              Text(badge.tier.label,
                  style: TextStyle(
                      fontSize: 11,
                      color: badge.tier.color,
                      fontWeight: FontWeight.w700)),
          ]),
        ),
      ),
    );
  }
}

class _RankLadder extends StatelessWidget {
  const _RankLadder({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(children: [
      for (final r in b.ranks.reversed)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(children: [
            SizedBox(width: 30, child: Text(r.emoji, style: const TextStyle(fontSize: 18))),
            Expanded(
              child: Text(r.title,
                  style: TextStyle(
                    fontWeight: b.rankFor(count) == r ? FontWeight.w800 : null,
                    color: count >= r.min ? cs.onSurface : cs.outline,
                  )),
            ),
            Text('ab ${r.min}',
                style: TextStyle(color: count >= r.min ? cs.primary : cs.outline)),
          ]),
        ),
    ]);
  }
}
