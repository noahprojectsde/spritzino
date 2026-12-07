import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../state/app_state.dart';
import '../../theme.dart';
import 'common.dart';

/// Lustige Vergleiche für Menge, Geld und Kalorien.
String litreComparison(double l) {
  if (l >= 150) return '≈ ${fmt1(l / 150)} Badewannen voll 🛁';
  if (l >= 10) return '≈ ${fmt1(l / 10)} Gießkannen voll 🪴';
  if (l >= 0.75) return '≈ ${fmt1(l / 0.75)} Proseccoflaschen 🍾';
  return 'Das Glas ist halb voll 😉';
}

String euroComparison(double e) {
  if (e >= 700) return '≈ ${fmt1(e / 700)} Wochen Gardasee-Urlaub 🏖️';
  if (e >= 9) return '≈ ${(e / 9).floor()} Pizze Margherita 🍕';
  return 'Noch günstiger als ein Espresso-Abo ☕';
}

String kcalComparison(int k) {
  if (k >= 100) return '≈ ${(k / 100).round()} Kugeln Gelato 🍨';
  return 'Kaum der Rede wert 🍃';
}

class FunFactsCard extends StatelessWidget {
  const FunFactsCard({super.key, required this.count, required this.title});
  final int count;
  final String title;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final l = s.litres(count);
    final e = s.euros(count);
    final k = s.kcal(count);
    return SectionCard(
      title: title,
      subtitle:
          '${s.settings.mlPerGlass} ml · ${fmtEur(s.settings.pricePerGlass)} · ${s.settings.kcalPerGlass} kcal pro Glas',
      child: Column(children: [
        _row(context, '🫗', '${fmt1(l)} Liter', litreComparison(l)),
        const Divider(height: 18),
        _row(context, '💶', fmtEur(e), euroComparison(e)),
        const Divider(height: 18),
        _row(context, '🔥', '${fmtInt(k)} kcal', kcalComparison(k)),
      ]),
    );
  }

  Widget _row(BuildContext context, String emoji, String value, String hint) {
    return Row(children: [
      Text(emoji, style: const TextStyle(fontSize: 26)),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, style: playfair(20, color: SpritzColors.orangeDeep)),
          Text(hint,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ]),
      ),
    ]);
  }
}
