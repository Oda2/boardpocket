import 'dart:ui' as ui;

import 'package:boardpocket/core/components/illustrations.dart';
import 'package:boardpocket/core/components/images/adaptive_image.dart';
import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/data/catalog/catalog_service.dart';
import 'package:boardpocket/data/database/database_helper.dart';
import 'package:boardpocket/data/database/database_interface.dart';
import 'package:boardpocket/data/database/web_database.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:boardpocket/data/models/models.dart';
import 'package:boardpocket/data/repositories/game_repository.dart';
import 'package:boardpocket/data/repositories/interfaces/game_repository_interface.dart';
import 'package:boardpocket/data/repositories/interfaces/wishlist_repository_interface.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/session_timer_provider.dart';
import 'package:boardpocket/presentation/providers/wishlist_provider.dart';
import 'package:boardpocket/presentation/screens/catalog_search_screen.dart';
import 'package:boardpocket/presentation/screens/game_detail_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'helpers/fake_repositories.dart';

const _micro =
    'https://cf.geekdo-images.com/abc__micro/img/x=/fit-in/64x64/filters:strip_icc()/pic1.jpg';

class _FakeDb implements DatabaseInterface, PlayRecordStore {
  final games = <String, Map<String, dynamic>>{};
  final records = <Map<String, dynamic>>[];

  @override
  Future<String> getDatabasePath() async => '';
  @override
  Future<String> insertGame(Map<String, dynamic> game) async {
    games[game['id'] as String] = game;
    return game['id'] as String;
  }

  @override
  Future<List<Map<String, dynamic>>> getAllGames() async =>
      games.values.toList();
  @override
  Future<List<Map<String, dynamic>>> searchGames(String query) async =>
      getAllGames();
  @override
  Future<List<Map<String, dynamic>>> getGamesByCategory(
    String category,
  ) async => getAllGames();
  @override
  Future<List<String>> getDistinctCategories() async => const [];
  @override
  Future<Map<String, dynamic>?> getGameById(String id) async => games[id];
  @override
  Future<int> updateGame(String id, Map<String, dynamic> game) async {
    games[id] = game;
    return 1;
  }

  @override
  Future<int> deleteGame(String id) async {
    records.removeWhere((r) => r['game_id'] == id);
    return games.remove(id) == null ? 0 : 1;
  }

  @override
  Future<String> insertPlayRecord(Map<String, dynamic> record) async {
    records.add(record);
    return record['id'] as String;
  }

  @override
  Future<List<Map<String, dynamic>>> getPlayRecords(String gameId) async =>
      records.where((r) => r['game_id'] == gameId).toList()..sort(
        (a, b) => (b['played_at'] as int).compareTo(a['played_at'] as int),
      );
  @override
  Future<int> deletePlayRecord(String id) async {
    final before = records.length;
    records.removeWhere((r) => r['id'] == id);
    return before - records.length;
  }

  @override
  Future<String> insertWishlistItem(Map<String, dynamic> item) async => '';
  @override
  Future<List<Map<String, dynamic>>> getAllWishlistItems() async => const [];
  @override
  Future<int> updateWishlistItem(String id, Map<String, dynamic> item) async =>
      0;
  @override
  Future<int> deleteWishlistItem(String id) async => 0;
  @override
  Future<String> insertPlayer(Map<String, dynamic> player) async => '';
  @override
  Future<List<Map<String, dynamic>>> getAllPlayers() async => const [];
  @override
  Future<int> deletePlayer(String id) async => 0;
  @override
  Future<Map<String, dynamic>> exportAllData() async => const {};
  @override
  Future<void> importAllData(Map<String, dynamic> data) async {}
  @override
  Future<void> close() async {}
}

class _HistoryRepo implements IGameRepository, PlayHistoryRepository {
  _HistoryRepo(this.game, this.history);
  Game game;
  final List<PlayRecord> history;

  @override
  Future<Game> create(Game game) async => game;
  @override
  Future<List<Game>> getAll() async => [game];
  @override
  Future<List<Game>> search(String query) async => [game];
  @override
  Future<List<Game>> getByCategory(String category) async => [game];
  @override
  Future<List<String>> getCategories() async => const [];
  @override
  Future<Game?> getById(String id) async => game;
  @override
  Future<void> update(Game game) async => this.game = game;
  @override
  Future<void> delete(String id) async {}
  @override
  Future<void> recordPlay(String id, bool won, {int? durationMs}) async {}
  @override
  Future<List<PlayRecord>> getPlayHistory(String gameId) async =>
      List.of(history);
  @override
  Future<void> deletePlayRecord(String gameId, PlayRecord record) async {
    history.removeWhere((r) => r.id == record.id);
    game = game.copyWith(
      totalPlays: game.totalPlays - 1,
      wins: record.won ? game.wins - 1 : game.wins,
      losses: record.won ? game.losses : game.losses - 1,
    );
  }
}

