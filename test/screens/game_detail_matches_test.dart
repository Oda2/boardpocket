import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:boardpocket/data/database/database_helper.dart';
import 'package:boardpocket/data/database/web_database.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/models/player.dart';
import 'package:boardpocket/data/models/play_record.dart';
import 'package:boardpocket/data/models/score_session.dart';
import 'package:boardpocket/data/models/wishlist_item.dart';
import 'package:boardpocket/data/repositories/game_repository.dart';
import 'package:boardpocket/data/repositories/score_repository.dart';
import 'package:boardpocket/data/repositories/interfaces/wishlist_repository_interface.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/score_provider.dart';
import 'package:boardpocket/presentation/providers/wishlist_provider.dart';
import 'package:boardpocket/presentation/screens/game_detail_screen.dart';

import '../helpers/test_app.dart';

class _WishlistRepo implements IWishlistRepository {
  @override
  Future<WishlistItem> create(WishlistItem item) async => item;
  @override
  Future<void> delete(String id) async {}
  @override
  Future<List<WishlistItem>> getAll() async => [];
  @override
  Future<WishlistItem?> getById(String id) async => null;
  @override
  Future<void> update(WishlistItem item) async {}
}

Game _game() => Game(
  id: 'g1',
  title: 'Catan',
  players: '3-4',
  time: '60m',
  category: 'Strategy',
  totalPlays: 3,
  wins: 2,
  losses: 1,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

Widget _app({
  required GameProvider gameProvider,
  required ScoreProvider scoreProvider,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<GameProvider>.value(value: gameProvider),
      ChangeNotifierProvider<ScoreProvider>.value(value: scoreProvider),
      ChangeNotifierProvider<WishlistProvider>(
        create: (_) => WishlistProvider(repository: _WishlistRepo()),
      ),
    ],
    child: MaterialApp(
      locale: const Locale('en'),
      supportedLocales: testSupportedLocales,
      localizationsDelegates: testLocalizationsDelegates,
      home: const GameDetailScreen(gameId: 'g1'),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Matches tab shows general analysis and score match history', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final db = WebDatabase();
    await db.insertGame(_game().toMap());
    await db.insertPlayRecord(
      PlayRecord(
        id: 'p1',
        gameId: 'g1',
        won: true,
        playedAt: DateTime(2026, 12, 1),
        durationMs: 20 * 60 * 1000,
      ).toMap(),
    );
    await db.insertPlayRecord(
      PlayRecord(
        id: 'p2',
        gameId: 'g1',
        won: false,
        playedAt: DateTime(2026, 12, 2),
        durationMs: 40 * 60 * 1000,
      ).toMap(),
    );
    final helper = DatabaseHelper.withInterface(db);
    final scoreRepo = ScoreRepository(databaseHelper: helper);
    final score = ScoreProvider(repository: scoreRepo);
    final ana = Player(id: 'a', name: 'Ana', createdAt: DateTime(2026));
    final beto = Player(id: 'b', name: 'Beto', createdAt: DateTime(2026));
    final caio = Player(id: 'c', name: 'Caio', createdAt: DateTime(2026));

    await score.create(
      title: 'Catan',
      players: [ana, beto, caio],
      mode: ScoreMode.target,
      target: 10,
      gameId: 'g1',
    );
    await score.addRound({'a': 10, 'b': 4, 'c': 3});
    await score.finish();

    await score.create(
      title: 'Catan',
      players: [ana, beto, caio],
      mode: ScoreMode.target,
      target: 10,
      gameId: 'g1',
    );
    await score.addRound({'a': 5, 'b': 12, 'c': 7});
    await score.finish();

    final games = GameProvider(
      repository: GameRepository(databaseHelper: helper),
    );
    await games.loadGames();
    await score.loadActive();

    await tester.pumpWidget(_app(gameProvider: games, scoreProvider: score));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Plays'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('game-analysis-card')), findsOneWidget);
    expect(find.text('General analysis'), findsOneWidget);
    expect(find.text('Wins x losses'), findsOneWidget);
    expect(find.text('2 x 1'), findsOneWidget);
    expect(find.text('Average play time'), findsOneWidget);
    expect(find.text('30:00'), findsOneWidget);
    expect(find.text('Total play time'), findsOneWidget);
    expect(find.text('1:00:00'), findsOneWidget);
    expect(find.text('Top winners at the table'), findsOneWidget);
    expect(find.text('Ana'), findsWidgets);
    expect(find.text('Beto'), findsWidgets);
    expect(find.text('Play history'), findsOneWidget);
    // Score matches render their winner instead of generic win/loss rows.
    expect(find.text('Catan'), findsWidgets);
    // Manual win/loss buttons and stopwatch are gone.
    expect(find.text('Won'), findsNothing);
    expect(find.text('Lost'), findsNothing);
    expect(find.text('Session timer'), findsNothing);
  });

  testWidgets('Start match action opens the score screen for this game', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final db = WebDatabase();
    await db.insertGame(_game().toMap());
    final helper = DatabaseHelper.withInterface(db);
    final games = GameProvider(
      repository: GameRepository(databaseHelper: helper),
    );
    await games.loadGames();
    final score = ScoreProvider(
      repository: ScoreRepository(databaseHelper: helper),
    );
    final router = GoRouter(
      initialLocation: '/game-detail/g1',
      routes: [
        GoRoute(
          path: '/game-detail/:id',
          builder: (_, state) =>
              GameDetailScreen(gameId: state.pathParameters['id']!),
        ),
        GoRoute(
          path: '/score',
          builder: (_, state) => Scaffold(
            body: Text('score:${state.uri.queryParameters['gameId']}'),
          ),
        ),
        GoRoute(
          path: '/wishlist',
          builder: (_, _) => const Scaffold(body: Text('wishlist')),
        ),
        GoRoute(
          path: '/edit-game/:id',
          builder: (_, _) => const Scaffold(body: Text('edit')),
        ),
      ],
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<GameProvider>.value(value: games),
          ChangeNotifierProvider<ScoreProvider>.value(value: score),
          ChangeNotifierProvider<WishlistProvider>(
            create: (_) => WishlistProvider(repository: _WishlistRepo()),
          ),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          locale: const Locale('en'),
          supportedLocales: testSupportedLocales,
          localizationsDelegates: testLocalizationsDelegates,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Start match'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('game-detail-start-match')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('game-detail-start-match')));
    await tester.pumpAndSettle();
    expect(find.text('score:g1'), findsOneWidget);
  });
}
