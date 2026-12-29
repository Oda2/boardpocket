/// Seeded providers + real-router app for navigation/visual tests
/// (P2-09/P2-12): the same provider set `getProviders()` builds in
/// the app, backed by the in-memory fakes, with one game and one
/// wishlist item so detail/edit routes have something to load.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:boardpocket/core/theme/app_theme.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/models/wishlist_item.dart';
import 'package:boardpocket/presentation/providers/challenge_provider.dart';
import 'package:boardpocket/presentation/providers/dice_provider.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/data/database/database_helper.dart';
import 'package:boardpocket/data/database/web_database.dart';
import 'package:boardpocket/data/repositories/score_repository.dart';
import 'package:boardpocket/presentation/providers/player_provider.dart';
import 'package:boardpocket/presentation/providers/score_provider.dart';
import 'package:boardpocket/presentation/providers/session_timer_provider.dart';
import 'package:boardpocket/presentation/providers/settings_provider.dart';
import 'package:boardpocket/presentation/providers/wishlist_provider.dart';
import 'package:boardpocket/router/app_router.dart';

import 'fake_repositories.dart';
import 'test_app.dart';

Game seedGame({String id = 'g1', String category = 'Strategy'}) {
  final now = DateTime(2026, 12, 1);
  return Game(
    id: id,
    title: 'Catan',
    players: '3-4',
    time: '60m',
    category: category,
    totalPlays: 12,
    wins: 5,
    losses: 7,
    winRate: 5 / 12 * 100,
    lastPlayed: DateTime(2026, 12, 20),
    createdAt: now,
    updatedAt: now,
  );
}

WishlistItem seedWishlistItem({String id = 'w1'}) {
  return WishlistItem(
    id: id,
    title: 'Wingspan',
    category: 'Strategy',
    createdAt: DateTime(2026, 12, 10),
    currentPriceCents: 24990,
    targetPriceCents: 19990,
  );
}

/// All app providers over fakes, pre-loaded with the seed data.
Future<Widget Function(Widget app)> seededProviders({
  List<Game>? games,
  List<WishlistItem>? wishlist,
}) async {
  final gameRepo = MockGameRepository();
  for (final game in games ?? [seedGame()]) {
    await gameRepo.create(game);
  }
  final wishlistRepo = MockWishlistRepository();
  for (final item in wishlist ?? [seedWishlistItem()]) {
    await wishlistRepo.create(item);
  }
  final gameProvider = GameProvider(repository: gameRepo);
  await gameProvider.loadGames();
  final wishlistProvider = WishlistProvider(repository: wishlistRepo);
  await wishlistProvider.loadItems();

  return (app) => MultiProvider(
    providers: [
      ChangeNotifierProvider<GameProvider>.value(value: gameProvider),
      ChangeNotifierProvider<WishlistProvider>.value(value: wishlistProvider),
      ChangeNotifierProvider<PlayerProvider>(
        create: (_) => PlayerProvider(repository: MockPlayerRepository()),
      ),
      ChangeNotifierProvider<ScoreProvider>(
        create: (_) => ScoreProvider(
          repository: ScoreRepository(
            databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
          ),
        ),
      ),
      ChangeNotifierProvider<SettingsProvider>(
        create: (_) => SettingsProvider(repository: MockSettingsRepository()),
      ),
      ChangeNotifierProvider<ChallengeProvider>(
        create: (_) => ChallengeProvider(),
      ),
      ChangeNotifierProvider<DiceProvider>(create: (_) => DiceProvider()),
      ChangeNotifierProvider<SessionTimerProvider>(
        create: (_) => SessionTimerProvider(),
      ),
    ],
    child: app,
  );
}

/// The real app router (`buildAppRouter`) inside the localized test
/// shell, starting at [initialLocation].
Future<Widget> routerTestApp({
  String initialLocation = '/',
  Locale locale = testLocale,
  List<Game>? games,
  List<WishlistItem>? wishlist,
}) async {
  final providers = await seededProviders(games: games, wishlist: wishlist);
  final router = buildAppRouter(initialLocation: initialLocation);
  return providers(
    MaterialApp.router(
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      routerConfig: router,
      locale: locale,
      supportedLocales: testSupportedLocales,
      localizationsDelegates: testLocalizationsDelegates,
    ),
  );
}
