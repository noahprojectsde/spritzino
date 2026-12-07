import 'package:material_ui/material_ui.dart';

/// Farbwelt: Spritz-Orange, Mittelmeer-Türkis, Sonnengelb, Terrakotta,
/// cremiger Sommerhintergrund.
class SpritzColors {
  static const orange = Color(0xFFF26A1B);
  static const orangeDeep = Color(0xFFD9480F);
  static const orangeLight = Color(0xFFFF9F4A);
  static const sun = Color(0xFFF6C344);
  static const sea = Color(0xFF0E7C86);
  static const terracotta = Color(0xFFC8553D);
  static const cream = Color(0xFFFFF7EE);
  static const espresso = Color(0xFF1C130F);

  static const bronze = Color(0xFFB87333);
  static const silver = Color(0xFF9EA7B0);
  static const gold = Color(0xFFE2B007);
  static const platinum = Color(0xFF6FC3D0);
  static const special = Color(0xFF9B59B6);

  static const spritzGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFA24C), orange, orangeDeep],
  );
}

const _headlineFamily = 'Playfair';

TextStyle playfair(double size, {Color? color, double weight = 700}) =>
    TextStyle(
      fontFamily: _headlineFamily,
      fontSize: size,
      color: color,
      fontVariations: [FontVariation('wght', weight)],
      fontFeatures: const [FontFeature.liningFigures()],
      fontWeight: weight >= 600 ? FontWeight.w700 : FontWeight.w400,
    );

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: SpritzColors.orange,
    brightness: brightness,
    primary: dark ? SpritzColors.orangeLight : SpritzColors.orange,
    secondary: SpritzColors.sea,
    tertiary: SpritzColors.sun,
    surface: dark ? SpritzColors.espresso : SpritzColors.cream,
  );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    brightness: brightness,
    scaffoldBackgroundColor: scheme.surface,
  );
  TextStyle? head(TextStyle? s) => s?.copyWith(
        fontFamily: _headlineFamily,
        fontVariations: const [FontVariation('wght', 700)],
        fontFeatures: const [FontFeature.liningFigures()],
      );
  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      displayLarge: head(base.textTheme.displayLarge),
      displayMedium: head(base.textTheme.displayMedium),
      displaySmall: head(base.textTheme.displaySmall),
      headlineLarge: head(base.textTheme.headlineLarge),
      headlineMedium: head(base.textTheme.headlineMedium),
      headlineSmall: head(base.textTheme.headlineSmall),
      titleLarge: head(base.textTheme.titleLarge),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: playfair(24, color: scheme.onSurface),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: dark ? const Color(0xFF2A1E18) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      margin: EdgeInsets.zero,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: dark ? const Color(0xFF241914) : Colors.white,
      indicatorColor: scheme.primary.withValues(alpha: 0.18),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
