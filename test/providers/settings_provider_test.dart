import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:boardpocket/presentation/providers/settings_provider.dart';
import 'package:boardpocket/data/repositories/settings_repository.dart';

class MockSettingsRepository implements SettingsRepository {
  String ludopediaToken = '';
  bool failLudopediaToken = false;
  bool failPlaySync = false;
  @override
  Future<String> getLudopediaToken() async => ludopediaToken;
  @override
  Future<void> setLudopediaToken(String value) async {
    if (failLudopediaToken) throw StateError('token');
    ludopediaToken = value.trim();
  }

  bool _isDarkMode = true;
  String _language = 'en';
  String userName = '';

  @override
  Future<ThemeMode> getThemeMode() async =>
      _isDarkMode ? ThemeMode.dark : ThemeMode.light;

  @override
  Future<void> setThemeMode(ThemeMode value) async {
    _isDarkMode = value == ThemeMode.dark;
  }

  @override
  Future<bool> getDarkMode() async => _isDarkMode;

  @override
  Future<void> setDarkMode(bool value) async {
    _isDarkMode = value;
  }

  @override
  Future<String> getLanguage() async => _language;

  @override
  Future<void> setLanguage(String value) async {
    _language = value;
  }

  @override
  Future<String> getUserName() async => userName;
  @override
  Future<void> setUserName(String value) async => userName = value.trim();

  bool ludopediaPlaySyncEnabled = false;
  @override
  Future<bool> getLudopediaPlaySyncEnabled() async => ludopediaPlaySyncEnabled;
  @override
  Future<void> setLudopediaPlaySyncEnabled(bool value) async {
    if (failPlaySync) throw StateError('play sync');
    ludopediaPlaySyncEnabled = value;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SettingsProvider', () {
    late SettingsProvider settingsProvider;
    late MockSettingsRepository mockRepository;

    setUp(() async {
      mockRepository = MockSettingsRepository();
      settingsProvider = SettingsProvider(repository: mockRepository);
    });

    test('should default to light theme', () {
      expect(settingsProvider.themeMode, ThemeMode.light);
    });

    test('should have default language as en', () {
      expect(settingsProvider.language, 'en');
    });

    test('should not be loading initially', () {
      expect(settingsProvider.isLoading, false);
    });

    test('should set dark mode value', () async {
      await settingsProvider.setDarkMode(false);
      expect(settingsProvider.isDarkMode, false);
    });

    test('should toggle dark mode', () async {
      expect(settingsProvider.isDarkMode, false);
      await settingsProvider.toggleDarkMode();
      expect(settingsProvider.isDarkMode, true);
      await settingsProvider.toggleDarkMode();
      expect(settingsProvider.isDarkMode, false);
    });

    test('should set language value', () async {
      await settingsProvider.setLanguage('pt');
      expect(settingsProvider.language, 'pt');
    });

    test('should notify listeners when dark mode changes', () async {
      bool notified = false;
      settingsProvider.addListener(() {
        notified = true;
      });

      await settingsProvider.setDarkMode(false);

      expect(notified, true);
    });

    test('should notify listeners when language changes', () async {
      bool notified = false;
      settingsProvider.addListener(() {
        notified = true;
      });

      await settingsProvider.setLanguage('es');

      expect(notified, true);
    });

    test('ludopedia play sync defaults off and loads saved choice', () async {
      expect(settingsProvider.ludopediaPlaySyncEnabled, isFalse);

      final repo = MockSettingsRepository()
        ..ludopediaToken = 'tok'
        ..ludopediaPlaySyncEnabled = true;
      final provider = SettingsProvider(repository: repo);
      await provider.loadSettings();
      expect(provider.hasLudopediaToken, isTrue);
      expect(provider.ludopediaPlaySyncEnabled, isTrue);
    });

    test('setLudopediaPlaySyncEnabled persists and notifies', () async {
      var notified = 0;
      settingsProvider.addListener(() => notified++);

      await settingsProvider.setLudopediaPlaySyncEnabled(true);

      expect(settingsProvider.ludopediaPlaySyncEnabled, isTrue);
      expect(mockRepository.ludopediaPlaySyncEnabled, isTrue);
      expect(notified, greaterThan(0));

      await settingsProvider.setLudopediaPlaySyncEnabled(false);
      expect(settingsProvider.ludopediaPlaySyncEnabled, isFalse);
      expect(mockRepository.ludopediaPlaySyncEnabled, isFalse);
    });

    test(
      'setLudopediaPlaySyncEnabled reverts on persistence failure',
      () async {
        mockRepository
          ..failPlaySync = true
          ..ludopediaPlaySyncEnabled = false;

        await expectLater(
          settingsProvider.setLudopediaPlaySyncEnabled(true),
          throwsStateError,
        );
        expect(settingsProvider.ludopediaPlaySyncEnabled, isFalse);
        expect(mockRepository.ludopediaPlaySyncEnabled, isFalse);
      },
    );

    test('saving a token never auto-enables play sharing', () async {
      await settingsProvider.setLudopediaToken('tok');

      expect(settingsProvider.hasLudopediaToken, isTrue);
      expect(settingsProvider.ludopediaPlaySyncEnabled, isFalse);
      expect(mockRepository.ludopediaPlaySyncEnabled, isFalse);
    });

    test('clearing the token resets play sharing opt-in', () async {
      final repo = MockSettingsRepository()
        ..ludopediaToken = 'tok'
        ..ludopediaPlaySyncEnabled = true;
      final provider = SettingsProvider(repository: repo);
      await provider.loadSettings();
      expect(provider.ludopediaPlaySyncEnabled, isTrue);

      await provider.setLudopediaToken('  ');

      expect(provider.hasLudopediaToken, isFalse);
      expect(provider.ludopediaPlaySyncEnabled, isFalse);
      expect(repo.ludopediaToken, '');
      expect(repo.ludopediaPlaySyncEnabled, isFalse);
    });

    test('token save failure reverts token and play sharing', () async {
      final repo = MockSettingsRepository()
        ..ludopediaToken = 'old'
        ..ludopediaPlaySyncEnabled = true
        ..failLudopediaToken = true;
      final provider = SettingsProvider(repository: repo);
      await provider.loadSettings();

      await expectLater(provider.setLudopediaToken(''), throwsStateError);
      expect(provider.ludopediaToken, 'old');
      expect(provider.ludopediaPlaySyncEnabled, isTrue);
    });
  });
}