class _WishlistRepo implements IWishlistRepository {
  @override
  Future<WishlistItem> create(WishlistItem item) async => item;
  @override
  Future<void> delete(String id) async {}
  @override
  Future<List<WishlistItem>> getAll() async => const [];
  @override
  Future<WishlistItem?> getById(String id) async => null;
  @override
  Future<void> update(WishlistItem item) async {}
}

Game _game() {
  final now = DateTime(2026, 12, 20, 10);
  return Game(
    id: 'g1',
    title: 'Catan',
    players: '3-4',
    time: '60 min',
    category: 'Family',
    totalPlays: 2,
    wins: 1,
    losses: 1,
    winRate: 50,
    lastPlayed: now,
    createdAt: now,
    updatedAt: now,
  );
}

Widget _localized(Widget home, {Locale locale = const Locale('pt')}) {
  return MaterialApp(
    locale: locale,
    supportedLocales: const [Locale('en'), Locale('pt'), Locale('es')],
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: home,
  );
}

void main() {
  group('covers', () {
    test('canonical URL is the signed original everywhere', () {
      expect(AdaptiveImage.canonicalCoverUrl(_micro), _micro);
      expect(AdaptiveImage.canonicalCoverUrl(null), isNull);
      expect(AdaptiveImage.canonicalCoverUrl('  '), isNull);
      expect(
        AdaptiveImage.canonicalCoverUrl('http://example.com/a.jpg'),
        'https://example.com/a.jpg',
      );
    });

    test('candidates are external first, then the original', () {
      expect(AdaptiveImage.coverCandidates(_micro), [_micro]);
      expect(
        AdaptiveImage.coverCandidates(
          _micro,
          externalUrl: 'https://api.theboardgamedb.com/v1/media/covers/x.jpg',
        ),
        ['https://api.theboardgamedb.com/v1/media/covers/x.jpg', _micro],
      );
      expect(AdaptiveImage.coverCandidates('https://example.com/a.jpg'), [
        'https://example.com/a.jpg',
      ]);
    });
  });

  test('owl illustration has transparent corners', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final bytes = await IllustrationLoader.load(
      'assets/illustrations/owl_empty_state.webp.b64',
    );
    expect(bytes, isNotNull);
    final codec = await ui.instantiateImageCodec(bytes!);
    final frame = await codec.getNextFrame();
    final data = await frame.image.toByteData(
      format: ui.ImageByteFormat.rawRgba,
    );
    expect(data, isNotNull);
    // Alpha of the four corners.
    final w = frame.image.width;
    final h = frame.image.height;
    int alphaAt(int x, int y) => data!.getUint8((y * w + x) * 4 + 3);
    expect(alphaAt(0, 0), 0);
    expect(alphaAt(w - 1, 0), 0);
    expect(alphaAt(0, h - 1), 0);
    expect(alphaAt(w - 1, h - 1), 0);
    // The owl itself stays opaque somewhere in the middle.
    expect(alphaAt(w ~/ 2, h ~/ 2), greaterThan(200));
  });

  group('play history repository', () {
    test('record, list and remove update counters', () async {
      final db = _FakeDb();
      final repo = GameRepository(databaseHelper: db);
      await repo.create(_game().copyWith(totalPlays: 0, wins: 0, losses: 0));

      await repo.recordPlay('g1', true);
      await repo.recordPlay('g1', false);
      var history = await repo.getPlayHistory('g1');
      expect(history, hasLength(2));
      expect(history.first.won, isFalse);
      var game = await repo.getById('g1');
      expect(game!.totalPlays, 2);
      expect(game.wins, 1);
      expect(game.losses, 1);
      expect(game.winRate, 50);

      await repo.deletePlayRecord('g1', history.first);
      history = await repo.getPlayHistory('g1');
      expect(history, hasLength(1));
      game = await repo.getById('g1');
      expect(game!.totalPlays, 1);
      expect(game.losses, 0);
      expect(game.winRate, 100);
      expect(game.lastPlayed, history.single.playedAt);

      await repo.deletePlayRecord('g1', history.single);
      game = await repo.getById('g1');
      expect(game!.totalPlays, 0);
      expect(game.lastPlayed, isNull);
    });

    test('PlayRecord map round-trip', () {
      final record = PlayRecord(
        id: 'r1',
        gameId: 'g1',
        won: true,
        playedAt: DateTime(2026, 12, 20, 9, 30),
      );
      expect(PlayRecord.fromMap(record.toMap()), record);
    });
  });

  testWidgets('catalog tap asks confirmation and cancel writes nothing', (
    tester,
  ) async {
    final repo = _HistoryRepo(_game(), []);
    final provider = GameProvider(repository: repo);
    const indexJson =
        '[{"nome":"Catan","slug":"catan","capa":"$_micro",'
        '"jogadores":"3-4","tempo":"60-120 min","designer":"Klaus Teuber"}]';
    final service = CatalogService(loader: () async => indexJson);
    await tester.runAsync(() => service.load());
    final router = GoRouter(
      initialLocation: '/add-game',
      routes: [
        GoRoute(
          path: '/add-game',
          builder: (_, _) => CatalogSearchScreen(catalogService: service),
        ),
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(body: Text('home')),
        ),
      ],
    );
    await tester.pumpWidget(
      ChangeNotifierProvider<GameProvider>.value(
        value: provider,
        child: MaterialApp.router(
          routerConfig: router,
          locale: const Locale('pt'),
          supportedLocales: const [Locale('en'), Locale('pt'), Locale('es')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Catan'));
    await tester.pumpAndSettle();
    expect(find.text('Adicionar à sua coleção?'), findsOneWidget);
    expect(find.text('Você tem este jogo?'), findsOneWidget);
    expect(find.textContaining('3-4'), findsWidgets);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(find.text('Você tem este jogo?'), findsNothing);
  });

  testWidgets('detail shows dated history and removes a play', (tester) async {
    final record = PlayRecord(
      id: 'r1',
      gameId: 'g1',
      won: true,
      playedAt: DateTime(2026, 12, 20, 9, 30),
    );
    final repo = _HistoryRepo(_game(), [record]);
    final provider = GameProvider(repository: repo);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<GameProvider>.value(value: provider),
          ChangeNotifierProvider<SessionTimerProvider>.value(
            value: SessionTimerProvider(),
          ),
          ChangeNotifierProvider<WishlistProvider>.value(
            value: WishlistProvider(repository: _WishlistRepo()),
          ),
        ],
        child: _localized(const GameDetailScreen(gameId: 'g1')),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Partidas'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Vitória'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Histórico de partidas'), findsOneWidget);
    expect(find.text('Vitória'), findsWidgets);
    expect(find.textContaining('20/12/2026 09:30'), findsOneWidget);

    await tester.ensureVisible(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    expect(find.text('Remover esta partida do histórico?'), findsOneWidget);
    await tester.tap(find.text('Excluir'));
    await tester.pumpAndSettle();
    expect(repo.history, isEmpty);
    expect(find.textContaining('20/12/2026 09:30'), findsNothing);
  });

  group('play history storage', () {
    test('web database persists, exports and cascades records', () async {
      SharedPreferences.setMockInitialValues({});
      final db = WebDatabase();
      await db.insertGame(_game().toMap());
      await db.insertPlayRecord({
        'id': 'r1',
        'game_id': 'g1',
        'won': 1,
        'played_at': 2000,
      });
      await db.insertPlayRecord({
        'id': 'r2',
        'game_id': 'g1',
        'won': 0,
        'played_at': 3000,
      });
      expect((await db.getPlayRecords('g1')).map((r) => r['id']), ['r2', 'r1']);
      final exported = await db.exportAllData();
      expect(exported['play_records'], hasLength(2));

      final restored = WebDatabase();
      await restored.importAllData(exported);
      expect(await restored.getPlayRecords('g1'), hasLength(2));
      expect(await restored.deletePlayRecord('r2'), 1);
      expect(await restored.getPlayRecords('g1'), hasLength(1));
      await restored.deleteGame('g1');
      expect(await restored.getPlayRecords('g1'), isEmpty);

      final reopened = WebDatabase();
      expect(await reopened.getPlayRecords('g1'), isEmpty);
    });

    test('helper delegates play records and provider exposes them', () async {
      SharedPreferences.setMockInitialValues({});
      final helper = DatabaseHelper.withInterface(WebDatabase());
      await helper.insertPlayRecord({
        'id': 'r1',
        'game_id': 'g1',
        'won': 1,
        'played_at': 1000,
      });
      expect(await helper.getPlayRecords('g1'), hasLength(1));
      expect(await helper.deletePlayRecord('r1'), 1);
      expect(await helper.getPlayRecords('g1'), isEmpty);

      final record = PlayRecord(
        id: 'r9',
        gameId: 'g1',
        won: false,
        playedAt: DateTime(2026, 12, 20),
      );
      final repo = _HistoryRepo(_game(), [record]);
      final provider = GameProvider(repository: repo);
      expect(await provider.getPlayHistory('g1'), [record]);
      await provider.deletePlayRecord('g1', record);
      expect(repo.history, isEmpty);
      expect(provider.games.single.totalPlays, 1);
    });

    test('provider without history capability degrades to empty', () async {
      final provider = GameProvider(repository: MockGameRepository());
      expect(await provider.getPlayHistory('g1'), isEmpty);
      await provider.deletePlayRecord(
        'g1',
        PlayRecord(
          id: 'r1',
          gameId: 'g1',
          won: true,
          playedAt: DateTime(2026, 12, 20),
        ),
      );
      expect(provider.games, isEmpty);
    });

    test('history strings exist in en and es', () {
      final en = AppLocalizations(const Locale('en'));
      final es = AppLocalizations(const Locale('es'));
      expect(en.playHistory, 'Play history');
      expect(en.catalogConfirmAdd, 'Add to collection');
      expect(es.playHistory, 'Historial de partidas');
      expect(es.catalogConfirmBody, contains('Tienes'));
      expect(en.playWon, isNotEmpty);
      expect(es.playRemoved, isNotEmpty);
    });
  });
}
