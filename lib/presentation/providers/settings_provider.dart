import 'package:flutter/material.dart';

import '../../data/repositories/settings_repository.dart';

class SettingsProvider extends ChangeNotifier {
  final SettingsRepository _repository;

  SettingsProvider({required SettingsRepository repository})
    : _repository = repository;

  bool _isDarkMode = false;
  String _language = 'en';
  bool _isLoading = false;
  Object? _error;

  bool get isDarkMode => _isDarkMode;
  String get language => _language;
  bool get isLoading => _isLoading;
  Object? get error => _error;

  Future<void> loadSettings() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _isDarkMode = await _repository.getDarkMode();
      _language = await _repository.getLanguage();
    } catch (e) {
      // Keep defaults so the app still opens.
      _error = e;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> setDarkMode(bool value) async {
    final previous = _isDarkMode;
    _isDarkMode = value;
    notifyListeners();
    try {
      await _repository.setDarkMode(value);
    } catch (e) {
      _isDarkMode = previous;
      _error = e;
      notifyListeners();
      rethrow;
    }
  }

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
    await setDarkMode(!_isDarkMode);
  }
}
