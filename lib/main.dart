import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:provider/provider.dart';

import 'core/components/app_loading.dart';
import 'core/components/app_shell.dart';
import 'core/theme/theme.dart';
import 'core/i18n/i18n.dart';
import 'core/services/analytics_service.dart';
import 'core/di/dependency_injection.dart';
import 'data/database/platform_database.dart';
import 'presentation/providers/providers.dart';
import 'presentation/screens/startup_error_screen.dart';
import 'router/router.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await configurePlatformDatabase();
  runApp(await bootstrapApp());
}

/// P1-43: initialize dependencies and return the app to run.
///
/// A DI failure used to be swallowed here and then crash inside
/// getProviders() on a null check. Now it fails early with a localized
/// error screen and a retry that re-runs this bootstrap; the user's
/// data is untouched either way. Analytics still never blocks startup.
///
/// P2-08: the local error handlers are installed first, before DI,
/// so a startup failure is captured in the device log too (log
/// only — no telemetry, no network).
Future<Widget> bootstrapApp({Future<void> Function()? initDependencies}) async {
  try {
    await AnalyticsService().init();
  } catch (_) {
    // Analytics must never block startup.
  }
  try {
    await (initDependencies ?? DependencyInjection().init)();
    if (!DependencyInjection().isReady) {
      throw StateError('DependencyInjection.init() did not complete.');
    }
  } catch (error, stack) {
    debugPrint('[Startup] Dependency injection failed: $error\n$stack');
    return StartupErrorApp(
      onRetry: () async =>
          runApp(await bootstrapApp(initDependencies: initDependencies)),
    );
  }
  // Leftovers: preload the saved settings before the first frame.
  // Creating the provider lazily in getProviders() meant the splash
  // rendered light (the default) and flipped dark once loadSettings
  // landed; awaiting it here makes frame one already dark/localized.
  final settingsProvider = SettingsProvider(
    repository: DependencyInjection().settingsRepository!,
  );
  await settingsProvider.loadSettings();
  return MyApp(settingsProvider: settingsProvider);
}

/// Minimal app shell for the startup error, with the same theme,
/// locales and delegates as the real app so the message is localized.
class StartupErrorApp extends StatelessWidget {
  const StartupErrorApp({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BoardPocket',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      supportedLocales: AppWithSettings.supportedLocales,
      localizationsDelegates: AppWithSettings.localizationsDelegates,
      home: StartupErrorScreen(onRetry: onRetry),
      builder: (context, child) => AppShell(child: child ?? const SizedBox()),
    );
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, this.settingsProvider});

  /// Preloaded by [bootstrapApp] so the first frame already uses the
  /// saved theme/locale instead of flashing the light default.
  final SettingsProvider? settingsProvider;

  @override
  Widget build(BuildContext context) {
    // Single source of truth for the provider list, so a new provider cannot
    // be forgotten here.
    return MultiProvider(
      providers: getProviders(settingsProvider: settingsProvider),
      child: const AppWithSettings(),
    );
  }
}

class AppWithSettings extends StatelessWidget {
  const AppWithSettings({super.key});

  static const supportedLocales = [Locale('en'), Locale('pt'), Locale('es')];

  static const localizationsDelegates = [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ];

  @override
  Widget build(BuildContext context) {
    final settingsProvider = context.watch<SettingsProvider>();

    // P1-36: the loading splash shares the full app configuration
    // (dark theme + theme mode, locale and delegates) instead of a
    // light-only, delegate-less MaterialApp: once the saved mode is
    // known the splash already renders in it (and in the saved
    // locale), instead of always starting light without delegates.
    if (settingsProvider.isLoading) {
      return MaterialApp(
        title: 'BoardPocket',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: settingsProvider.themeMode,
        locale: Locale(settingsProvider.language),
        supportedLocales: supportedLocales,
        localizationsDelegates: localizationsDelegates,
        home: const Scaffold(body: Center(child: AppLoading())),
        builder: (context, child) => AppShell(child: child ?? const SizedBox()),
      );
    }

    return MaterialApp.router(
      title: 'BoardPocket',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: settingsProvider.themeMode,
      locale: Locale(settingsProvider.language),
      supportedLocales: supportedLocales,
      localizationsDelegates: localizationsDelegates,
      routerConfig: appRouter,
      // Phone-width column on wide screens (web/desktop), matching the
      // approved mockup proportions instead of stretching edge to edge.
      builder: (context, child) => AppShell(child: child ?? const SizedBox()),
    );
  }
}
