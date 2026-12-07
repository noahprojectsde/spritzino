import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config.dart';
import '../../data/settings.dart';
import '../../services/csv_service.dart';
import '../../services/native_bridge.dart';
import '../../services/update_service.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/glass_logo.dart';
import '../widgets/startup_dialogs.dart';
import 'legal_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final set = s.settings;
    final t = Theme.of(context).textTheme;

    Widget header(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
          child: Text(text,
              style: t.titleSmall?.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w800)),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('Einstellungen')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          // ------------------------------------------------ Konto
          if (s.onlineConfigured) ...[
            header('Konto & Multiplayer'),
            if (!s.onlineEnabled)
              ListTile(
                leading: const Icon(Icons.cloud_off),
                title: const Text('Online-Funktionen sind aus'),
                subtitle: const Text('Ranglisten, Gruppen und Live-Zähler aktivieren'),
                trailing: FilledButton(
                    onPressed: s.enableOnline, child: const Text('Aktivieren')),
              )
            else ...[
              if (s.profile != null) ...[
                ListTile(
                  leading: const Icon(Icons.alternate_email),
                  title: Text('@${s.profile!.username}'),
                  subtitle: const Text('Nutzername ändern'),
                  onTap: () async {
                    final n = await promptText(context,
                        title: 'Nutzername',
                        initial: s.profile!.username,
                        maxLength: 20,
                        capitalization: TextCapitalization.none);
                    if (n == null || n.trim() == s.profile!.username) return;
                    final err = await s.updateProfile(username: n);
                    if (context.mounted) showSnack(context, err ?? 'Gespeichert');
                  },
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.public),
                  title: const Text('In globaler Rangliste anzeigen'),
                  subtitle: const Text('Gruppen sehen dich trotzdem'),
                  value: s.profile!.showInGlobal,
                  onChanged: (v) => s.updateProfile(showInGlobal: v),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.notifications_active_outlined),
                  title: const Text('Prost-Benachrichtigungen'),
                  subtitle: Text(s.push.available
                      ? 'Wenn Freunde trinken oder dir zuprosten'
                      : 'Nur in der App (Push nicht konfiguriert)'),
                  value: s.profile!.notifyCheers && set.pushEnabled,
                  onChanged: (v) async {
                    await s.updateProfile(notifyCheers: v);
                    await s.setPushEnabled(v);
                  },
                ),
              ],
              if (s.online.isAnonymous)
                ListTile(
                  leading: const Icon(Icons.shield_outlined),
                  title: const Text('Konto sichern (Google)'),
                  subtitle: const Text(
                      'Ohne Sicherung geht dein Ranglisten-Konto bei Handywechsel oder Neuinstallation verloren'),
                  onTap: () async {
                    final err = await s.linkGoogle();
                    if (err != null && context.mounted) showSnack(context, err);
                  },
                )
              else
                ListTile(
                  leading: const Icon(Icons.verified_user_outlined),
                  title: const Text('Konto gesichert'),
                  subtitle: Text(s.online.email ?? 'mit Google verknüpft'),
                ),
              ListTile(
                leading: s.syncing
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.sync),
                title: const Text('Jetzt synchronisieren'),
                subtitle: Text(s.lastSyncError ??
                    (s.rejectedCount > 0
                        ? '${s.rejectedCount == 1 ? '1 Eintrag zählt' : '${s.rejectedCount} Einträge zählen'} nur lokal (Plausibilitätsprüfung)'
                        : 'Alles aktuell')),
                onTap: () async {
                  await s.syncNow();
                  await s.refreshLive();
                },
              ),
              ListTile(
                leading: const Icon(Icons.cloud_download_outlined),
                title: const Text('Daten vom Server laden'),
                subtitle: const Text('z. B. nach Anmeldung auf einem neuen Gerät'),
                onTap: () async {
                  try {
                    await s.pullFromServer();
                    if (context.mounted) showSnack(context, 'Fertig');
                  } catch (e) {
                    if (context.mounted) showSnack(context, '$e');
                  }
                },
              ),
              ListTile(
                leading: Icon(Icons.person_remove_outlined,
                    color: Theme.of(context).colorScheme.error),
                title: const Text('Online-Konto löschen'),
                subtitle: const Text(
                    'Entfernt Profil, Gruppenmitgliedschaften und alle hochgeladenen Daten. Lokale Daten bleiben.'),
                onTap: () async {
                  final ok = await confirmDialog(context,
                      title: 'Konto endgültig löschen?',
                      message:
                          'Dein Profil und alle Server-Daten werden unwiderruflich gelöscht. Deine Einträge auf diesem Handy bleiben erhalten.',
                      confirm: 'Endgültig löschen',
                      destructive: true);
                  if (!ok) return;
                  final err = await s.deleteAccount();
                  if (context.mounted) showSnack(context, err ?? 'Konto gelöscht');
                },
              ),
            ],
          ],

          // ------------------------------------------------ Zählen
          header('Zählen'),
          ListTile(
            leading: const Icon(Icons.nightlight_outlined),
            title: const Text('Tagesgrenze'),
            subtitle: Text(
                'Ein Spritz vor ${set.dayBoundaryHour}:00 Uhr zählt zum Vortag'),
            trailing: DropdownButton<int>(
              value: set.dayBoundaryHour,
              underline: const SizedBox(),
              items: [
                for (var h = 0; h <= 8; h++)
                  DropdownMenuItem(value: h, child: Text('$h:00'))
              ],
              onChanged: (v) {
                if (v != null) s.setDayBoundary(v);
              },
            ),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.vibration),
            title: const Text('Vibration beim Tippen'),
            value: set.hapticsEnabled,
            onChanged: s.setHaptics,
          ),
          SwitchListTile(
            secondary: const Icon(Icons.place_outlined),
            title: const Text('Ort speichern'),
            subtitle: const Text(
                'Für Karte, Lieblingsort & „Entdecker“-Abzeichen. Bleibt nur auf dem Handy.'),
            value: set.locationEnabled,
            onChanged: (v) async {
              final ok = await s.setLocationEnabled(v);
              if (!ok && context.mounted) {
                showSnack(context, 'Standortberechtigung wurde nicht erteilt.');
              }
            },
          ),

          // ------------------------------------------------ Konsum-Vergleich
          header('Konsum-Vergleich'),
          ListTile(
            leading: const Icon(Icons.euro),
            title: const Text('Preis pro Glas'),
            subtitle: Text(fmtEur(set.pricePerGlass)),
            onTap: () async {
              final v = await promptText(context,
                  title: 'Preis pro Glas (€)',
                  initial: fmt2(set.pricePerGlass),
                  helper: 'Standard: ${fmtEur(Settings.defaultPrice)}');
              final d = double.tryParse((v ?? '').replaceAll(',', '.'));
              if (d != null && d >= 0 && d < 100) s.updateFun(price: d);
            },
          ),
          ListTile(
            leading: const Icon(Icons.local_drink_outlined),
            title: const Text('Menge pro Glas'),
            subtitle: Text('${set.mlPerGlass} ml'),
            onTap: () async {
              final v = await promptText(context,
                  title: 'Menge pro Glas (ml)',
                  initial: '${set.mlPerGlass}',
                  helper: 'Standard: ${Settings.defaultMl} ml');
              final i = int.tryParse(v ?? '');
              if (i != null && i > 0 && i < 2000) s.updateFun(ml: i);
            },
          ),
          ListTile(
            leading: const Icon(Icons.local_fire_department_outlined),
            title: const Text('Kalorien pro Glas'),
            subtitle: Text('${set.kcalPerGlass} kcal'),
            onTap: () async {
              final v = await promptText(context,
                  title: 'Kalorien pro Glas',
                  initial: '${set.kcalPerGlass}',
                  helper: 'Standard: ${Settings.defaultKcal} kcal');
              final i = int.tryParse(v ?? '');
              if (i != null && i >= 0 && i < 2000) s.updateFun(kcal: i);
            },
          ),

          // ------------------------------------------------ Darstellung
          header('Darstellung'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(
                    value: ThemeMode.system,
                    icon: Icon(Icons.brightness_auto),
                    label: Text('System')),
                ButtonSegment(
                    value: ThemeMode.light,
                    icon: Icon(Icons.light_mode),
                    label: Text('Hell')),
                ButtonSegment(
                    value: ThemeMode.dark,
                    icon: Icon(Icons.dark_mode),
                    label: Text('Dunkel')),
              ],
              selected: {set.themeMode},
              onSelectionChanged: (v) => s.setThemeMode(v.first),
            ),
          ),

          // ------------------------------------------------ Homescreen
          header('Homescreen'),
          ListTile(
            leading: const Icon(Icons.widgets_outlined),
            title: const Text('Widget hinzufügen'),
            subtitle: const Text('Zähler, Streak und +1 direkt auf dem Homescreen'),
            onTap: () async {
              final kind = await showModalBottomSheet<bool>(
                context: context,
                showDragHandle: true,
                builder: (ctx) => SafeArea(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    ListTile(
                      leading: const SpritzGlass(size: 36),
                      title: const Text('Klein (1×1)'),
                      subtitle: const Text('Nur der +1-Knopf mit Zähler'),
                      onTap: () => Navigator.pop(ctx, false),
                    ),
                    ListTile(
                      leading: const Icon(Icons.dashboard_customize_outlined),
                      title: const Text('Mittel (2×2)'),
                      subtitle: const Text('Jahreszahl, Streak und +1'),
                      onTap: () => Navigator.pop(ctx, true),
                    ),
                  ]),
                ),
              );
              if (kind == null) return;
              final ok = await NativeBridge.pinWidget(medium: kind);
              if (!ok && context.mounted) {
                showSnack(context,
                    'Dein Launcher unterstützt das nicht direkt – lange auf den Homescreen drücken › Widgets › Spritzino');
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.toggle_on_outlined),
            title: const Text('Schnelleinstellungs-Kachel'),
            subtitle: const Text('+1 Spritz aus der Benachrichtigungsleiste'),
            onTap: () async {
              final ok = await NativeBridge.addTile();
              if (!ok && context.mounted) {
                showSnack(context,
                    'Benachrichtigungsleiste ganz aufziehen › Bearbeiten (Stift) › „+1 Spritz“ hinzufügen');
              }
            },
          ),

          // ------------------------------------------------ Daten
          header('Daten'),
          ListTile(
            leading: const Icon(Icons.upload_file),
            title: const Text('Backup exportieren (CSV)'),
            subtitle: Text(plural(s.drinks.length, 'Eintrag', 'Einträge')),
            onTap: () => CsvService.share(s.drinks),
          ),
          ListTile(
            leading: const Icon(Icons.download_outlined),
            title: const Text('Backup importieren'),
            subtitle: const Text('Doppelte Einträge werden übersprungen'),
            onTap: () async {
              try {
                final text = await CsvService.pick();
                if (text == null) return;
                final n = await s.importCsv(text);
                if (context.mounted) showSnack(context, '${plural(n, 'Eintrag', 'Einträge')} importiert');
              } catch (e) {
                if (context.mounted) showSnack(context, 'Import fehlgeschlagen: $e');
              }
            },
          ),
          ListTile(
            leading: Icon(Icons.delete_forever_outlined,
                color: Theme.of(context).colorScheme.error),
            title: const Text('Alle lokalen Daten löschen'),
            onTap: () async {
              final ok = await confirmDialog(context,
                  title: 'Alle Einträge auf diesem Handy löschen?',
                  message:
                      'Das kann nicht rückgängig gemacht werden. Exportiere vorher ein Backup, wenn du die Daten behalten willst.',
                  confirm: 'Löschen',
                  destructive: true);
              if (ok) await s.wipeLocal();
            },
          ),

          // ------------------------------------------------ Rechtliches
          header('Über'),
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: const Text('Datenschutz'),
            onTap: () => AppConfig.privacyUrl.isNotEmpty
                ? launchUrl(Uri.parse(AppConfig.privacyUrl))
                : Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const LegalScreen())),
          ),
          ListTile(
            leading: const Icon(Icons.favorite_outline),
            title: const Text('Verantwortungsvoll genießen'),
            subtitle: const Text('Infos & Hilfe: kenn-dein-limit.de'),
            onTap: () => launchUrl(Uri.parse('https://www.kenn-dein-limit.de'),
                mode: LaunchMode.externalApplication),
          ),
          ListTile(
            leading: const Icon(Icons.system_update_outlined),
            title: const Text('Nach Updates suchen'),
            onTap: () async {
              final u = await UpdateService.check();
              if (!context.mounted) return;
              if (u != null) {
                await showUpdateDialog(context, u);
              } else {
                showSnack(context, 'Du hast die neueste Version 🍊');
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text(AppConfig.appName),
            subtitle: FutureBuilder<String?>(
              future: NativeBridge.appVersion(),
              builder: (_, v) => Text(
                  '${AppConfig.tagline} · Version ${v.data ?? '–'}'),
            ),
            onTap: () => showLicensePage(
              context: context,
              applicationName: AppConfig.appName,
              applicationIcon: const SpritzGlass(size: 64),
              applicationLegalese:
                  'Spritzino steht in keiner Verbindung zu Markeninhabern von Spirituosen.',
            ),
          ),
        ],
      ),
    );
  }
}
