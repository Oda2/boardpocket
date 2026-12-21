import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsRepository {
  static const String _darkModeKey = 'dark_mode';
  static const String _themeModeKey = 'theme_mode';
  static const String _languageKey = 'language';
  static const String _userNameKey = 'user_name';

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

  Future<String> getLanguage() async {
    final prefs = await _preferences;
    return prefs.getString(_languageKey) ?? 'en';
  }

  Future<void> setLanguage(String value) async {
    final prefs = await _preferences;
    await prefs.setString(_languageKey, value);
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
}
