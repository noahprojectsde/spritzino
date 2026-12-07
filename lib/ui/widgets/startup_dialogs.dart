import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/update_service.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../screens/wrapped_screen.dart';

/// Hinweise beim App-Start: zuerst Wrapped (Dezember), dann ein mögliches Update.
Future<void> runStartupDialogs(BuildContext context) async {
  final s = context.read<AppState>();
  if (s.shouldAnnounceWrapped) {
    s.markWrappedAnnounced();
    await showWrappedAnnouncement(context, s.wrappedYear!);
  }
  if (!context.mounted) return;
  final last = s.settings.lastUpdatePrompt;
  if (DateTime.now().difference(last) < const Duration(hours: 20)) return;
  final update = await UpdateService.check();
  if (update == null || !context.mounted) return;
  s.settings.lastUpdatePrompt = DateTime.now();
  await showUpdateDialog(context, update);
}

Future<void> showWrappedAnnouncement(BuildContext context, int year) {
  return showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Center(child: Text('🎁', style: TextStyle(fontSize: 56))),
      title: const Text('Dein Spritz-Wrapped ist da!',
          textAlign: TextAlign.center),
      content: Text(
        'Dein Spritz-Jahr $year im Rückblick: Zahlen, Rekorde und '
        'Lieblingstage. Nur im Dezember verfügbar.',
        textAlign: TextAlign.center,
      ),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx), child: const Text('Später')),
        FilledButton(
          onPressed: () {
            Navigator.pop(ctx);
            Navigator.push(context,
                MaterialPageRoute(builder: (_) => WrappedScreen(year: year)));
          },
          child: const Text('Jetzt ansehen'),
        ),
      ],
    ),
  );
}

Future<void> showUpdateDialog(BuildContext context, AppUpdate u) {
  return showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.system_update, size: 40, color: SpritzColors.orange),
      title: const Text('Update verfügbar'),
      content: Text(
        'Version ${u.version} ist da (installiert: ${u.current}).\n\n'
        'Nach dem Herunterladen die APK öffnen und installieren. '
        'Deine Daten bleiben erhalten.',
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx), child: const Text('Später')),
        FilledButton(
          onPressed: () {
            Navigator.pop(ctx);
            launchUrl(Uri.parse(u.downloadUrl),
                mode: LaunchMode.externalApplication);
          },
          child: const Text('Herunterladen'),
        ),
      ],
    ),
  );
}
