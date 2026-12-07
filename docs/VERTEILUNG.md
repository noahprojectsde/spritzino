# Spritzino an Freunde verteilen (ohne App Store)

Kosten: **0 €**. Die APK wird von GitHub Actions in der Cloud gebaut, signiert und als
GitHub-Release veröffentlicht. Lokal geht das nicht, weil Windows Smart App Control den
Flutter-Compiler für Release-Builds blockiert.

## Neue Version veröffentlichen

1. Version in `pubspec.yaml` hochzählen (z. B. `version: 1.1.0+2`) und committen
2. Tag setzen und pushen:
   ```powershell
   git tag v1.1.0
   git push origin v1.1.0
   ```
3. Nach ca. 10 Minuten liegt unter **Releases** die Datei `spritzino-1.1.0.apk`.

Ohne neuen Tag lässt sich ein Test-Build auch manuell starten: **Actions › Release APK › Run workflow**.
Die APK liegt dann als Download unter dem jeweiligen Lauf (Artefakte).

## Installation bei Freunden

**Variante A – Obtainium (empfohlen, mit automatischen Updates)**
1. [Obtainium](https://github.com/ImranR98/Obtainium/releases) installieren
2. *App hinzufügen* → URL des GitHub-Repos einfügen → *Hinzufügen* → *Installieren*
3. Obtainium meldet neue Versionen automatisch

**Variante B – Direkt-Download**
1. Auf dem Handy die Releases-Seite des Repos öffnen → neueste `spritzino-x.y.z.apk` laden
2. Datei öffnen → „Installation aus unbekannten Quellen“ für Browser bzw. Dateimanager erlauben → *Installieren*
3. Für Updates einfach die neue APK genauso installieren. Die Daten bleiben erhalten.

> Updates funktionieren nur, weil alle APKs mit demselben Schlüssel signiert sind
> (`C:\Users\Noah\spritzino-release.jks`, Passwort in `android/key.properties`, Kopie als
> GitHub-Secrets). **Den Keystore sicher aufbewahren!** Wer ihn verliert, kann keine Updates
> mehr veröffentlichen, die sich über die alte Version installieren lassen.

## Andere „Drittanbieter-Stores“ – kurz bewertet

| Store | Kosten | Fazit |
|---|---|---|
| **GitHub Releases + Obtainium** | 0 € | ✅ einfachste Lösung, Updates inklusive |
| F-Droid / IzzyOnDroid | 0 € | nur reine Open-Source-Apps. Firebase-Push wäre ein Ausschlussgrund bzw. „Anti-Feature“ |
| Samsung Galaxy Store | 0 € | Prüfprozess wie im Play Store, nur auf Samsung-Geräten |
| Huawei AppGallery | 0 € | Prüfprozess, sinnvoll nur für Huawei-Nutzer |

Für einen Freundeskreis ist ein Store unnötig: Releases + Obtainium reichen.

## Server-Konfiguration für die Release-APK

Sobald Supabase eingerichtet ist (`docs/SETUP.md`), die Werte als **Repository-Secrets**
hinterlegen (Settings › Secrets and variables › Actions): `SUPABASE_URL`, `SUPABASE_ANON_KEY`,
optional die `FIREBASE_*`-Werte und `PRIVACY_URL`. Ohne diese Secrets entsteht die Offline-Version.
