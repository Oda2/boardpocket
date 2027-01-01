import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/models/wishlist_item.dart';
import 'package:boardpocket/data/repositories/interfaces/game_repository_interface.dart';
import 'package:boardpocket/data/repositories/interfaces/wishlist_repository_interface.dart';
import 'package:boardpocket/data/repositories/settings_repository.dart';
import 'package:boardpocket/core/di/dependency_injection.dart';
import 'package:boardpocket/main.dart';

import 'helpers/fake_repositories.dart';

import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/wishlist_provider.dart';
import 'package:boardpocket/presentation/screens/add_game_screen.dart';
import 'package:boardpocket/presentation/screens/game_detail_screen.dart';
import 'package:boardpocket/presentation/screens/wishlist_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

const _delegates = [
  AppLocalizations.delegate,
  GlobalMaterialLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
  GlobalCupertinoLocalizations.delegate,
];

Game _game({String category = ''}) => Game(
  id: '1',
  title: 'Catan',
  players: '3-4',
  time: '90m',
  category: category,
  createdAt: DateTime(2026, 12, 1),
  updatedAt: DateTime(2026, 12, 1),
);

class _WishlistRepo implements IWishlistRepository {
  @override
  Future<WishlistItem> create(WishlistItem item) async => item;
  @override
  Future<List<WishlistItem>> getAll() async => [
    WishlistItem(id: '1', title: 'Catan', createdAt: DateTime(2026, 12, 1)),
  ];
  @override
  Future<WishlistItem?> getById(String id) async => null;
  @override
  Future<void> update(WishlistItem item) async {}
  @override
  Future<void> delete(String id) async {}
}

class _GameRepo implements IGameRepository {
  @override
  Future<Game> create(Game game) async => game;
  @override
  Future<List<Game>> getAll() async => [_game()];
  @override
  Future<List<Game>> search(String query) async => [];
  @override
  Future<List<Game>> getByCategory(String category) async => [];
  @override
  Future<List<String>> getCategories() async => [];
  @override
  Future<Game?> getById(String id) async => _game();
  @override
  Future<void> update(Game game) async {}
  @override
  Future<void> delete(String id) async {}
  @override
  Future<void> recordPlay(String id, bool won, {int? durationMs}) async {}
}

class _SettingsRepo implements SettingsRepository {
  String ludopediaToken = '';
  @override
  Future<String> getLudopediaToken() async => ludopediaToken;
  @override
  Future<void> setLudopediaToken(String value) async =>
      ludopediaToken = value.trim();
  @override
  Future<ThemeMode> getThemeMode() async => ThemeMode.dark;
  @override
  Future<void> setThemeMode(ThemeMode value) async {}
  @override
  Future<bool> getDarkMode() async => true;
  @override
  Future<void> setDarkMode(bool value) async {}
  @override
  Future<String> getLanguage() async => 'pt';
  @override
  Future<void> setLanguage(String value) async {}
  @override
  Future<String> getUserName() async => '';
  @override
  Future<void> setUserName(String value) async {}

  bool ludopediaPlaySyncEnabled = false;
  @override
  Future<bool> getLudopediaPlaySyncEnabled() async => ludopediaPlaySyncEnabled;
  @override
  Future<void> setLudopediaPlaySyncEnabled(bool value) async =>
      ludopediaPlaySyncEnabled = value;
}

Widget _app(Widget home, {double fontScale = 1}) => MaterialApp(
  localizationsDelegates: _delegates,
  supportedLocales: const [Locale('en'), Locale('pt'), Locale('es')],
  locale: const Locale('pt'),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context)
        .copyWith(textScaler: TextScaler.linear(fontScale)),
    child: child!,
  ),
  home: home,
);

void main() {
  testWidgets('wishlist header fits 320dp at font scale 2.0', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => WishlistProvider(repository: _WishlistRepo()),
        child: _app(const WishlistScreen(), fontScale: 2),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('edit game form fits 320dp', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => GameProvider(repository: _GameRepo()),
        child: _app(AddGameScreen(gameId: '1')),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('bootstrap preloads dark settings before first frame', (
    tester,
  ) async {
    final app = await bootstrapApp(
      initDependencies: () async {
        DependencyInjection().overrideRepositories(
          game: MockGameRepository(),
          wishlist: MockWishlistRepository(),
          player: MockPlayerRepository(),
          settings: _SettingsRepo(),
        );
      },
    );
    await tester.pumpWidget(app);
    await tester.pump();
    final material = tester.widget<MaterialApp>(find.byType(MaterialApp).first);
    expect(material.themeMode, ThemeMode.dark);
    expect(material.locale, const Locale('pt'));
    // No loading splash: settings were loaded before runApp.
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('detail shows localized no-category for catalog game', (
    tester,
  ) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) => GameProvider(repository: _GameRepo()),
          ),
          ChangeNotifierProvider(
            create: (_) => WishlistProvider(repository: _WishlistRepo()),
          ),
        ],
        child: _app(const GameDetailScreen(gameId: '1')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('SEM CATEGORIA'), findsOneWidget);
  });
}
