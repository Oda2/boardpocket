import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:boardpocket/data/repositories/settings_repository.dart';
import 'package:boardpocket/presentation/providers/settings_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Theme mode preference', () {
    test('defaults to light without a saved preference', () async {
      SharedPreferences.setMockInitialValues({});
      expect(await SettingsRepository().getThemeMode(), ThemeMode.light);
      expect(
        SettingsProvider(repository: SettingsRepository()).themeMode,
        ThemeMode.light,
      );
    });

    test('migrates legacy dark=true to explicit dark', () async {
      SharedPreferences.setMockInitialValues({'dark_mode': true});
      final repo = SettingsRepository();
      expect(await repo.getThemeMode(), ThemeMode.dark);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('theme_mode'), 'dark');
      expect(prefs.containsKey('dark_mode'), isFalse);
    });

    test('migrates legacy dark=false to explicit light', () async {
      SharedPreferences.setMockInitialValues({'dark_mode': false});
      expect(await SettingsRepository().getThemeMode(), ThemeMode.light);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('theme_mode'), 'light');
    });

    test('saved system/light/dark selections round-trip', () async {
      SharedPreferences.setMockInitialValues({});
      final provider = SettingsProvider(repository: SettingsRepository());
      for (final mode in ThemeMode.values) {
        await provider.setThemeMode(mode);
        expect(provider.themeMode, mode);
        expect(await SettingsRepository().getThemeMode(), mode);
      }
    });

    test('loadSettings applies migrated preference', () async {
      SharedPreferences.setMockInitialValues({'dark_mode': true});
      final provider = SettingsProvider(repository: SettingsRepository());
      await provider.loadSettings();
      expect(provider.themeMode, ThemeMode.dark);
      expect(provider.isDarkMode, isTrue);
    });
  });
}
