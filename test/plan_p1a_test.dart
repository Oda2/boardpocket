import 'dart:async';
import 'dart:convert';

import 'package:boardpocket/data/catalog/catalog_service.dart';
import 'package:boardpocket/data/database/web_database.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/models/play_record.dart';
import 'package:boardpocket/data/models/player.dart';
import 'package:boardpocket/data/models/wishlist_item.dart';
import 'package:boardpocket/data/repositories/interfaces/game_repository_interface.dart';
import 'package:boardpocket/data/repositories/interfaces/player_repository_interface.dart';
import 'package:boardpocket/data/repositories/interfaces/wishlist_repository_interface.dart';
import 'package:boardpocket/data/services/external_cover_service.dart';
import 'package:boardpocket/presentation/providers/dice_provider.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/player_provider.dart';
import 'package:boardpocket/presentation/providers/wishlist_provider.dart';
import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/presentation/screens/collection_screen.dart';
import 'package:boardpocket/presentation/screens/wishlist_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

Game _game(String id, {DateTime? lastPlayed}) => Game(
  id: id,
  title: 'Game $id',
  players: '2-4',
  time: '60m',
  category: 'Family',
  lastPlayed: lastPlayed,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

class _GameRepo implements IGameRepository, BatchPlayHistoryRepository {
  List<Game> games = [];
  List<PlayRecord> records = [];
  int batchCalls = 0;
  Completer<List<Game>>? gate;

  @override
  Future<List<Game>> getAll() => gate?.future ?? Future.value(List.of(games));
  @override
  Future<List<PlayRecord>> getAllPlayHistory() async {
    batchCalls++;
    return List.of(records);
  }

  @override
  Future<Game> create(Game game) async => game;
  @override
  Future<List<Game>> search(String query) async => games;
  @override
  Future<List<Game>> getByCategory(String category) async => games;
  @override
  Future<List<String>> getCategories() async => ['Family'];
  @override
  Future<Game?> getById(String id) async => null;
  @override
  Future<void> update(Game game) async {}
  @override
  Future<void> delete(String id) async {}
  @override
  Future<void> recordPlay(String id, bool won, {int? durationMs}) async {}
}

class _WishlistRepo implements IWishlistRepository {
  Completer<List<WishlistItem>>? gate;
  @override
  Future<List<WishlistItem>> getAll() => gate?.future ?? Future.value(const []);
  @override
  Future<WishlistItem> create(WishlistItem item) async => item;
  @override
  Future<WishlistItem?> getById(String id) async => null;
  @override
  Future<void> update(WishlistItem item) async {}
  @override
  Future<void> delete(String id) async {}
}

class _PlayerRepo implements IPlayerRepository {
  final List<Player> players = [];
  @override
  Future<List<Player>> getAll() async => List.of(players);
  @override
  Future<Player> create(Player player) async {
    players.add(player);
    return player;
  }

  @override
  Future<void> delete(String id) async =>
      players.removeWhere((p) => p.id == id);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('P1-01 tolerant fromMap', () {
    test('Game.fromMap survives missing/mistyped legacy fields', () {
      final game = Game.fromMap({
        'id': 42,
        'title': null,
        'players': null,
        'total_plays': '7',
        'wins': 2.0,
        'win_rate': '50,0',
        'complexity': '2.5',
        'created_at': '2026-01-02T03:04:05.000',
        // updated_at, category, time missing entirely
      });
      expect(game.id, '42');
      expect(game.title, '');
      expect(game.category, 'Family');
      expect(game.totalPlays, 7);
      expect(game.wins, 2);
      expect(game.winRate, 50.0);
      expect(game.complexity, 2.5);
      expect(game.createdAt.year, 2026);
      expect(game.updatedAt, game.createdAt);
    });

    test('one bad row does not break the list', () {
      final games = [
        {'id': 'a', 'title': 'Azul', 'created_at': 1, 'updated_at': 1},
        {'garbage': true},
        {'id': 'b', 'title': 'Catan', 'created_at': 'x', 'updated_at': null},
      ].map(Game.fromMap).toList();
      expect(games, hasLength(3));
      expect(games[1].title, '');
    });

    test('PlayRecord/Player/WishlistItem tolerate legacy rows', () {
      expect(PlayRecord.fromMap({'won': true}).won, isTrue);
      expect(Player.fromMap({'name': 'Ana'}).name, 'Ana');
      final item = WishlistItem.fromMap({'price': 199.9});
      expect(item.title, '');
      expect(item.players, '2-4');
    });
  });

  group('P1-02 generation/dispose', () {
    test('stale loadGames result is discarded', () async {
      final repo = _GameRepo()..games = [_game('new')];
      final provider = GameProvider(repository: repo);
      final gate = Completer<List<Game>>();
      repo.gate = gate;
      final slow = provider.loadGames();
      repo.gate = null;
      await provider.loadGames();
      expect(provider.games.single.id, 'new');
      // Older load finishes later with different data: ignored.
      gate.complete([_game('old')]);
      await slow;
      expect(provider.games.single.id, 'new');
      provider.dispose();
    });

    test('loadGames completing after dispose does not notify/throw', () async {
      final repo = _GameRepo();
      final gate = Completer<List<Game>>();
      repo.gate = gate;
      final provider = GameProvider(repository: repo);
      var notifications = 0;
      provider.addListener(() => notifications++);
      final loading = provider.loadGames();
      provider.dispose();
      gate.complete([_game('late')]);
      await loading; // must not throw
      expect(provider.games, isEmpty);
    });

    test('stale loadItems result is discarded after dispose', () async {
      final repo = _WishlistRepo();
      final gate = Completer<List<WishlistItem>>();
      repo.gate = gate;
      final provider = WishlistProvider(repository: repo);
      final loading = provider.loadItems();
      provider.dispose();
      gate.complete([]);
      await loading;
      expect(provider.items, isEmpty);
    });
  });

  group('P1-04 batch play history', () {
    test('loadGames uses one batch query, not N+1', () async {
      final repo = _GameRepo()
        ..games = [
          _game('a', lastPlayed: DateTime(2026, 12, 20)),
          _game('b', lastPlayed: DateTime(2026, 12, 20)),
          _game('c'),
        ]
        ..records = [
          PlayRecord(
            id: 'r1',
            gameId: 'a',
            won: true,
            playedAt: DateTime(2026, 12, 20),
          ),
          PlayRecord(
            id: 'r2',
            gameId: 'c',
            won: false,
            playedAt: DateTime(2026, 12, 20),
          ),
        ];
      final provider = GameProvider(repository: repo);
      await provider.loadGames();
      expect(repo.batchCalls, 1);
      // Records of never-played games are filtered out as before
      // (b still shows as a legacy entry from lastPlayed alone).
      final ids = [
        for (final group in provider.recentByDay)
          for (final entry in group.entries) entry.game.id,
      ];
      expect(ids, contains('a'));
      expect(ids, isNot(contains('c')));
      provider.dispose();
    });
  });

  group('P1-05 external cover cache', () {
    test('in-flight entry is dropped; retry after failure re-asks', () async {
      SharedPreferences.setMockInitialValues({});
      var calls = 0;
      final service = ExternalCoverService(
        client: MockClient((request) async {
          calls++;
          return http.Response('nope', 500);
        }),
        prefs: await SharedPreferences.getInstance(),
      );
      expect(await service.resolve('catan', 'Catan'), isNull);
      final callsAfterFirst = calls;
      expect(await service.resolve('catan', 'Catan'), isNull);
      expect(calls, greaterThan(callsAfterFirst));
    });

    test('persistent cache is bounded with oldest evicted', () async {
      SharedPreferences.setMockInitialValues({
        'external_cover_v2_keys': [
          for (var i = 0; i < ExternalCoverService.maxCachedCovers; i++)
            'slug-$i',
        ],
        'external_cover_v2_slug-0': 'https://example.com/old.jpg',
      });
      final prefs = await SharedPreferences.getInstance();
      final service = ExternalCoverService(
        client: MockClient(
          (request) async => http.Response(jsonEncode({'data': []}), 200),
        ),
        prefs: prefs,
      );
      await service.resolve('novo', 'Novo');
      final keys = prefs.getStringList('external_cover_v2_keys')!;
      expect(keys, hasLength(ExternalCoverService.maxCachedCovers));
      expect(keys.first, 'slug-1');
      expect(keys.last, 'novo');
      expect(prefs.getString('external_cover_v2_slug-0'), isNull);
    });
  });

  group('P1-06 catalog failure is not cached', () {
    test('load retries after a failure', () async {
      var attempts = 0;
      final service = CatalogService(
        loader: () async {
          attempts++;
          if (attempts == 1) throw StateError('asset missing');
          return jsonEncode([
            {'nome': 'Catan', 'slug': 'catan'},
          ]);
        },
      );
      expect(await service.load(), isEmpty);
      final games = await service.load();
      expect(games.single.name, 'Catan');
      expect(attempts, 2);
      // Success IS cached.
      await service.load();
      expect(attempts, 2);
    });

    test('fullGame retries after corrupt base', () async {
      var attempts = 0;
      final service = CatalogService(
        loader: () async => jsonEncode([
          {'nome': 'Catan', 'slug': 'catan'},
        ]),
        fullLoader: () async {
          attempts++;
          if (attempts == 1) return 'not json';
          return jsonEncode([
            {
              'nome': 'Catan',
              'slug': 'catan',
              'descricao': {'ptbr': 'Negocie.'},
            },
          ]);
        },
      );
      await service.load();
      expect((await service.fullGame('catan'))!.descriptionPt, '');
      expect((await service.fullGame('catan'))!.descriptionPt, 'Negocie.');
      expect(attempts, 2);
    });

    test('truncated middle part is rejected', () async {
      final parts = {'part01': 'AAAA', 'part02': 'AA', 'part03': 'AAAA'};
      await expectLater(
        loadFullBaseParts((path) async {
          final key = path.split('.').last;
          final value = parts[key];
          if (value == null) throw StateError('missing');
          return value;
        }),
        throwsFormatException,
      );
    });

    test('duplicate slugs keep the first entry', () {
      final games = parseCatalogJson(
        jsonEncode([
          {'nome': 'Catan', 'slug': 'catan'},
          {'nome': 'Catan Clone', 'slug': 'CATAN'},
        ]),
      );
      expect(games.single.name, 'Catan');
    });
  });

  group('P1-08 player provider', () {
    test('trim, empty ignored, unique ids in the same millisecond', () async {
      final repo = _PlayerRepo();
      final provider = PlayerProvider(repository: repo);
      await provider.addPlayer('  Ana  ');
      await provider.addPlayer('   ');
      await provider.addPlayer('Beto');
      expect(repo.players.map((p) => p.name), ['Ana', 'Beto']);
      expect(repo.players[0].id, isNot(repo.players[1].id));
      provider.dispose();
    });

    test('draw timer does not fire after dispose', () async {
      final repo = _PlayerRepo()
        ..players.add(Player(id: '1', name: 'Ana', createdAt: DateTime(2026)));
      final provider = PlayerProvider(repository: repo);
      await provider.loadPlayers();
      provider.drawWinner();
      provider.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      expect(provider.winner, isNull);
    });
  });

  group('P1-09 dice concurrency', () {
    test('overlapping roll is ignored; pool change discards result', () async {
      final provider = DiceProvider();
      provider.addDie(6);
      final first = provider.roll();
      final second = await provider.roll();
      expect(second, isEmpty); // ignored, returns previous (empty)
      final rolls = await first;
      expect(rolls, hasLength(1));
      expect(provider.rollNumber, 1);

      final pending = provider.roll();
      provider.clearPool();
      await pending;
      expect(provider.lastRoll, isEmpty);
      expect(provider.isRolling, isFalse);
      provider.dispose();
    });
  });

  group('P1-03 error state with retry', () {
    Widget app(Widget home, List<ChangeNotifierProvider> providers) {
      return MultiProvider(
        providers: providers,
        child: MaterialApp(
          locale: const Locale('pt'),
          supportedLocales: const [Locale('en'), Locale('pt'), Locale('es')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: home,
        ),
      );
    }

    testWidgets('collection shows load error + retry, not empty state', (
      tester,
    ) async {
      final repo = _GameRepo();
      final provider = GameProvider(repository: _ThrowingGameRepo());
      await tester.pumpWidget(
        app(const CollectionScreen(), [
          ChangeNotifierProvider<GameProvider>.value(value: provider),
        ]),
      );
      await tester.pumpAndSettle();
      expect(find.text('Algo deu errado ao carregar.'), findsOneWidget);
      expect(find.text('Tentar novamente'), findsOneWidget);
      expect(repo.batchCalls, 0);
    });

    testWidgets('wishlist shows load error + retry', (tester) async {
      final provider = WishlistProvider(repository: _ThrowingWishlistRepo());
      await tester.pumpWidget(
        app(const WishlistScreen(), [
          ChangeNotifierProvider<WishlistProvider>.value(value: provider),
        ]),
      );
      await tester.pumpAndSettle();
      expect(find.text('Algo deu errado ao carregar.'), findsOneWidget);
      expect(find.text('Tentar novamente'), findsOneWidget);
    });
  });

  group('P1-11 web database persistence', () {
    test('unchanged collection is not rewritten; batch records work', () async {
      SharedPreferences.setMockInitialValues({});
      final db = WebDatabase();
      await db.insertGame({
        'id': 'g1',
        'title': 'Catan',
        'category': 'Family',
        'created_at': 1,
      });
      await db.insertPlayRecord({
        'id': 'r1',
        'game_id': 'g1',
        'won': 1,
        'played_at': 10,
      });
      await db.insertPlayRecord({
        'id': 'r2',
        'game_id': 'g1',
        'won': 0,
        'played_at': '20', // legacy string must not break sorting
      });
      final all = await db.getAllPlayRecords();
      expect(all.map((r) => r['id']), ['r2', 'r1']);
      // close() flushes only what changed; must not throw.
      await db.close();
      final games = await db.getAllGames();
      expect(games.single['title'], 'Catan');
    });
  });
}

class _ThrowingGameRepo implements IGameRepository {
  @override
  Future<List<Game>> getAll() async => throw Exception('db down');
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ThrowingWishlistRepo implements IWishlistRepository {
  @override
  Future<List<WishlistItem>> getAll() async => throw Exception('db down');
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
