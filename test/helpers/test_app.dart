/// Shared test app shell (P2-10): every widget test pumps inside a
/// `MaterialApp` carrying the app's localization delegates, the
/// supported locales and an explicit locale, instead of relying on
/// the test environment's implicit locale.
///
/// The default locale is `en` — what a delegate-less `MaterialApp`
/// resolved to before — so existing text asserts keep meaning the
/// same thing; pass `locale: const Locale('pt')` (or `'es'`) when a
/// test wants another language.
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/core/theme/app_theme.dart';

/// The delegates the real app registers (`AppWithSettings`), in the
/// same order.
const List<LocalizationsDelegate<dynamic>> testLocalizationsDelegates = [
  AppLocalizations.delegate,
  GlobalMaterialLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
  GlobalCupertinoLocalizations.delegate,
];

/// Locales the app ships translations for.
const List<Locale> testSupportedLocales = [
  Locale('en'),
  Locale('pt'),
  Locale('es'),
];

/// Explicit default locale for tests (see library doc).
const Locale testLocale = Locale('en');

/// Wraps [child] in a localized `MaterialApp`. [child] becomes the
/// home directly; pass `scaffold: true` for bare components that
/// need a `Scaffold` ancestor. [providers] wraps the app when a
/// screen reads providers (e.g. a `MultiProvider` builder).
Widget wrapTestApp(
  Widget child, {
  Locale locale = testLocale,
  ThemeData? theme,
  bool scaffold = false,
  Widget Function(Widget app)? providers,
}) {
  final app = MaterialApp(
    locale: locale,
    supportedLocales: testSupportedLocales,
    localizationsDelegates: testLocalizationsDelegates,
    theme: theme ?? AppTheme.lightTheme,
    home: scaffold ? Scaffold(body: child) : child,
  );
  return providers == null ? app : providers(app);
}

/// `tester.pumpWidget(wrapTestApp(...))` in one call.
Future<void> pumpTestApp(
  WidgetTester tester,
  Widget child, {
  Locale locale = testLocale,
  ThemeData? theme,
  bool scaffold = false,
  Widget Function(Widget app)? providers,
}) {
  return tester.pumpWidget(
    wrapTestApp(
      child,
      locale: locale,
      theme: theme,
      scaffold: scaffold,
      providers: providers,
    ),
  );
}
