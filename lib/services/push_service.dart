import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import '../config.dart';

/// Firebase Cloud Messaging für "Prost!"-Benachrichtigungen. Optional:
/// ohne Firebase-Konfiguration bekommt man Prost-Nachrichten nur in der App.
class PushService {
  bool _ready = false;
  bool get available => _ready;

  Future<void> init() async {
    if (!AppConfig.pushConfigured) return;
    try {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: AppConfig.firebaseApiKey,
          appId: AppConfig.firebaseAppId,
          messagingSenderId: AppConfig.firebaseSenderId,
          projectId: AppConfig.firebaseProjectId,
        ),
      );
      _ready = true;
    } catch (_) {
      _ready = false;
    }
  }

  /// Fragt die Berechtigung an und liefert das Geräte-Token.
  Future<String?> enable() async {
    if (!_ready) return null;
    final fm = FirebaseMessaging.instance;
    final settings = await fm.requestPermission();
    if (settings.authorizationStatus == AuthorizationStatus.denied) {
      return null;
    }
    final token = fm.onRegistered.first;
    await fm.register();
    return token.timeout(const Duration(seconds: 20));
  }

  Future<void> disable() async {
    if (!_ready) return;
    await FirebaseMessaging.instance.unregister();
  }

  Stream<String> get tokenRefresh => _ready
      ? FirebaseMessaging.instance.onRegistered
      : const Stream.empty();

  /// Nachrichten, während die App im Vordergrund ist
  Stream<String> get foregroundMessages => _ready
      ? FirebaseMessaging.onMessage
          .map((m) => m.notification?.body ?? m.notification?.title ?? '')
          .where((s) => s.isNotEmpty)
      : const Stream.empty();
}
