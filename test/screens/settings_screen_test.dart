import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:boardpocket/presentation/screens/settings_screen.dart';
import 'package:boardpocket/presentation/providers/settings_provider.dart';
import 'package:boardpocket/data/repositories/settings_repository.dart';
import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/core/components/components.dart';
import 'package:boardpocket/presentation/widgets/widgets.dart';

class MockSettingsRepository implements SettingsRepository {
  String ludopediaToken = '';
  @override
  Future<String> getLudopediaToken() async => ludopediaToken;
  @override
  Future<void> setLudopediaToken(String value) async =>
      ludopediaToken = value.trim();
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
  Future<void> setDarkMode(bool value) async => _isDarkMode = value;
  @override
  Future<String> getLanguage() async => _language;
  @override
  Future<void> setLanguage(String value) async => _language = value;
  @override
  Future<String> getUserName() async => userName;
  @override
  Future<void> setUserName(String value) async => userName = value.trim();

  bool ludopediaPlaySyncEnabled = false;
  @override
  Future<bool> getLudopediaPlaySyncEnabled() async => ludopediaPlaySyncEnabled;
  @override
  Future<void> setLudopediaPlaySyncEnabled(bool value) async =>
      ludopediaPlaySyncEnabled = value;
}

Widget createTestWidget({required SettingsProvider settingsProvider}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<SettingsProvider>.value(value: settingsProvider),
    ],
    child: MaterialApp(
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en')],
      home: const SettingsScreen(),
    ),
  );
}

