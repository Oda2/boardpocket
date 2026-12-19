import 'package:flutter/material.dart';

import '../../data/repositories/settings_repository.dart';

class SettingsProvider extends ChangeNotifier {
  final SettingsRepository _repository;

  SettingsProvider({required SettingsRepository repository})
    : _repository = repository;

  ThemeMode _themeMode = ThemeMode.system;
  String _language = 'en';
  bool _isLoading = false;
  Object? _error;

  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;
  String get language => _language;
  bool get isLoading => _isLoading;
  Object? get error => _error;

  Future<void> loadSettings() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _themeMode = await _repository.getThemeMode();
      _language = await _repository.getLanguage();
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

  Future<void> toggleDarkMode() async {
    await setDarkMode(!isDarkMode);
  }
}
