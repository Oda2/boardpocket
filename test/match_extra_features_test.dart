import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:boardpocket/data/database/database_helper.dart';
import 'package:boardpocket/data/database/native_database.dart';
import 'package:boardpocket/data/database/web_database.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/models/player.dart';
import 'package:boardpocket/data/models/score_session.dart';
import 'package:boardpocket/data/repositories/interfaces/player_repository_interface.dart';
import 'package:boardpocket/data/repositories/score_repository.dart';
import 'package:boardpocket/data/services/match_share_service.dart';
import 'package:boardpocket/data/services/score_engine.dart';
import 'package:boardpocket/data/services/score_share_snapshot.dart';
import 'package:boardpocket/data/services/score_sync_client.dart';
import 'package:boardpocket/core/utils/display_format.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/player_provider.dart';
import 'package:boardpocket/presentation/providers/score_provider.dart';
import 'package:boardpocket/presentation/screens/score_screen.dart';

import 'helpers/fake_repositories.dart';
import 'helpers/test_app.dart';

class _FakePlayers implements IPlayerRepository {
  final List<Player> items;
  _FakePlayers(this.items);
  @override
  Future<Player> create(Player player) async {
    items.add(player);
    return player;
  }

  @override
  Future<List<Player>> getAll() async => items;
  @override
  Future<void> delete(String id) async => items.removeWhere((p) => p.id == id);
}

Player _p(String id, String name) =>
    Player(id: id, name: name, createdAt: DateTime(2026));

Future<ScoreProvider> _providerWith(
  List<Player> players, {
  bool trackTime = true,
  String? judgeName,
  List<Map<String, int>> rounds = const [],
}) async {
  SharedPreferences.setMockInitialValues({});
  final repo = ScoreRepository(
    databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
  );
  final provider = ScoreProvider(repository: repo);
  await provider.create(
    title: 'Catan',
    players: players,
    mode: ScoreMode.free,
    trackTime: trackTime,
    judgeName: judgeName,
  );
  for (final round in rounds) {
    await provider.addRound(round);
  }
  return provider;
}

