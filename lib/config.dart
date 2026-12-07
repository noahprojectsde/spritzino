/// Build-Konfiguration. Werte kommen per
/// `flutter build apk --dart-define-from-file=env.json` (siehe env.example.json).
/// Fehlen sie, läuft die App komplett offline (ohne Ranglisten/Gruppen).
class AppConfig {
  static const appName = 'Spritzino';
  static const tagline = 'Dein Spritz-Jahr in Zahlen';

  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  /// Optional: Firebase Cloud Messaging für Prost-Push-Nachrichten.
  static const firebaseApiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const firebaseAppId = String.fromEnvironment('FIREBASE_APP_ID');
  static const firebaseSenderId = String.fromEnvironment('FIREBASE_SENDER_ID');
  static const firebaseProjectId = String.fromEnvironment('FIREBASE_PROJECT_ID');

  /// Link zur gehosteten Datenschutzerklärung (Pflicht für den Play Store).
  static const privacyUrl = String.fromEnvironment('PRIVACY_URL');

  static const oauthRedirect = 'de.noahprojects.spritzino://login-callback';

  static bool get onlineConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  static bool get pushConfigured =>
      onlineConfigured &&
      firebaseApiKey.isNotEmpty &&
      firebaseAppId.isNotEmpty &&
      firebaseSenderId.isNotEmpty &&
      firebaseProjectId.isNotEmpty;

  // Regeln, die identisch auch auf dem Server gelten
  static const rateLimitCount = 2;
  static const rateLimitWindow = Duration(minutes: 5);
  static const maxBackfill = Duration(days: 3);
  static const drinkingNowWindow = Duration(minutes: 60);
}
