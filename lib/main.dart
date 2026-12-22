import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'core/components/app_loading.dart';
import 'core/components/app_shell.dart';
import 'core/theme/theme.dart';
import 'core/i18n/i18n.dart';
import 'core/services/analytics_service.dart';
import 'core/di/dependency_injection.dart';
import 'presentation/providers/providers.dart';
import 'router/router.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await AnalyticsService().init();
  } catch (_) {
    // Analytics must never block startup.
  }
  try {
    await DependencyInjection().init();
  } catch (_) {
    // Providers fall back to defaults; load errors surface in state.
  }
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Single source of truth for the provider list, so a new provider cannot
    // be forgotten here.
    return MultiProvider(
      providers: getProviders(),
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