Widget Function(Widget) _providers({
  required List<Player> players,
  required ScoreProvider score,
}) =>
    (app) => MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => PlayerProvider(repository: _FakePlayers(players)),
        ),
        ChangeNotifierProvider(
          create: (_) => GameProvider(repository: MockGameRepository()),
        ),
        ChangeNotifierProvider<ScoreProvider>.value(value: score),
      ],
      child: app,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('match extra fields', () {
    test('session time tracking, judge and withdrawal round-trip', () {
      final started = DateTime(2026, 1, 1, 10);
      final finished = DateTime(2026, 1, 1, 11, 2, 3);
      final session = ScoreSession(
        id: 's1',
        gameTitle: 'Catan',
        judgeName: 'Carla',
        trackTime: false,
        startedAt: started,
        finishedAt: finished,
      );
      expect(session.trackedDuration, isNull);
      final tracked = session.copyWith(trackTime: true);
      expect(
        tracked.trackedDuration,
        const Duration(hours: 1, minutes: 2, seconds: 3),
      );
      final cleared = tracked.copyWith(clearJudge: true);
      expect(cleared.judgeName, isNull);
      expect(cleared.trackTime, isTrue);

      final restored = ScoreSession.fromMap(session.toMap());
      expect(restored.judgeName, 'Carla');
      expect(restored.trackTime, isFalse);
      expect(restored.trackedDuration, isNull);

      final legacy = ScoreSession.fromMap({'id': 'old', 'game_title': 'X'});
      expect(legacy.trackTime, isTrue);
      expect(legacy.judgeName, isNull);
      expect(
        ScoreSession.fromMap({
          'id': 'bool',
          'game_title': 'X',
          'track_time': false,
        }).trackTime,
        isFalse,
      );

      const player = ScoreSessionPlayer(
        sessionId: 's1',
        playerId: 'a',
        playerName: 'Ana',
        seatOrder: 0,
        withdrawnRound: 2,
      );
      expect(player.hasWithdrawn, isTrue);
      final playerBack = ScoreSessionPlayer.fromMap(player.toMap());
      expect(playerBack.withdrawnRound, 2);
      expect(playerBack.copyWith(clearWithdrawn: true).withdrawnRound, isNull);
    });

    test('game difficulty defaults to zero and is persisted', () {
      final now = DateTime(2026);
      final game = Game(
        id: 'g1',
        title: 'Catan',
        players: '3-4',
        time: '60m',
        category: 'Strategy',
        createdAt: now,
        updatedAt: now,
      );
      expect(game.difficulty, 0);
      expect(Game.fromMap(game.toMap()).difficulty, 0);
      expect(
        Game.fromMap({
          'id': 'legacy',
          'title': 'Old',
          'players': '2',
          'time': '30m',
          'category': 'Family',
        }).difficulty,
        0,
      );
      final rated = game.copyWith(difficulty: 3);
      expect(Game.fromMap(rated.toMap()).difficulty, 3);
    });
  });

  group('match withdrawal, judge and timer through storage', () {
    test(
      'withdrawn player keeps points, loses placement and skips rounds',
      () async {
        SharedPreferences.setMockInitialValues({});
        final repo = ScoreRepository(
          databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
        );
        final provider = ScoreProvider(repository: repo);
        final ana = _p('a', 'Ana');
        final beto = _p('b', 'Beto');
        final caio = _p('c', 'Caio');
        final id = await provider.create(
          title: 'Catan',
          players: [ana, beto, caio],
          mode: ScoreMode.free,
          judgeName: 'Carla',
          trackTime: false,
        );
        expect(provider.detail!.session.judgeName, 'Carla');
        expect(provider.detail!.session.trackTime, isFalse);
        await provider.addRound({'a': 10, 'b': 20, 'c': 30});
        await provider.withdrawPlayer('c');

        var detail = provider.detail!;
        final c = detail.players.firstWhere((p) => p.playerId == 'c');
        expect(c.withdrawnRound, 2);
        expect(c.finalTotal, isNull);
        expect(ScoreEngine.winnerIds(detail), ['b']);
        expect(ScoreEngine.placements(detail), {'b': 1, 'a': 2});
        expect(
          ScoreEngine.isWithdrawn(
            detail.players.firstWhere((p) => p.playerId == 'a'),
          ),
          isFalse,
        );

        // Points already scored stay; skipping the player does not add more.
        await provider.addRound({'a': 5, 'b': 1});
        detail = provider.detail!;
        expect(ScoreEngine.totals(detail), {'a': 15, 'b': 21, 'c': 30});
        expect(ScoreEngine.winnerIds(detail), ['b']);

        await provider.finish();
        detail = provider.detail!;
        expect(detail.session.status, 'finished');
        expect(detail.session.winnerPlayerId, 'b');
        final finishedC = detail.players.firstWhere((p) => p.playerId == 'c');
        expect(finishedC.finalTotal, 30);
        expect(finishedC.placement, isNull);
        expect(finishedC.withdrawnRound, 2);

        final audit = await repo.editMatch(
          id,
          title: 'Catan',
          gameId: null,
          judgeName: 'Novo Juiz',
          date: DateTime(2026, 12, 31),
          players: [
            (id: 'a', name: 'Ana'),
            (id: 'b', name: 'Beto'),
            (id: 'c', name: 'Caio'),
          ],
          roundsPoints: const [
            {'a': 10, 'b': 20, 'c': 30},
            {'a': 5, 'b': 1, 'c': 0},
          ],
        );
        expect(audit.map((e) => e.field), contains('judge'));
        final edited = await repo.getSession(id);
        expect(edited!.session.judgeName, 'Novo Juiz');
        expect(
          edited.players.firstWhere((p) => p.playerId == 'c').withdrawnRound,
          2,
        );
        expect(edited.session.winnerPlayerId, 'b');
        await provider.open(id);
        await provider.rematch();
        expect(provider.detail!.session.judgeName, 'Novo Juiz');
        expect(provider.detail!.session.trackTime, isFalse);
        expect(
          provider.detail!.players.every((p) => p.withdrawnRound == null),
          isTrue,
        );
      },
    );

    test(
      'share snapshot and guest rebuild keep judge, timer and withdrawn',
      () async {
        final provider = await _providerWith(
          [_p('a', 'Ana'), _p('b', 'Beto')],
          judgeName: 'Carla',
          trackTime: false,
          rounds: const [
            {'a': 10, 'b': 20},
          ],
        );
        await provider.withdrawPlayer('b');
        final detail = provider.detail!;
        final state = buildScoreShareState(detail, const {'live': 'Live'});
        expect(state['judgeName'], 'Carla');
        expect(state['timeTracking'], isFalse);
        final snapshotSession = state['session'] as Map;
        expect(snapshotSession['judgeName'], 'Carla');
        expect(snapshotSession['timeTracking'], isFalse);
        final roster = state['roster'] as List;
        final betoRoster =
            roster.firstWhere((r) => (r as Map)['id'] == 'b') as Map;
        expect(betoRoster['withdrawnRound'], 2);

        final rebuilt = ScoreSyncClient.detailFromState(state);
        expect(rebuilt.session.judgeName, 'Carla');
        expect(rebuilt.session.trackTime, isFalse);
        expect(
          rebuilt.players.firstWhere((p) => p.playerId == 'b').withdrawnRound,
          2,
        );
        // Winners exclude the withdrawn player in the rebuilt detail too.
        expect(ScoreEngine.winnerIds(rebuilt), ['a']);
        // The share card for photos/reels also leaves the withdrawn out.
        final share = MatchShareData.fromDetail(rebuilt);
        expect(share.standings.map((e) => e.name), ['Ana']);
      },
    );

    test('importSharedCopy keeps match settings and withdrawal', () async {
      SharedPreferences.setMockInitialValues({});
      final repo = ScoreRepository(
        databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
      );
      final provider = ScoreProvider(repository: repo);
      await provider.create(
        title: 'Catan',
        players: [_p('a', 'Ana'), _p('b', 'Beto')],
        mode: ScoreMode.free,
        judgeName: 'Carla',
        trackTime: false,
      );
      await provider.addRound({'a': 10, 'b': 20});
      await provider.withdrawPlayer('a');
      final source = provider.detail!;
      final copyId = await provider.importSharedCopy(source);
      final copy = await repo.getSession(copyId);
      expect(copy, isNotNull);
      expect(copy!.session.judgeName, 'Carla');
      expect(copy.session.trackTime, isFalse);
      expect(
        copy.players.firstWhere((p) => p.playerId == 'a').withdrawnRound,
        2,
      );
    });
  });

  group('match extra features UI', () {
    testWidgets('wizard configures judge and time tracking (default on)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final players = [_p('a', 'Ana'), _p('b', 'Beto')];
      final score = await _providerWith(players);
      await score.abandon();
      await pumpTestApp(
        tester,
        const ScoreScreen(),
        locale: const Locale('pt'),
        providers: _providers(players: players, score: score),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ana'));
      await tester.tap(find.text('Beto'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('score-judge-field')),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(
        find.byKey(const ValueKey('score-judge-field')),
        'Carla',
      );
      final trackSwitch = tester.widget<SwitchListTile>(
        find.byKey(const ValueKey('score-track-time-switch')),
      );
      expect(trackSwitch.value, isTrue);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('score-track-time-switch')),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const ValueKey('score-track-time-switch')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<SwitchListTile>(
              find.byKey(const ValueKey('score-track-time-switch')),
            )
            .value,
        isFalse,
      );

      await tester.tap(find.text('Começar'));
      await tester.pumpAndSettle();
      final detail = score.detail!;
      expect(detail.session.judgeName, 'Carla');
      expect(detail.session.trackTime, isFalse);
      expect(find.text('Juiz: Carla'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Text &&
              widget.data != null &&
              RegExp(r'^\d+:\d{2}(:\d{2})?$').hasMatch(widget.data!),
        ),
        findsNothing,
      );
    });

    testWidgets('finished match shows duration only when tracked', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final players = [_p('a', 'Ana'), _p('b', 'Beto')];
      ScoreSessionDetail detailFor(bool trackTime) => ScoreSessionDetail(
        session: ScoreSession(
          id: 's1',
          gameTitle: 'Catan',
          mode: ScoreMode.free,
          status: 'finished',
          trackTime: trackTime,
          judgeName: 'Carla',
          startedAt: DateTime(2026, 1, 1, 10),
          finishedAt: DateTime(2026, 1, 1, 11, 2, 3),
        ),
        players: const [
          ScoreSessionPlayer(
            sessionId: 's1',
            playerId: 'a',
            playerName: 'Ana',
            seatOrder: 0,
            finalTotal: 10,
            placement: 1,
          ),
          ScoreSessionPlayer(
            sessionId: 's1',
            playerId: 'b',
            playerName: 'Beto',
            seatOrder: 1,
            finalTotal: 5,
            placement: 2,
          ),
        ],
        rounds: const [],
      );

      Future<void> pumpWith(bool trackTime) async {
        final score = ScoreProvider(
          repository: ScoreRepository(
            databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
          ),
        )..detail = detailFor(trackTime);
        await pumpTestApp(
          tester,
          const ScoreScreen(readOnly: true),
          locale: const Locale('pt'),
          providers: _providers(players: players, score: score),
        );
        await tester.pumpAndSettle();
      }

      await pumpWith(true);
      expect(find.text('1:02:03'), findsOneWidget);
      expect(find.text('Juiz: Carla'), findsOneWidget);

      await pumpWith(false);
      expect(find.text('1:02:03'), findsNothing);
    });

    testWidgets('withdraw action marks player and skips them in next round', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final players = [_p('a', 'Ana'), _p('b', 'Beto'), _p('c', 'Caio')];
      final score = await _providerWith(
        players,
        judgeName: 'Carla',
        rounds: const [
          {'a': 10, 'b': 20, 'c': 30},
        ],
      );
      await pumpTestApp(
        tester,
        const ScoreScreen(),
        locale: const Locale('pt'),
        providers: _providers(players: players, score: score),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('score-withdraw-b')));
      await tester.pumpAndSettle();
      expect(find.text('Marcar desistência?'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('score-withdraw-confirm')));
      await tester.pumpAndSettle();

      final detail = score.detail!;
      expect(
        detail.players.firstWhere((p) => p.playerId == 'b').withdrawnRound,
        2,
      );
      expect(find.text('Desistiu'), findsOneWidget);

      await tester.tap(find.text('Lançar rodada'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('score-points-a')), findsOneWidget);
      expect(find.byKey(const ValueKey('score-points-b')), findsNothing);
      expect(find.byKey(const ValueKey('score-points-c')), findsOneWidget);
    });
  });
  group('schema v15 migration', () {
    test(
      'adds difficulty, timer, judge and withdrawal with safe defaults',
      () async {
        final path = join(await getDatabasesPath(), 'match_features_v15.db');
        await deleteDatabase(path);
        final old = await openDatabase(
          path,
          version: 14,
          onCreate: (db, _) async {
            await db.execute('''
            CREATE TABLE games (
              id TEXT PRIMARY KEY, title TEXT NOT NULL, image_path TEXT,
              players TEXT NOT NULL, time TEXT NOT NULL, category TEXT NOT NULL,
              min_players INTEGER, max_players INTEGER, play_time INTEGER,
              last_session_ms INTEGER, complexity REAL,
              total_plays INTEGER DEFAULT 0, wins INTEGER DEFAULT 0,
              losses INTEGER DEFAULT 0, win_rate REAL DEFAULT 0.0,
              last_played INTEGER, catalog_slug TEXT, description TEXT,
              rules_markdown TEXT, is_owned INTEGER NOT NULL DEFAULT 1,
              owner_name TEXT, created_at INTEGER NOT NULL,
              updated_at INTEGER NOT NULL
            )
          ''');
            await db.execute('''
            CREATE TABLE score_sessions (
              id TEXT PRIMARY KEY, game_id TEXT, game_title TEXT NOT NULL,
              mode TEXT NOT NULL, target_score INTEGER, total_rounds INTEGER,
              tie_break TEXT NOT NULL DEFAULT 'shared',
              allow_negative INTEGER NOT NULL DEFAULT 1,
              scoring_rule TEXT NOT NULL DEFAULT 'standard',
              scoring_config TEXT, status TEXT NOT NULL DEFAULT 'active',
              winner_player_id TEXT, started_at INTEGER NOT NULL,
              finished_at INTEGER, play_record_id TEXT
            )
          ''');
            await db.execute('''
            CREATE TABLE score_session_players (
              session_id TEXT NOT NULL, player_id TEXT NOT NULL,
              player_name TEXT NOT NULL, seat_order INTEGER NOT NULL,
              final_total INTEGER, placement INTEGER,
              eliminated_round INTEGER, group_index INTEGER,
              PRIMARY KEY (session_id, player_id)
            )
          ''');
          },
        );
        await old.insert('games', {
          'id': 'g1',
          'title': 'Catan',
          'players': '3-4',
          'time': '60m',
          'category': 'Strategy',
          'created_at': 1,
          'updated_at': 1,
        });
        await old.insert('score_sessions', {
          'id': 's1',
          'game_title': 'Catan',
          'mode': 'free',
          'started_at': 1,
        });
        await old.insert('score_session_players', {
          'session_id': 's1',
          'player_id': 'a',
          'player_name': 'Ana',
          'seat_order': 0,
        });
        await old.close();

        final native = NativeDatabase(dbName: 'match_features_v15.db');
        final db = await native.database;
        expect(await db.getVersion(), 17);
        final games = await db.query('games');
        expect(games.single['difficulty'], 0);
        expect(games.single['ludopedia_id'], isNull);
        final sessions = await db.query('score_sessions');
        expect(sessions.single['track_time'], 1);
        expect(sessions.single['judge_name'], isNull);
        final scorePlayers = await db.query('score_session_players');
        expect(scorePlayers.single['withdrawn_round'], isNull);
        await db.close();
        await deleteDatabase(path);
      },
    );

    test('formatMatchDuration keeps clock up to a day and compacts days', () {
      expect(
        formatMatchDuration(const Duration(hours: 1, minutes: 2, seconds: 3)),
        '1:02:03',
      );
      expect(formatMatchDuration(const Duration(hours: 25)), '1d');
    });
  });
}
