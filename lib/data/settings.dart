import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

/// Nutzer-Einstellungen (lokal).
class Settings {
  Settings._(this._p);
  final SharedPreferences _p;

  static Future<Settings> load() async =>
      Settings._(await SharedPreferences.getInstance());

  // Standardwerte für den Konsum-Vergleich
  static const defaultPrice = 8.50; // € pro Glas, Ø Bar/Restaurant DE 2026
  static const defaultMl = 280; // ml pro Glas inkl. Eis
  static const defaultKcal = 170; // kcal pro Glas
  static const defaultBoundary = 5; // Tagesgrenze 5 Uhr

  bool get ageConfirmed => _p.getBool('ageConfirmed') ?? false;
  set ageConfirmed(bool v) => _p.setBool('ageConfirmed', v);

  bool get onboardingDone => _p.getBool('onboardingDone') ?? false;
  set onboardingDone(bool v) => _p.setBool('onboardingDone', v);

  /// Nutzer hat sich bewusst gegen Online-Funktionen entschieden
  bool get offlineOnly => _p.getBool('offlineOnly') ?? false;
  set offlineOnly(bool v) => _p.setBool('offlineOnly', v);

  int get dayBoundaryHour => _p.getInt('dayBoundaryHour') ?? defaultBoundary;
  set dayBoundaryHour(int v) => _p.setInt('dayBoundaryHour', v);

  double get pricePerGlass => _p.getDouble('pricePerGlass') ?? defaultPrice;
  set pricePerGlass(double v) => _p.setDouble('pricePerGlass', v);

  int get mlPerGlass => _p.getInt('mlPerGlass') ?? defaultMl;
  set mlPerGlass(int v) => _p.setInt('mlPerGlass', v);

  int get kcalPerGlass => _p.getInt('kcalPerGlass') ?? defaultKcal;
  set kcalPerGlass(int v) => _p.setInt('kcalPerGlass', v);

  ThemeMode get themeMode =>
      ThemeMode.values[(_p.getInt('themeMode') ?? 0).clamp(0, 2)];
  set themeMode(ThemeMode m) => _p.setInt('themeMode', m.index);

  bool get locationEnabled => _p.getBool('locationEnabled') ?? false;
  set locationEnabled(bool v) => _p.setBool('locationEnabled', v);

  bool get pushEnabled => _p.getBool('pushEnabled') ?? true;
  set pushEnabled(bool v) => _p.setBool('pushEnabled', v);

  bool get hapticsEnabled => _p.getBool('haptics') ?? true;
  set hapticsEnabled(bool v) => _p.setBool('haptics', v);

  /// Bereits angezeigte Abzeichen ("id@jahr")
  Set<String> get seenBadges => (_p.getStringList('seenBadges') ?? []).toSet();
  set seenBadges(Set<String> v) => _p.setStringList('seenBadges', v.toList());

  bool get badgesInitialized => _p.getBool('badgesInitialized') ?? false;
  set badgesInitialized(bool v) => _p.setBool('badgesInitialized', v);

  /// Tage (yyyy-MM-dd), an denen beim Eintragen ein Freund gleichzeitig trank
  Set<String> get cheersDays => (_p.getStringList('cheersDays') ?? []).toSet();
  set cheersDays(Set<String> v) => _p.setStringList('cheersDays', v.toList());

  DateTime get lastCheersCheck => DateTime.fromMillisecondsSinceEpoch(
      _p.getInt('lastCheersCheck') ??
          DateTime.now().millisecondsSinceEpoch);
  set lastCheersCheck(DateTime v) =>
      _p.setInt('lastCheersCheck', v.millisecondsSinceEpoch);

  /// Jahr, für das Wrapped schon automatisch gezeigt wurde
  int get wrappedShownYear => _p.getInt('wrappedShownYear') ?? 0;
  set wrappedShownYear(int v) => _p.setInt('wrappedShownYear', v);

  /// Wann zuletzt ein Update angeboten wurde (höchstens einmal pro Tag fragen)
  DateTime get lastUpdatePrompt =>
      DateTime.fromMillisecondsSinceEpoch(_p.getInt('lastUpdatePrompt') ?? 0);
  set lastUpdatePrompt(DateTime v) =>
      _p.setInt('lastUpdatePrompt', v.millisecondsSinceEpoch);

  Future<void> clear() => _p.clear();
}
