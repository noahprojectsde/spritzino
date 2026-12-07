# Spritzino – Einrichtung

Die App läuft **ohne jede Konfiguration komplett offline** (Zähler, Statistik, Abzeichen,
Widget, Wrapped). Für Ranglisten, Gruppen, den Live-Zähler und Prost-Nachrichten brauchst
du Supabase und optional Firebase.

## 1. Supabase (Backend, kostenlos)

1. Auf <https://supabase.com> ein Konto anlegen → **New project**
   - Region: **Central EU (Frankfurt)** (wichtig für DSGVO)
   - Datenbank-Passwort sicher speichern
2. **SQL Editor** → Inhalt von `supabase/migrations/0001_init.sql` einfügen → **Run**
   (Das Schema wird bei jedem Push automatisch gegen Postgres 17 getestet:
   Workflow „Datenbank-Test“, `supabase/tests/`.)
3. **Authentication → Sign In / Providers**
   - **Allow anonymous sign-ins** aktivieren
   - **Allow manual linking** aktivieren (für „Konto sichern“ mit Google)
4. **Authentication → URL Configuration → Redirect URLs** hinzufügen:
   `de.noahprojects.spritzino://login-callback`
5. **Project Settings → API Keys**: `Project URL` und den **publishable key**
   (`sb_publishable_…`) in `env.json` eintragen (Vorlage: `env.example.json`).

> Free-Tarif: 500 MB Datenbank, 50 000 aktive Nutzer/Monat, 500 000 Edge-Function-Aufrufe.
> Ein Spritz-Eintrag belegt ~100 Byte, das reicht für Millionen Einträge.
> **Achtung:** Free-Projekte pausieren nach 7 Tagen ohne Zugriffe. Mit aktiven Nutzern passiert
> das nicht. Pausierte Projekte kann man im Dashboard mit einem Klick wieder starten.

### Google-Login (optional, empfohlen)

Damit Nutzer ihr Konto bei Handywechsel behalten:

1. <https://console.cloud.google.com> → neues Projekt → **APIs & Dienste → OAuth-Zustimmungsbildschirm** (extern, App-Name „Spritzino“)
2. **Anmeldedaten → OAuth-Client-ID → Webanwendung**
   - Autorisierte Weiterleitungs-URI: `https://DEIN-PROJEKT.supabase.co/auth/v1/callback`
3. Client-ID + Secret in Supabase unter **Authentication → Providers → Google** eintragen.

## 2. Firebase Cloud Messaging (optional, für Push-Nachrichten)

Ohne Firebase funktioniert alles. Prost-Nachrichten erscheinen dann nur, wenn die App geöffnet ist.

1. <https://console.firebase.google.com> → Projekt anlegen (Analytics nicht nötig)
2. **Android-App hinzufügen**, Paketname `de.noahprojects.spritzino`.
   Aus der angezeigten `google-services.json` diese Werte in `env.json` übernehmen:
   - `FIREBASE_API_KEY` = `client[0].api_key[0].current_key`
   - `FIREBASE_APP_ID` = `client[0].client_info.mobilesdk_app_id`
   - `FIREBASE_SENDER_ID` = `project_info.project_number`
   - `FIREBASE_PROJECT_ID` = `project_info.project_id`
3. **Projekteinstellungen → Dienstkonten → Neuen privaten Schlüssel generieren** (JSON-Datei)
4. Edge Function deployen (Supabase CLI, `npm i -g supabase` oder `scoop install supabase`):
   ```powershell
   supabase login
   supabase link --project-ref DEIN-PROJEKT
   supabase secrets set FIREBASE_SERVICE_ACCOUNT="$(Get-Content .\dienstkonto.json -Raw)"
   supabase secrets set WEBHOOK_SECRET=ein-langes-zufaelliges-passwort
   supabase functions deploy notify --no-verify-jwt
   ```
5. Supabase → **Database → Webhooks → Create** (zweimal):
   - Tabelle `drinks`, Event **Insert**, Typ **Supabase Edge Functions** → `notify`,
     HTTP-Header `x-webhook-secret: <dein WEBHOOK_SECRET>`
   - dasselbe für Tabelle `cheers`

### App mit dem Server verbinden

GitHub-Repo → **Settings › Secrets and variables › Actions** → `SUPABASE_URL` und
`SUPABASE_ANON_KEY` anlegen und danach eine neue Version taggen (siehe `docs/VERTEILUNG.md`).
Ab diesem Build zeigt der Tab „Freunde“ die Nutzernamen-Auswahl, die Ranglisten und die Gruppen.

## 3. Bauen

```powershell
flutter build apk --release --dart-define-from-file=env.json
```

Für den Play Store wird ein App Bundle benötigt:

```powershell
flutter build appbundle --release --dart-define-from-file=env.json
```

### Release-Signatur (einmalig)

```powershell
keytool -genkey -v -keystore $env:USERPROFILE\spritzino-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Dann `android/key.properties` anlegen (wird nicht eingecheckt):

```
storeFile=C:/Users/DEIN_NAME/spritzino-upload.jks
storePassword=...
keyAlias=upload
keyPassword=...
```

**Keystore und Passwörter gut sichern.** Mit Play App Signing kann Google den Upload-Schlüssel
zwar zurücksetzen, das dauert aber.

## 4. iOS (später)

Der Flutter-Code ist plattformunabhängig. Für iOS fehlen noch:
- ein Mac mit Xcode (oder ein Cloud-Build wie Codemagic)
- das Homescreen-Widget als WidgetKit-Extension (Swift) mit App-Group-Zugriff auf die Datenbank
- ein APNs-Schlüssel in Firebase für Push-Nachrichten
- `CFBundleURLSchemes` für `de.noahprojects.spritzino` (Google-Login-Rücksprung)
