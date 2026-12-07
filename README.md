# 🍊 Spritzino – Dein Spritz-Jahr in Zahlen

Flutter-App (Android, später iOS) zum Zählen von Spritz, mit Statistiken, Streaks,
Abzeichen, Ranglisten, Freundesgruppen und Homescreen-Widget.

## Funktionen

| Bereich | Inhalt |
|---|---|
| Zähler | großer +1-Knopf, Rückgängig (5 s), gedrückt halten = nachtragen (bis 3 Tage), Jahres-Reset am 1.1. mit Archiv, Tagesgrenze 5 Uhr (einstellbar) |
| Statistik | Ø pro Tag, letzte 30 Tage, Glasmengen-Graph (7 T / 30 T / 3 M / Jahr / alles / eigener Zeitraum, nach Tag, Woche oder Monat), Kalender-Heatmap, Monat, Wochentag, Uhrzeit, Jahresarchiv |
| Konsum-Vergleich | Liter (280 ml), Kosten (8,50 €), Kalorien (170 kcal), mit lustigen Vergleichen, alles einstellbar |
| Gamification | Tages-Streak (3/7/14/30), Wochen-Streak (4/12/26/52), Meilensteine (1–365), 8 Spezialabzeichen, 6 Ränge |
| Multiplayer | globale Rangliste (Jahr/ewig), Gruppen mit Einladungscode und Gruppen-Alias, „Gerade trinken X Leute“ (60 Min.), Prost-Button und Push, Plausibilitätsprüfung (max. 2 Spritz in 5 Min.) |
| Extras | Spritz Wrapped (Story und teilbares Bild), Orte und Karte (nur lokal), CSV-Backup, Dark Mode, Widgets 1×1 und 2×2, Schnelleinstellungs-Kachel |

## Projektstruktur

```
lib/
  data/        SQLite (sqflite), Modelle, Einstellungen
  logic/       Statistik, Streaks, Abzeichen (rein, getestet)
  services/    Supabase, Push, Standort, CSV, Native-Bridge
  state/       AppState (ChangeNotifier)
  ui/          Screens & Widgets
android/…/widget/  Homescreen-Widgets + Kachel (Kotlin, schreiben direkt in dieselbe DB)
supabase/      SQL-Schema, Edge Function für Push
docs/          SETUP.md, STORE.md, DATENSCHUTZ.md
```

## Schnellstart

```powershell
flutter test
flutter build apk --release                                   # offline-Version
flutter build apk --release --dart-define-from-file=env.json  # mit Server
```

- **APK an Freunde verteilen** (GitHub Releases + Obtainium, kostenlos): [docs/VERTEILUNG.md](docs/VERTEILUNG.md)
- Server einrichten (Supabase, optional Push): [docs/SETUP.md](docs/SETUP.md)
- Offizielle Stores (aktuell nicht geplant): [docs/STORE.md](docs/STORE.md)

> Release-APKs werden per GitHub Actions gebaut (`.github/workflows/release-apk.yml`),
> lokal nur Debug-Builds (Windows Smart App Control blockiert den AOT-Compiler).
