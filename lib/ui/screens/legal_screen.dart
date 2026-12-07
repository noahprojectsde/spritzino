import 'package:material_ui/material_ui.dart';

/// In-App-Kurzfassung der Datenschutzerklärung. Die vollständige Fassung
/// (docs/DATENSCHUTZ.md) muss für den Play Store öffentlich gehostet werden.
class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    Widget h(String s) => Padding(
          padding: const EdgeInsets.only(top: 18, bottom: 6),
          child: Text(s, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('Datenschutz')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          const Text(
              'Kurz gesagt: Spritzino speichert so wenig wie möglich und verkauft nichts.'),
          h('Auf deinem Handy'),
          const Text(
              'Alle Einträge (Zeitpunkt, optional Ort) liegen lokal auf deinem Gerät. Orte werden niemals hochgeladen.'),
          h('Auf dem Server (nur wenn du mitspielst)'),
          const Text(
              '• Nutzername, Einstellungen (Rangliste sichtbar, Benachrichtigungen)\n'
              '• Zeitpunkte deiner Spritz-Einträge\n'
              '• Gruppenmitgliedschaften und Aliasse\n'
              '• bei Google-Sicherung: deine E-Mail-Adresse (zur Anmeldung)\n'
              '• optional ein Push-Token für Prost-Benachrichtigungen\n\n'
              'Gespeichert bei Supabase (EU-Region). Andere Nutzer sehen nur deinen Nutzernamen bzw. Alias und deine Summen. Mitglieder deiner Gruppen sehen zusätzlich, wann dein letzter Spritz war – deinen weiteren Verlauf sieht niemand.'),
          h('Deine Rechte'),
          const Text(
              'Du kannst dein Online-Konto jederzeit unter Einstellungen › Online-Konto löschen vollständig entfernen. '
              'Lokale Daten löschst du unter Einstellungen › Alle lokalen Daten löschen oder durch Deinstallation.'),
          h('Karte'),
          const Text(
              'Die Ortskarte lädt Kartenkacheln von OpenStreetMap. Dabei wird deine IP-Adresse an die OpenStreetMap Foundation übertragen.'),
          h('Altersgrenze'),
          const Text('Spritzino richtet sich ausschließlich an Erwachsene ab 18 Jahren.'),
        ],
      ),
    );
  }
}
