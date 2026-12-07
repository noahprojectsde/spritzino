import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'config.dart';
import 'data/database.dart';
import 'data/settings.dart';
import 'services/location_service.dart';
import 'services/online_service.dart';
import 'services/push_service.dart';
import 'state/app_state.dart';
import 'theme.dart';
import 'ui/screens/onboarding_screen.dart';
import 'ui/screens/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('de_DE');
  Intl.defaultLocale = 'de_DE';
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  final settings = await Settings.load();
  final online = OnlineService();
  await online.init();
  final push = PushService();
  await push.init();

  final state = AppState(
    settings: settings,
    db: SpritzDatabase(),
    online: online,
    push: push,
    location: LocationService(),
  );
  await state.init();

  runApp(ChangeNotifierProvider.value(value: state, child: const SpritzinoApp()));
}

class SpritzinoApp extends StatelessWidget {
  const SpritzinoApp({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final s = state.settings;
    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: s.themeMode,
      locale: const Locale('de', 'DE'),
      supportedLocales: const [Locale('de', 'DE')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      // flutter_map u. a. nutzen noch package:flutter/material.dart
      // ignore: deprecated_member_use
      builder: (context, child) => MaterialUiCompatibilityBridge(child: child!),
      home: s.onboardingDone && s.ageConfirmed
          ? const Shell()
          : const OnboardingScreen(),
    );
  }
}
