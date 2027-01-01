import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/i18n/app_localizations.dart';

class SettingsRepository {
  /// [systemLocales] is injectable for tests; by default the
  /// device locales in the user's preference order.
  SettingsRepository({List<Locale> Function()? systemLocales})
    : _systemLocales =
          systemLocales ?? (() => ui.PlatformDispatcher.instance.locales);

  final List<Locale> Function() _systemLocales;

  static const String _darkModeKey = 'dark_mode';
  static const String _themeModeKey = 'theme_mode';
  static const String _languageKey = 'language';
  static const String _userNameKey = 'user_name';
  static const String _ludopediaTokenKey = 'ludopedia_access_token';
  static const String _ludopediaPlaySyncKey = 'ludopedia_play_sync';

  /// Resolves the app language (P1-38): a saved supported
  /// preference wins; otherwise the first supported system locale
  /// (so a pt-BR phone starts in Portuguese, not English);
  /// otherwise English. Saved values are normalized (`pt-BR` →
  /// `pt`) and an unsupported saved value falls through to the
  /// system instead of forcing an untranslated locale.
  static String resolveLanguage({
    String? saved,
    required List<Locale> systemLocales,
  }) {
    final savedCode = _supportedCode(saved);
    if (savedCode != null) return savedCode;
    for (final locale in systemLocales) {
      final code = _supportedCode(locale.languageCode);
      if (code != null) return code;
    }
    return 'en';
  }

  static String? _supportedCode(String? value) {
    if (value == null) return null;
    final code = value.trim().toLowerCase().split(RegExp('[-_]')).first;
    return AppLocalizations.supportedLanguageCodes.contains(code) ? code : null;
  }

  SharedPreferences? _prefs;

  Future<SharedPreferences> get _preferences async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }

  /// Theme preference. Without a saved choice the app defaults to light.
  /// A legacy boolean `dark_mode` choice migrates to explicit light/dark.
  Future<ThemeMode> getThemeMode() async {
    final prefs = await _preferences;
    switch (prefs.getString(_themeModeKey)) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      case 'system':
        return ThemeMode.system;
    }
    final legacy = prefs.getBool(_darkModeKey);
    if (legacy != null) {
      final migrated = legacy ? ThemeMode.dark : ThemeMode.light;
      await setThemeMode(migrated);
      return migrated;
    }
    return ThemeMode.light;
  }

  Future<void> setThemeMode(ThemeMode value) async {
    final prefs = await _preferences;
    await prefs.setString(_themeModeKey, value.name);
    await prefs.remove(_darkModeKey);
  }

  Future<bool> getDarkMode() async => await getThemeMode() == ThemeMode.dark;

  Future<void> setDarkMode(bool value) =>
      setThemeMode(value ? ThemeMode.dark : ThemeMode.light);

  /// Saved language, or the system language when the user never
  /// chose one (P1-38). The system-derived value is deliberately
  /// not persisted: changing the device language later still
  /// applies until the user picks a language in Settings.
  Future<String> getLanguage() async {
    final prefs = await _preferences;
    return resolveLanguage(
      saved: prefs.getString(_languageKey),
      systemLocales: _systemLocales(),
    );
  }

  Future<void> setLanguage(String value) async {
    final prefs = await _preferences;
    await prefs.setString(
      _languageKey,
      _supportedCode(value) ?? value.trim().toLowerCase(),
    );
  }

  /// Display name chosen by the user. Empty when never set (or
  /// cleared): the UI then shows the localized generic name. There is
  /// deliberately no device-name or random default.
  Future<String> getUserName() async {
    final prefs = await _preferences;
    return prefs.getString(_userNameKey)?.trim() ?? '';
  }

  Future<void> setUserName(String value) async {
    final prefs = await _preferences;
    final name = value.trim();
    if (name.isEmpty) {
      await prefs.remove(_userNameKey);
    } else {
      await prefs.setString(_userNameKey, name);
    }
  }

  /// Ludopedia API access_token pasted by the user in Settings.
  /// Stored only on this device (never in backups, never embedded
  /// in the app); empty means the integration is off.
  Future<String> getLudopediaToken() async {
    final prefs = await _preferences;
    return prefs.getString(_ludopediaTokenKey)?.trim() ?? '';
  }

  Future<void> setLudopediaToken(String value) async {
    final prefs = await _preferences;
    final token = value.trim();
    if (token.isEmpty) {
      await prefs.remove(_ludopediaTokenKey);
      // Never leave play sharing enabled without a connected account.
      await prefs.remove(_ludopediaPlaySyncKey);
    } else {
      await prefs.setString(_ludopediaTokenKey, token);
    }
  }

  /// Whether recorded plays should be sent to Ludopedia. Opt-in and
  /// off by default: only an explicit user choice enables it.
  Future<bool> getLudopediaPlaySyncEnabled() async {
    final prefs = await _preferences;
    return prefs.getBool(_ludopediaPlaySyncKey) ?? false;
  }

  Future<void> setLudopediaPlaySyncEnabled(bool value) async {
    final prefs = await _preferences;
    if (value) {
      await prefs.setBool(_ludopediaPlaySyncKey, true);
    } else {
      await prefs.remove(_ludopediaPlaySyncKey);
    }
  }
}
