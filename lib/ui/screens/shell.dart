import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../logic/badges.dart' as b;
import '../../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/startup_dialogs.dart';
import 'badges_screen.dart';
import 'home_screen.dart';
import 'social_screen.dart';
import 'stats_screen.dart';

/// Hauptgerüst mit unterer Navigation.
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _index = 0;
  StreamSubscription<AppEvent>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = context.read<AppState>().events.listen(_onEvent);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) runStartupDialogs(context);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _onEvent(AppEvent e) {
    if (!mounted) return;
    switch (e) {
      case BadgeUnlocked(:final badge):
        showBadgeDialog(context, badge);
      case AppMessage(:final text):
        showSnack(context, text, duration: const Duration(seconds: 4));
    }
  }

  @override
  Widget build(BuildContext context) {
    const pages = [HomeScreen(), StatsScreen(), BadgesScreen(), SocialScreen()];
    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.local_bar_outlined),
              selectedIcon: Icon(Icons.local_bar),
              label: 'Spritz'),
          NavigationDestination(
              icon: Icon(Icons.bar_chart_outlined),
              selectedIcon: Icon(Icons.bar_chart),
              label: 'Statistik'),
          NavigationDestination(
              icon: Icon(Icons.military_tech_outlined),
              selectedIcon: Icon(Icons.military_tech),
              label: 'Abzeichen'),
          NavigationDestination(
              icon: Icon(Icons.groups_outlined),
              selectedIcon: Icon(Icons.groups),
              label: 'Freunde'),
        ],
      ),
    );
  }
}

Future<void> showBadgeDialog(BuildContext context, b.Badge badge) {
  return showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: BadgeMedal(badge: badge, size: 96),
      title: const Text('Neues Abzeichen!'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(badge.title,
            textAlign: TextAlign.center,
            style: Theme.of(ctx)
                .textTheme
                .headlineSmall
                ?.copyWith(color: badge.tier.color)),
        const SizedBox(height: 6),
        Text(badge.description, textAlign: TextAlign.center),
        const SizedBox(height: 6),
        Text('${badge.tier.label} · ${badge.category.title}',
            style: Theme.of(ctx).textTheme.labelMedium),
      ]),
      actions: [
        FilledButton(
            onPressed: () => Navigator.pop(ctx), child: const Text('Salute! 🥂')),
      ],
    ),
  );
}