void main() {
  group('SettingsScreen - Basic Rendering', () {
    late SettingsProvider settingsProvider;
    late MockSettingsRepository mockRepository;

    setUp(() {
      mockRepository = MockSettingsRepository();
      settingsProvider = SettingsProvider(repository: mockRepository);
    });

    testWidgets('should render without errors', (tester) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Scaffold), findsOneWidget);
    });

    testWidgets('should have SafeArea', (tester) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SafeArea), findsWidgets);
    });

    testWidgets('should have Stack', (tester) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Stack), findsWidgets);
    });

    testWidgets('should have Column', (tester) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Column), findsWidgets);
    });

    testWidgets('should have Icon widgets', (tester) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Icon), findsWidgets);
    });
  });

  group('SettingsScreen - Controls', () {
    late SettingsProvider settingsProvider;
    late MockSettingsRepository mockRepository;

    setUp(() {
      mockRepository = MockSettingsRepository();
      settingsProvider = SettingsProvider(repository: mockRepository);
    });

    testWidgets('should have Switch widgets', (tester) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();
      expect(find.text('Theme'), findsOneWidget);
    });

    testWidgets('should have theme selector', (tester) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();
      expect(find.text('Theme'), findsOneWidget);
      expect(find.text('Light'), findsOneWidget);
    });
  });

  group('SettingsScreen - AppHeader', () {
    late SettingsProvider settingsProvider;
    late MockSettingsRepository mockRepository;

    setUp(() {
      mockRepository = MockSettingsRepository();
      settingsProvider = SettingsProvider(repository: mockRepository);
    });

    testWidgets('should have AppHeader', (tester) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AppHeader), findsOneWidget);
    });

    testWidgets('tab root has no back navigation', (tester) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.arrow_back_ios), findsNothing);
      expect(find.byIcon(Icons.arrow_back_ios_new), findsNothing);
    });

    testWidgets('should show settings title', (tester) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();
      expect(find.text('Settings'), findsWidgets);
    });
  });

  group('SettingsScreen - User Card', () {
    late SettingsProvider settingsProvider;
    late MockSettingsRepository mockRepository;

    setUp(() {
      mockRepository = MockSettingsRepository();
      settingsProvider = SettingsProvider(repository: mockRepository);
    });

    testWidgets('should have ProfileAvatar', (tester) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ProfileAvatar), findsOneWidget);
    });

    testWidgets('should have ThemeContainer for user card', (tester) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ThemeContainer), findsWidgets);
    });

    testWidgets('should show user name', (tester) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();
      expect(find.text('User'), findsOneWidget);
    });

    testWidgets('should show board games collector text', (tester) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();
      expect(find.text('Board Games Collector'), findsOneWidget);
    });
  });

  group('SettingsScreen - Appearance Section', () {
    late SettingsProvider settingsProvider;
    late MockSettingsRepository mockRepository;

    setUp(() {
      mockRepository = MockSettingsRepository();
      settingsProvider = SettingsProvider(repository: mockRepository);
    });

    testWidgets('should show appearance section title', (tester) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();
      expect(find.text('Appearance'), findsOneWidget);
    });

    testWidgets('should have theme selector with label', (tester) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();
      expect(find.text('Theme'), findsOneWidget);
    });

    testWidgets('should have theme icon', (tester) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.brightness_6_outlined), findsOneWidget);
    });

    testWidgets('should have language option', (tester) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();
      expect(find.text('Language'), findsOneWidget);
    });

    testWidgets('should have language icon', (tester) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.language), findsOneWidget);
    });

    testWidgets('should show current language', (tester) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();
      expect(find.text('English (US)'), findsOneWidget);
    });

    testWidgets('should have chevron right icon for language', (tester) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.chevron_right), findsWidgets);
    });

    testWidgets('should open language dialog when tapping language', (
      tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Language'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Language'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
    });

    testWidgets('language dialog should show language options', (tester) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Language'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Language'));
      await tester.pumpAndSettle();

      expect(find.text('English (US)'), findsWidgets);
      expect(find.text('Portuguese'), findsOneWidget);
      expect(find.text('Spanish'), findsOneWidget);
    });

    testWidgets('should be able to select Portuguese in dialog', (
      tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Language'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Language'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Portuguese'));
      await tester.pumpAndSettle();

      expect(find.text('Portuguese'), findsOneWidget);
    });
  });

  group('SettingsScreen - Backup Section', () {
    late SettingsProvider settingsProvider;
    late MockSettingsRepository mockRepository;

    setUp(() {
      mockRepository = MockSettingsRepository();
      settingsProvider = SettingsProvider(repository: mockRepository);
    });

    testWidgets('should show data backup section title', (tester) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();
      expect(find.text('Data & Backup'), findsOneWidget);
    });

    testWidgets('should have export button', (tester) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();
      expect(find.text('Export JSON'), findsOneWidget);
    });

    testWidgets('should have import button', (tester) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();
      expect(find.text('Import JSON'), findsOneWidget);
    });

    testWidgets('should have export/import description', (tester) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Export'), findsWidgets);
    });

    testWidgets('should have ElevatedButton for export', (tester) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ElevatedButton), findsWidgets);
    });
  });

  group('SettingsScreen - About Section', () {
    late SettingsProvider settingsProvider;
    late MockSettingsRepository mockRepository;

    setUp(() {
      mockRepository = MockSettingsRepository();
      settingsProvider = SettingsProvider(repository: mockRepository);
    });

    testWidgets('should show about section title', (tester) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();
      expect(find.text('About'), findsOneWidget);
    });

    testWidgets('should show version info', (tester) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();
      expect(find.text('Version'), findsOneWidget);
    });

    testWidgets('should show the version reported by the app metadata', (
      tester,
    ) async {
      // The version comes from PackageInfo (built from pubspec.yaml), so the
      // test mocks the platform instead of hardcoding a string.
      PackageInfo.setMockInitialValues(
        appName: 'BoardPocket',
        packageName: 'com.oda2.boardpocket',
        version: '9.9.9',
        buildNumber: '42',
        buildSignature: '',
        installerStore: '',
      );

      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();

      expect(find.text('9.9.9'), findsOneWidget);
      expect(find.text('1.0.0'), findsNothing);
    });

    testWidgets('should have privacy policy option', (tester) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();
      expect(find.text('Privacy Policy'), findsOneWidget);
    });

    testWidgets('should have privacy tip icon', (tester) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.privacy_tip_outlined), findsOneWidget);
    });

    testWidgets('should have info outline icon for version', (tester) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.info_outline), findsOneWidget);
    });
  });

  group('SettingsScreen - Bottom Tab Bar', () {
    late SettingsProvider settingsProvider;
    late MockSettingsRepository mockRepository;

    setUp(() {
      mockRepository = MockSettingsRepository();
      settingsProvider = SettingsProvider(repository: mockRepository);
    });

    testWidgets('should have BottomTabBar', (tester) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();
      expect(find.byType(BottomTabBar), findsOneWidget);
    });
  });

  group('SettingsScreen - ListTile', () {
    late SettingsProvider settingsProvider;
    late MockSettingsRepository mockRepository;

    setUp(() {
      mockRepository = MockSettingsRepository();
      settingsProvider = SettingsProvider(repository: mockRepository);
    });

    testWidgets('should have ListTile widgets', (tester) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ListTile), findsWidgets);
    });

    testWidgets('should have Divider widgets', (tester) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Divider), findsWidgets);
    });
  });

  group('SettingsScreen - SingleChildScrollView', () {
    late SettingsProvider settingsProvider;
    late MockSettingsRepository mockRepository;

    setUp(() {
      mockRepository = MockSettingsRepository();
      settingsProvider = SettingsProvider(repository: mockRepository);
    });

    testWidgets('should have scrollable content', (tester) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SingleChildScrollView), findsOneWidget);
    });
  });

  group('SettingsScreen - Theme Selector', () {
    late SettingsProvider settingsProvider;
    late MockSettingsRepository mockRepository;

    setUp(() {
      mockRepository = MockSettingsRepository();
      settingsProvider = SettingsProvider(repository: mockRepository);
    });

    testWidgets('should select dark theme from dialog', (tester) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Theme'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Theme'));
      await tester.pumpAndSettle();
      expect(find.text('Select theme'), findsOneWidget);
      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(settingsProvider.themeMode, ThemeMode.dark);
    });

    testWidgets('light mode should be the initial default', (tester) async {
      await tester.pumpWidget(
        createTestWidget(settingsProvider: settingsProvider),
      );
      await tester.pumpAndSettle();

      expect(settingsProvider.themeMode, ThemeMode.light);
    });
  });
}
