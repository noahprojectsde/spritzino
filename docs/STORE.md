# Veröffentlichung

## Kosten

| Store | Kosten | Hinweise |
|---|---|---|
| Google Play | **25 US$ einmalig** | Identitätsprüfung. Neue private Konten müssen vor dem Release einen **geschlossenen Test mit mindestens 12 Testern über 14 Tage** durchführen. |
| Apple App Store | **99 US$ pro Jahr** (Apple Developer Program) | Für den Build ist ein Mac mit Xcode nötig (oder ein Cloud-Build-Dienst). Ohne Mitgliedschaft verschwindet die App aus dem Store. |
| Supabase | 0 € (Free-Tarif) | siehe SETUP.md |
| Firebase Cloud Messaging | 0 € | |

## Google Play – Ablauf

1. Entwicklerkonto auf <https://play.google.com/console> anlegen (privat), 25 $ bezahlen, Identität bestätigen
2. **App erstellen**: Name „Spritzino – Spritz-Zähler“, Sprache Deutsch, App, kostenlos
3. **Datenschutzerklärung** öffentlich hosten (Vorlage `docs/DATENSCHUTZ.md`, z. B. als GitHub Page)
   und die URL im Play Store sowie als `PRIVACY_URL` in `env.json` eintragen
4. **Inhaltseinstufung (IARC)**: Fragebogen ehrlich ausfüllen. Es gibt Alkohol-Bezüge, aber kein Glücksspiel und keine Gewalt.
   Erwartbares Ergebnis: USK 16/18 bzw. PEGI 16/18.
5. **Zielgruppe**: nur **18+**
6. **Datensicherheit** (Data safety):
   - Erhoben: *Personenbezogene Kennungen → Nutzername*, *App-Aktivität → Interaktionen* (Spritz-Zeitpunkte),
     *Geräte-IDs* (Push-Token), optional *E-Mail-Adresse* (Google-Konto)
   - Zweck: App-Funktionalität. Keine Weitergabe an Dritte, keine Werbung
   - Verschlüsselt übertragen: ja. Löschung: in der App (Einstellungen › Online-Konto löschen)
   - **Standort: wird nicht erhoben**, weil er das Gerät nie verlässt
7. **Interner Test** → **Geschlossener Test** (12+ Tester, 14 Tage) → **Produktion**
8. App Bundle hochladen: `build/app/outputs/bundle/release/app-release.aab`

## Store-Eintrag

**Kurzbeschreibung (max. 80 Zeichen)**
> Zähl deine Spritz, knack Streaks & Abzeichen und miss dich mit Freunden 🍊

**Vollständige Beschreibung**
> Ein Tipp – ein Spritz. Spritzino zählt jeden Spritz, den du in diesem Jahr genießt, und macht daraus einen sommerlichen Wettbewerb.
>
> 🍊 **Jahreszähler**: der große +1-Knopf. Am 1. Januar beginnt alles von vorn, dein Archiv bleibt erhalten.
> 📊 **Statistik**: Durchschnitt pro Tag, die letzten 30 Tage, ein Graph in Glasmengen mit frei wählbarem Zeitraum, Kalender-Heatmap, Lieblingswochentag und -uhrzeit
> 🔥 **Streaks & Abzeichen**: Tages- und Wochen-Streaks in Bronze, Silber, Gold und Platin, Meilensteine und Spezialabzeichen wie „Aperitivo-Time“ oder „Silvester-Spritz“
> 👑 **Ränge**: vom Prosecco-Praktikanten bis zur Orange Legend
> 🏆 **Ranglisten**: global und in privaten Gruppen mit Einladungscode und eigenem Gruppen-Alias
> 🥂 **Live**: Sieh, wie viele gerade einen Spritz trinken, und proste Freunden zu
> 🎁 **Spritz Wrapped**: dein Jahresrückblick zum Teilen
> 📱 **Widget & Schnelleinstellungen**: +1 direkt vom Homescreen
> 📍 Optional: deine Lieblings-Spritz-Orte auf der Karte. Orte bleiben auf deinem Handy.
>
> Nur für Erwachsene ab 18. Bitte genieße verantwortungsvoll.

**Kategorie**: Lifestyle · **Tags**: Getränke, Tracker, Freunde

**Grafiken**: App-Icon 512×512 (`store/icon-512.png`), Feature-Grafik 1024×500
(`store/feature-1024x500.png`), mindestens 2 Smartphone-Screenshots.

## Marken-Hinweis

„Aperol“ ist eine eingetragene Marke der Campari-Gruppe. Name, Logo und Store-Texte
verwenden deshalb bewusst den Gattungsbegriff „Spritz“ und kein Markenlogo. Markennamen im
App-Namen oder Icon führen bei Google und Apple häufig zur Ablehnung oder zu
Abmahnungen.
