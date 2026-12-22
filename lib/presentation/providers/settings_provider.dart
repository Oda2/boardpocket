import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../data/repositories/settings_repository.dart';

class SettingsProvider extends ChangeNotifier {
  final SettingsRepository _repository;

  SettingsProvider({required SettingsRepository repository})
    : _repository = repository;

  ThemeMode _themeMode = ThemeMode.light;

  /// Starts from the system language (P1-38) so the first frame is
  /// already localized; [loadSettings] then applies the saved
  /// preference when there is one.
  String _language = SettingsRepository.resolveLanguage(
    systemLocales: ui.PlatformDispatcher.instance.locales,
  );
  String _userName = '';
  bool _isLoading = false;
  Object? _error;

  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;
  String get language => _language;

  /// Name chosen by the user; empty means "use the localized generic
  /// name" (no device/random default).
  String get userName => _userName;
  bool get isLoading => _isLoading;
  Object? get error => _error;

  Future<void> loadSettings() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _themeMode = await _repository.getThemeMode();
      _language = await _repository.getLanguage();
      _userName = await _repository.getUserName();
    } catch (e) {
      // Keep defaults so the app still opens.
      _error = e;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> setThemeMode(ThemeMode value) async {
    final previous = _themeMode;
    _themeMode = value;
    notifyListeners();
    try {
      await _repository.setThemeMode(value);
    } catch (e) {
      _themeMode = previous;
      _error = e;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> setDarkMode(bool value) =>
      setThemeMode(value ? ThemeMode.dark : ThemeMode.light);

  Future<void> setLanguage(String value) async {
    final previous = _language;
    _language = value;
    notifyListeners();
    try {
      await _repository.setLanguage(value);
    } catch (e) {
      _language = previous;
      _error = e;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> setUserName(String value) async {
    final previous = _userName;
    _userName = value.trim();
    notifyListeners();
    try {
      await _repository.setUserName(value);
    } catch (e) {
      _userName = previous;
      _error = e;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> toggleDarkMode() async {
    await setDarkMode(!isDarkMode);
  }
}
