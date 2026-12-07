import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../config.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../widgets/glass_logo.dart';
import 'social_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _step = 0;
  bool _adult = false;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final online = s.onlineConfigured;

    final pages = [
      _page(children: [
        const SpritzGlass(size: 180, background: true),
        const SizedBox(height: 24),
        Text(AppConfig.appName, style: playfair(48, color: SpritzColors.orange)),
        const Text(AppConfig.tagline, style: TextStyle(fontSize: 18)),
        const SizedBox(height: 28),
        const _Bullet('🍊', 'Ein Tipp – ein Spritz. Dein Jahreszähler startet jedes Jahr am 1. Januar neu.'),
        const _Bullet('📊', 'Statistiken, Kalender und Graphen in Glasmengen.'),
        const _Bullet('🔥', 'Streaks, Abzeichen und Ränge vom Prosecco-Praktikanten bis zur Orange Legend.'),
        if (online)
          const _Bullet('🏆', 'Globale Rangliste und Gruppen mit deinen Freunden.'),
      ], action: FilledButton(
          onPressed: () => setState(() => _step = 1), child: const Text('Weiter'))),
      _page(children: [
        const Text('🔞', style: TextStyle(fontSize: 64)),
        const SizedBox(height: 12),
        Text('Nur für Erwachsene', style: playfair(32)),
        const SizedBox(height: 12),
        const Text(
          'Spritzino ist eine Spaß-App für Erwachsene. Bitte genieße Alkohol verantwortungsvoll und nie, wenn du noch fahren musst.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 20),
        CheckboxListTile(
          value: _adult,
          onChanged: (v) => setState(() => _adult = v ?? false),
          title: const Text('Ich bin mindestens 18 Jahre alt.'),
          controlAffinity: ListTileControlAffinity.leading,
        ),
      ], action: FilledButton(
          onPressed: _adult
              ? () async {
                  s.settings.ageConfirmed = true;
                  if (online) {
                    setState(() => _step = 2);
                  } else {
                    await s.completeOnboarding(offline: true);
                  }
                }
              : null,
          child: const Text('Weiter'))),
      if (online)
        _page(children: [
          const Text('🥂', style: TextStyle(fontSize: 64)),
          Text('Mitspielen?', style: playfair(32)),
          const SizedBox(height: 8),
          const Text(
            'Mit einem Nutzernamen erscheinst du in der Rangliste und kannst Gruppen mit Freunden gründen. Du kannst das auch später machen.',
            textAlign: TextAlign.center,
          ),
          ProfileSetup(
            compact: true,
            onDone: () => s.completeOnboarding(offline: false),
          ),
        ], action: TextButton(
            onPressed: () => s.completeOnboarding(offline: true),
            child: const Text('Erstmal nur für mich (offline)'))),
    ];

    return Scaffold(
      body: SafeArea(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: KeyedSubtree(key: ValueKey(_step), child: pages[_step]),
        ),
      ),
    );
  }

  Widget _page({required List<Widget> children, required Widget action}) =>
      Column(children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 32, 24, 16),
            child: Column(children: children),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: SizedBox(width: double.infinity, child: action),
        ),
      ]);
}

class _Bullet extends StatelessWidget {
  const _Bullet(this.emoji, this.text);
  final String emoji;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(emoji, style: const TextStyle(fontSize: 22)),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 16))),
        ]),
      );
}
