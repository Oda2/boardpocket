import 'package:material_ui/material_ui.dart';
import 'package:boardpocket/data/database/database_helper.dart';
import 'package:boardpocket/data/database/web_database.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/models/player.dart';
import 'package:boardpocket/data/models/play_record.dart';
import 'package:boardpocket/data/models/score_rule.dart';
import 'package:boardpocket/data/models/score_session.dart';
import 'package:boardpocket/data/repositories/game_repository.dart';
import 'package:boardpocket/data/repositories/score_repository.dart';
import 'package:boardpocket/data/services/score_engine.dart';
import 'package:boardpocket/data/services/score_share_snapshot.dart';
import 'package:boardpocket/data/services/score_rules.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';
import 'package:boardpocket/data/repositories/interfaces/player_repository_interface.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/player_provider.dart';
import 'package:boardpocket/presentation/providers/score_provider.dart';
import 'package:boardpocket/presentation/screens/score_screen.dart';

import 'helpers/fake_repositories.dart';
import 'helpers/test_app.dart';

ScoreSessionDetail detail(
  List<Map<String, int>> rounds, {
  int target = 200,
  ScoreMode mode = ScoreMode.target,
  ScoreRule scoringRule = ScoreRule.standard,
}) {
  return ScoreSessionDetail(
    session: ScoreSession(
      id: 's1',
      gameTitle: 'Flip7',
      mode: mode,
      targetScore: mode == ScoreMode.free ? null : target,
      scoringRule: scoringRule,
      startedAt: DateTime(2026),
    ),
    players: const [
      ScoreSessionPlayer(
        sessionId: 's1',
        playerId: 'a',
        playerName: 'Ana',
        seatOrder: 0,
      ),
      ScoreSessionPlayer(
        sessionId: 's1',
        playerId: 'b',
        playerName: 'Beto',
        seatOrder: 1,
      ),
    ],
    rounds: [
      for (var i = 0; i < rounds.length; i++)
        ScoreRound(
          id: 'r$i',
          sessionId: 's1',
          roundNumber: i + 1,
          createdAt: DateTime(2026),
          entries: rounds[i],
        ),
    ],
  );
}

Game _game(String id, String title) => Game(
  id: id,
  title: title,
  players: '2-4',
  time: '30m',
  category: 'Family',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

Future<Widget Function(Widget)> _providers({
  required List<Player> players,
  GameProvider? gameProvider,
  ScoreProvider? scoreProvider,
}) async {
  final playerRepo = _FakePlayers(players);
  final scoreRepo = scoreProvider == null
      ? ScoreRepository(
          databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
        )
      : null;
  return (app) => MultiProvider(
    providers: [
      ChangeNotifierProvider(
        create: (_) => PlayerProvider(repository: playerRepo),
      ),
      if (gameProvider != null)
        ChangeNotifierProvider<GameProvider>.value(value: gameProvider)
      else
        ChangeNotifierProvider(
          create: (_) => GameProvider(repository: MockGameRepository()),
        ),
      if (scoreProvider != null)
        ChangeNotifierProvider<ScoreProvider>.value(value: scoreProvider)
      else
        ChangeNotifierProvider(
          create: (_) => ScoreProvider(repository: scoreRepo!),
        ),
    ],
    child: app,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ScoreEngine', () {
    test('sums rounds and detects target only at round close', () {
      final d = detail([
        {'a': 120, 'b': 80},
        {'a': 90, 'b': 130},
      ]);
      expect(ScoreEngine.totals(d), {'a': 210, 'b': 210});
      expect(ScoreEngine.isFinished(d), isTrue);
      expect(ScoreEngine.winnerIds(d), ['a', 'b']);
      expect(ScoreEngine.placements(d), {'a': 1, 'b': 1});
    });

    test('builds cumulative curves and round winners', () {
      final d = detail([
        {'a': 120, 'b': 80},
        {'a': 50, 'b': 130},
        {'a': 20},
      ]);
      expect(ScoreEngine.cumulativeSeries(d), {
        'a': [120, 170, 190],
        'b': [80, 210, 210],
      });
      expect(ScoreEngine.roundBestIds(d, 0), ['a']);
      expect(ScoreEngine.roundBestIds(d, 1), ['b']);
      expect(ScoreEngine.roundBestIds(d, 2), ['a']);
    });

    test('free mode never finishes automatically', () {
      final base = detail([
        {'a': 500, 'b': 1},
      ]);
      final d = ScoreSessionDetail(
        session: ScoreSession(
          id: 's1',
          gameTitle: 'Free',
          mode: ScoreMode.free,
          targetScore: null,
          startedAt: DateTime(2026),
        ),
        players: base.players,
        rounds: base.rounds,
      );
      expect(ScoreEngine.isFinished(d), isFalse);
      expect(ScoreEngine.standings(d).first.playerId, 'a');
    });

    test('scoring rule lowest makes the lowest total win', () {
      final d = detail([
        {'a': 90, 'b': 40},
        {'a': 10, 'b': 30},
      ], scoringRule: ScoreRule.lowest);
      expect(ScoreEngine.totals(d), {'a': 100, 'b': 70});
      expect(ScoreEngine.winnerIds(d), ['b']);
      expect(ScoreEngine.standings(d).first.playerId, 'b');
      expect(ScoreEngine.roundBestIds(d, 0), ['b']);
    });

    test('catan rule weights category counts', () {
      const counts = {
        'settlement': 3,
        'city': 1,
        'vp_card': 2,
        'longest_road': 1,
        'largest_army': 1,
      };
      expect(ScoreRules.pointsFor(ScoreRule.catan, counts), 11);
      expect(ScoreRules.of(ScoreRule.catan).usesCategories, isTrue);
      expect(ScoreRules.of(ScoreRule.standard).usesCategories, isFalse);
    });

    test('custom rule weights arbitrary labeled categories', () {
      const categories = [
        ScoreCategory('city_done', 2, label: 'Cidades'),
        ScoreCategory('penalty', -1, label: 'Penalidade'),
        ScoreCategory('bonus', 10, label: 'Bônus'),
      ];
      final rule = ScoreRules.of(
        ScoreRule.custom,
        customCategories: categories,
      );
      expect(rule.usesCategories, isTrue);
      expect(rule.categories, hasLength(3));
      expect(
        ScoreRules.pointsFor(ScoreRule.custom, {
          'city_done': 3,
          'penalty': 2,
          'bonus': 1,
        }, customCategories: categories),
        14,
      );
      final session = ScoreSession(
        id: 's1',
        gameTitle: 'Carcassonne',
        scoringRule: ScoreRule.custom,
        customCategories: categories,
        startedAt: DateTime(2026),
      );
      final restored = ScoreSession.fromMap(session.toMap());
      expect(restored.scoringRule, ScoreRule.custom);
      expect(restored.customCategories.map((c) => c.id), [
        'city_done',
        'penalty',
        'bonus',
      ]);
      expect(restored.customCategories.map((c) => c.label), [
        'Cidades',
        'Penalidade',
        'Bônus',
      ]);
      expect(restored.customCategories.map((c) => c.points), [2, -1, 10]);
      expect(
        ScoreSession.fromMap({
          'id': 'bad',
          'game_title': 'X',
          'scoring_config': 'not json',
        }).customCategories,
        isEmpty,
      );
      final parsed = ScoreCategory.fromMap({
        'id': 'raw',
        'points': '5',
        'label': 'Raw',
      });
      expect(parsed.points, 5);
      expect(parsed.copyWith(id: 'new').id, 'new');
      expect(parsed.copyWith(points: 8).points, 8);
      expect(parsed.copyWith(label: 'Renamed').label, 'Renamed');
    });

    test('fixed rounds, lowest grouped finish and group standings order', () {
      final fixed = ScoreSessionDetail(
        session: ScoreSession(
          id: 'f1',
          gameTitle: 'Fixed',
          mode: ScoreMode.fixedRounds,
          totalRounds: 2,
          startedAt: DateTime(2026),
        ),
        players: const [
          ScoreSessionPlayer(
            sessionId: 'f1',
            playerId: 'a',
            playerName: 'Ana',
            seatOrder: 0,
          ),
        ],
        rounds: [
          ScoreRound(
            id: 'r1',
            sessionId: 'f1',
            roundNumber: 1,
            createdAt: DateTime(2026),
            entries: const {'a': 1},
          ),
        ],
      );
      expect(ScoreEngine.isFinished(fixed), isFalse);
      final low = ScoreSessionDetail(
        session: ScoreSession(
          id: 'l1',
          gameTitle: 'Low teams',
          mode: ScoreMode.lowest,
          targetScore: 10,
          startedAt: DateTime(2026),
        ),
        players: const [
          ScoreSessionPlayer(
            sessionId: 'l1',
            playerId: 'a',
            playerName: 'Ana',
            seatOrder: 0,
            groupIndex: 1,
          ),
          ScoreSessionPlayer(
            sessionId: 'l1',
            playerId: 'b',
            playerName: 'Beto',
            seatOrder: 1,
            groupIndex: 1,
          ),
          ScoreSessionPlayer(
            sessionId: 'l1',
            playerId: 'c',
            playerName: 'Caio',
            seatOrder: 2,
            groupIndex: 2,
          ),
        ],
        rounds: [
          ScoreRound(
            id: 'lr1',
            sessionId: 'l1',
            roundNumber: 1,
            createdAt: DateTime(2026),
            entries: const {'a': 4, 'b': 2, 'c': 3},
          ),
        ],
      );
      expect(ScoreEngine.groupEntries(low).first.isGroup, isTrue);
      expect(ScoreEngine.groupStandings(low).first.groupIndex, 2);
      expect(ScoreEngine.winnerIds(low), ['c']);
      expect(ScoreEngine.isFinished(low), isFalse);
      final reached = ScoreSessionDetail(
        session: low.session,
        players: low.players,
        rounds: [
          ScoreRound(
            id: 'lr2',
            sessionId: 'l1',
            roundNumber: 2,
            createdAt: DateTime(2026),
            entries: const {'c': 12},
          ),
        ],
      );
      expect(ScoreEngine.isFinished(reached), isTrue);
      expect(fixed.rounds, hasLength(1));
    });

    test('share snapshot lists groups with summed last round and winner', () {
      ScoreSessionDetail make(String status) => ScoreSessionDetail(
        session: ScoreSession(
          id: 's1',
          gameTitle: 'Teams',
          targetScore: 50,
          status: status,
          startedAt: DateTime(2026),
        ),
        players: const [
          ScoreSessionPlayer(
            sessionId: 's1',
            playerId: 'a',
            playerName: 'Ana',
            seatOrder: 0,
            groupIndex: 1,
          ),
          ScoreSessionPlayer(
            sessionId: 's1',
            playerId: 'b',
            playerName: 'Beto',
            seatOrder: 1,
            groupIndex: 1,
          ),
          ScoreSessionPlayer(
            sessionId: 's1',
            playerId: 'c',
            playerName: 'Caio',
            seatOrder: 2,
            groupIndex: 2,
          ),
          ScoreSessionPlayer(
            sessionId: 's1',
            playerId: 'e',
            playerName: 'Eva',
            seatOrder: 3,
          ),
        ],
        rounds: [
          ScoreRound(
            id: 'r1',
            sessionId: 's1',
            roundNumber: 1,
            createdAt: DateTime(2026),
            entries: const {'a': 10, 'b': 5, 'c': 9, 'e': 2},
          ),
        ],
      );
      final active = buildScoreShareState(make('active'), {'group': 'Team'});
      final players = (active['players'] as List).cast<Map<String, Object?>>();
      expect(players, hasLength(3));
      expect(players.first['name'], 'Team 1 · Ana, Beto');
      expect(players.first['total'], 15);
      expect(players.first['lastRound'], 15);
      expect(players.first['winner'], false);
      expect(players.last['name'], 'Eva');
      expect(players.last['total'], 2);
      expect(active['lowerIsBetter'], false);

      final finished = buildScoreShareState(make('finished'), {});
      final donePlayers = (finished['players'] as List)
          .cast<Map<String, Object?>>();
      expect(donePlayers.first['winner'], true);
      expect(donePlayers.first['placement'], 1);
    });

    test('group totals, placements, winners and round wins use team sums', () {
      final d = ScoreSessionDetail(
        session: ScoreSession(
          id: 's1',
          gameTitle: 'Teams',
          targetScore: 20,
          startedAt: DateTime(2026),
        ),
        players: const [
          ScoreSessionPlayer(
            sessionId: 's1',
            playerId: 'a',
            playerName: 'Ana',
            seatOrder: 0,
            groupIndex: 1,
          ),
          ScoreSessionPlayer(
            sessionId: 's1',
            playerId: 'b',
            playerName: 'Beto',
            seatOrder: 1,
            groupIndex: 1,
          ),
          ScoreSessionPlayer(
            sessionId: 's1',
            playerId: 'c',
            playerName: 'Caio',
            seatOrder: 2,
            groupIndex: 2,
          ),
          ScoreSessionPlayer(
            sessionId: 's1',
            playerId: 'd',
            playerName: 'Duda',
            seatOrder: 3,
            groupIndex: 2,
          ),
        ],
        rounds: [
          ScoreRound(
            id: 'r1',
            sessionId: 's1',
            roundNumber: 1,
            createdAt: DateTime(2026),
            entries: const {'a': 10, 'b': 5, 'c': 8, 'd': 8},
          ),
          ScoreRound(
            id: 'r2',
            sessionId: 's1',
            roundNumber: 2,
            createdAt: DateTime(2026),
            entries: const {'a': 10, 'b': 0, 'c': 2, 'd': 0},
          ),
        ],
      );
      expect(ScoreEngine.usesGroups(d), isTrue);
      expect(ScoreEngine.totals(d), {'a': 20, 'b': 5, 'c': 10, 'd': 8});
      final entries = ScoreEngine.groupEntries(d);
      expect(entries.map((e) => e.groupIndex), [1, 2]);
      expect(entries.map((e) => e.total), [25, 18]);
      expect(ScoreEngine.groupStandings(d).first.total, 25);
      expect(ScoreEngine.groupPlacements(d), {'group:1': 1, 'group:2': 2});
      expect(ScoreEngine.placements(d), {'a': 1, 'b': 1, 'c': 2, 'd': 2});
      expect(ScoreEngine.winnerIds(d), ['a', 'b']);
      expect(ScoreEngine.isFinished(d), isTrue);
      expect(ScoreEngine.topScore(d), 25);
      expect(ScoreEngine.roundBestIds(d, 0), ['c', 'd']);
      expect(ScoreEngine.roundBestIds(d, 1), ['a', 'b']);

      // Finished history without rounds stores one team total per member;
      // groupEntries must not add it up once per person.
      final snapshot = ScoreSessionDetail(
        session: d.session.copyWith(status: 'finished'),
        players: const [
          ScoreSessionPlayer(
            sessionId: 's1',
            playerId: 'a',
            playerName: 'Ana',
            seatOrder: 0,
            finalTotal: 25,
            placement: 1,
            groupIndex: 1,
          ),
          ScoreSessionPlayer(
            sessionId: 's1',
            playerId: 'b',
            playerName: 'Beto',
            seatOrder: 1,
            finalTotal: 25,
            placement: 1,
            groupIndex: 1,
          ),
        ],
        rounds: const [],
      );
      expect(ScoreEngine.groupEntries(snapshot).single.total, 25);
      expect(ScoreEngine.placements(snapshot), {'a': 1, 'b': 1});
      expect(ScoreEngine.winnerIds(snapshot), ['a', 'b']);
    });
  });

  group('ScoreRepository web storage', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('creates, scores, waits for choice and finishes', () async {
      final repo = ScoreRepository(
        databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
      );
      await repo.createSession(
        ScoreSession(
          id: 's1',
          gameTitle: 'Flip7',
          targetScore: 200,
          startedAt: DateTime(2026),
        ),
        const [
          ScoreSessionPlayer(
            sessionId: 's1',
            playerId: 'a',
            playerName: 'Ana',
            seatOrder: 0,
          ),
          ScoreSessionPlayer(
            sessionId: 's1',
            playerId: 'b',
            playerName: 'Beto',
            seatOrder: 1,
          ),
        ],
      );
      await repo.addRound('s1', {'a': 150, 'b': 100});
      var loaded = await repo.getSession('s1');
      expect(loaded!.session.status, 'active');
      await repo.undoLastRound('s1');
      loaded = await repo.getSession('s1');
      expect(loaded!.rounds, isEmpty);
      await repo.addRound('s1', {'a': 210, 'b': 100});
      loaded = await repo.getSession('s1');
      // Reaching the target keeps the session active so the UI can ask
      // whether to end the game or continue for the other placements.
      expect(loaded!.session.status, 'active');
      expect(loaded.session.winnerPlayerId, isNull);
      await repo.finishSession('s1');
      loaded = await repo.getSession('s1');
      expect(loaded!.session.status, 'finished');
      expect(loaded.session.winnerPlayerId, 'a');
      expect(loaded.players.first.finalTotal, 210);
    });

    test('backup sections round-trip and old backup is tolerated', () async {
      final db = WebDatabase();
      await db.insertScoreSession(
        ScoreSession(
          id: 's1',
          gameTitle: 'Flip7',
          startedAt: DateTime(2026),
        ).toMap(),
        const [],
      );
      final exported = await db.exportAllData();
      expect((exported['score_sessions'] as List).length, 1);
      final restored = WebDatabase();
      await restored.importAllData(exported);
      expect(await restored.getScoreSession('s1'), isNotNull);
      await restored.importAllData({'games': []});
      expect(await restored.getScoreSession('s1'), isNull);
    });

    test('persists scoring rule and links a tracked game', () async {
      final repo = ScoreRepository(
        databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
      );
      await repo.createSession(
        ScoreSession(
          id: 's1',
          gameTitle: 'Catan',
          scoringRule: ScoreRule.catan,
          startedAt: DateTime(2026),
        ),
        const [
          ScoreSessionPlayer(
            sessionId: 's1',
            playerId: 'a',
            playerName: 'Ana',
            seatOrder: 0,
          ),
        ],
      );
      var loaded = await repo.getSession('s1');
      expect(loaded!.session.scoringRule, ScoreRule.catan);
      await repo.linkGame('s1', 'tracked-1');
      loaded = await repo.getSession('s1');
      expect(loaded!.session.gameId, 'tracked-1');
      expect(loaded.session.scoringRule, ScoreRule.catan);
    });

    test(
      'persists custom categories and group assignments through finish',
      () async {
        final repo = ScoreRepository(
          databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
        );
        await repo.createSession(
          ScoreSession(
            id: 's2',
            gameTitle: 'Carcassonne',
            scoringRule: ScoreRule.custom,
            customCategories: const [
              ScoreCategory('city_done', 2, label: 'Cidades'),
              ScoreCategory('penalty', -1, label: 'Penalidade'),
            ],
            startedAt: DateTime(2026),
          ),
          const [
            ScoreSessionPlayer(
              sessionId: 's2',
              playerId: 'a',
              playerName: 'Ana',
              seatOrder: 0,
              groupIndex: 1,
            ),
            ScoreSessionPlayer(
              sessionId: 's2',
              playerId: 'b',
              playerName: 'Beto',
              seatOrder: 1,
              groupIndex: 1,
            ),
            ScoreSessionPlayer(
              sessionId: 's2',
              playerId: 'c',
              playerName: 'Caio',
              seatOrder: 2,
              groupIndex: 2,
            ),
            ScoreSessionPlayer(
              sessionId: 's2',
              playerId: 'd',
              playerName: 'Duda',
              seatOrder: 3,
              groupIndex: 2,
            ),
          ],
        );
        await repo.addRound('s2', {'a': 4, 'b': 2, 'c': 1, 'd': 1});
        await repo.finishSession('s2');
        final loaded = await repo.getSession('s2');
        expect(loaded!.session.scoringRule, ScoreRule.custom);
        expect(loaded.session.customCategories.map((c) => c.label), [
          'Cidades',
          'Penalidade',
        ]);
        expect(loaded.session.customCategories.first.points, 2);
        final byId = {for (final p in loaded.players) p.playerId: p};
        expect(byId['a']!.groupIndex, 1);
        expect(byId['b']!.groupIndex, 1);
        expect(byId['c']!.groupIndex, 2);
        expect(byId['d']!.groupIndex, 2);
        expect(byId['a']!.finalTotal, 6);
        expect(byId['b']!.finalTotal, 6);
        expect(byId['c']!.finalTotal, 2);
        expect(byId['d']!.finalTotal, 2);
        expect(byId['a']!.placement, 1);
        expect(byId['b']!.placement, 1);
        expect(byId['c']!.placement, 2);
        expect(byId['d']!.placement, 2);
      },
    );

    test('lists sessions, abandons, refuses missing, and deletes', () async {
      final repo = ScoreRepository(
        databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
      );
      expect(ScoreRepository(), isNotNull);
      await expectLater(repo.addRound('missing', const {}), throwsStateError);
      await repo.createSession(
        ScoreSession(
          id: 's1',
          gameTitle: 'Solo',
          scoringRule: ScoreRule.standard,
          startedAt: DateTime(2026),
        ),
        const [
          ScoreSessionPlayer(
            sessionId: 's1',
            playerId: 'a',
            playerName: 'Ana',
            seatOrder: 0,
          ),
        ],
      );
      expect((await repo.getActiveSessions()).single.id, 's1');
      expect((await repo.getAllSessions()).single.id, 's1');
      await repo.addRound('s1', {'a': 5});
      await repo.undoLastRound('s1');
      expect((await repo.getSession('s1'))!.rounds, isEmpty);
      await repo.addRound('s1', {'a': 5});
      await repo.finishSession('s1');
      final history = await repo.getFinishedHistory();
      expect(history.single.session.id, 's1');
      await repo.abandonSession('s1');
      expect((await repo.getSession('s1'))!.session.status, 'abandoned');
      expect(await repo.deleteSession('s1'), 1);
      expect(await repo.getSession('s1'), isNull);
    });

    test('ScoreProvider undo, abandon, rematch and lastConfigFor', () async {
      final repo = ScoreRepository(
        databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
      );
      final provider = ScoreProvider(repository: repo);
      expect(ScoreProvider(), isNotNull);
      const categories = [ScoreCategory('city', 2, label: 'Cidade')];
      final id = await provider.create(
        title: 'Carcassonne',
        players: [
          Player(id: 'a', name: 'Ana', createdAt: DateTime(2026)),
          Player(id: 'b', name: 'Beto', createdAt: DateTime(2026)),
          Player(id: 'c', name: 'Caio', createdAt: DateTime(2026)),
        ],
        mode: ScoreMode.target,
        target: 30,
        gameId: 'g1',
        scoringRule: ScoreRule.custom,
        customCategories: categories,
        playerGroups: const {'a': 1, 'b': 1, 'c': 2},
      );
      expect(provider.lastConfigFor(gameId: 'g1')!.id, id);
      await provider.addRound({'a': 4, 'b': 2, 'c': 1});
      await provider.undo();
      expect(provider.detail!.rounds, isEmpty);
      await provider.addRound({'a': 8, 'b': 4, 'c': 3});
      await provider.finish();
      expect(provider.detail!.session.status, 'finished');
      await provider.rematch();
      final rematch = provider.detail!;
      expect(rematch.session.id, isNot(id));
      expect(rematch.session.status, 'active');
      expect(rematch.session.scoringRule, ScoreRule.custom);
      expect(rematch.session.customCategories.single.label, 'Cidade');
      expect(rematch.players.map((p) => p.groupIndex), [1, 1, 2]);
      expect(rematch.session.mode, ScoreMode.target);
      expect(rematch.session.targetScore, 30);
      expect(rematch.session.gameId, 'g1');
      await provider.abandon();
      expect(provider.detail, isNull);
    });
  });

  test('play records and sessions tolerate the new tracking fields', () {
    expect(PlayRecord.fromMap({'id': 'p1'}).outcomeRecorded, isTrue);
    final neutral = PlayRecord(
      id: 'p2',
      gameId: 'g1',
      won: false,
      playedAt: DateTime(2026),
      outcomeRecorded: false,
    );
    expect(PlayRecord.fromMap(neutral.toMap()).outcomeRecorded, isFalse);
    expect(
      ScoreSession.fromMap({'id': 's1', 'game_title': 'X'}).scoringRule,
      ScoreRule.standard,
    );
    final catan = ScoreSession(
      id: 's2',
      gameTitle: 'Catan',
      scoringRule: ScoreRule.catan,
      startedAt: DateTime(2026),
    );
    expect(ScoreSession.fromMap(catan.toMap()).scoringRule, ScoreRule.catan);
  });

  test('player owner flag round-trips tolerantly', () {
    final player = Player(
      id: 'a',
      name: 'Ana',
      createdAt: DateTime(2026),
      isOwner: true,
    );
    expect(Player.fromMap(player.toMap()).isOwner, isTrue);
    expect(
      Player.fromMap({'id': 'a', 'name': 'Ana', 'created_at': 0}).isOwner,
      isFalse,
    );
  });

  testWidgets(
    'score screen suggests a saved game and opens the target result dialog',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final gameRepo = MockGameRepository();
      await gameRepo.create(_game('g1', 'Catan'));
      final gameProvider = GameProvider(repository: gameRepo);
      final players = [
        Player(id: 'a', name: 'Ana', createdAt: DateTime(2026)),
        Player(id: 'b', name: 'Beto', createdAt: DateTime(2026)),
      ];
      await pumpTestApp(
        tester,
        const ScoreScreen(),
        providers: await _providers(
          players: players,
          gameProvider: gameProvider,
        ),
      );
      await tester.pumpAndSettle();

      // Wizard step 1: who plays. Step 2: game suggestion.
      await tester.tap(find.text('Ana'));
      await tester.tap(find.text('Beto'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Catan'), findsOneWidget);
      await tester.tap(find.text('Catan'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, 'Catan'), findsOneWidget);
      // Catan's catalog preset selects its category rule; this case
      // exercises plain point entry, so switch back to standard in the
      // Personalizado step.
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('score-rule-standard')),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('score-rule-standard')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Catan · Ana and Beto'), findsOneWidget);
      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();

      expect(find.text('Add round'), findsOneWidget);
      await tester.tap(find.text('Add round'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '210');
      await tester.enterText(find.byType(TextField).last, '100');
      await tester.tap(find.text('Add round').last);
      await tester.pumpAndSettle();

      expect(find.text('Ana reached the highest score!'), findsOneWidget);
      expect(find.text('Continue for 2nd place'), findsOneWidget);
      await tester.tap(find.text('End game'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Winner: Ana'), findsOneWidget);
    },
  );

  testWidgets('score screen preselects the game opened from its detail page', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final gameRepo = MockGameRepository();
    await gameRepo.create(_game('g1', 'Catan'));
    await pumpTestApp(
      tester,
      const ScoreScreen(initialGameId: 'g1'),
      providers: await _providers(
        players: [
          Player(id: 'a', name: 'Ana', createdAt: DateTime(2026)),
          Player(id: 'b', name: 'Beto', createdAt: DateTime(2026)),
        ],
        gameProvider: GameProvider(repository: gameRepo),
      ),
    );
    await tester.pumpAndSettle();

    // The preselected game rides along as a chip on step 1 and is
    // already filled in on step 2.
    expect(find.widgetWithText(Chip, 'Catan'), findsOneWidget);
    await tester.tap(find.text('Ana'));
    await tester.tap(find.text('Beto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Catan'), findsOneWidget);
    expect(find.widgetWithText(Chip, 'Catan'), findsOneWidget);
  });

  testWidgets('continuing after the target keeps the match active', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final players = [
      Player(id: 'a', name: 'Ana', createdAt: DateTime(2026)),
      Player(id: 'b', name: 'Beto', createdAt: DateTime(2026)),
    ];
    await pumpTestApp(
      tester,
      const ScoreScreen(),
      providers: await _providers(players: players),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ana'));
    await tester.tap(find.text('Beto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add round'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '210');
    await tester.enterText(find.byType(TextField).last, '100');
    await tester.tap(find.text('Add round').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue for 2nd place'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Winner:'), findsNothing);
    expect(find.textContaining('Target reached'), findsOneWidget);
    expect(find.text('Add round'), findsOneWidget);

    await tester.tap(find.text('Add round'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '0');
    await tester.enterText(find.byType(TextField).last, '50');
    await tester.tap(find.text('Add round').last);
    await tester.pumpAndSettle();
    // The target was already acknowledged: no second dialog.
    expect(find.text('End game'), findsNothing);
    await tester.tap(find.text('Finish match'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Winner: Ana'), findsOneWidget);
  });

  testWidgets('round analysis shows cumulative curves and round breakdown', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final repo = ScoreRepository(
      databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
    );
    await repo.createSession(
      ScoreSession(
        id: 's1',
        gameTitle: 'Catan',
        targetScore: 200,
        startedAt: DateTime(2026),
      ),
      const [
        ScoreSessionPlayer(
          sessionId: 's1',
          playerId: 'a',
          playerName: 'Ana',
          seatOrder: 0,
        ),
        ScoreSessionPlayer(
          sessionId: 's1',
          playerId: 'b',
          playerName: 'Beto',
          seatOrder: 1,
        ),
      ],
    );
    await repo.addRound('s1', {'a': 120, 'b': 80});
    await repo.addRound('s1', {'a': 90, 'b': 130});
    final scoreProvider = ScoreProvider(repository: repo);
    await scoreProvider.open('s1');

    await pumpTestApp(
      tester,
      const ScoreScreen(),
      providers: await _providers(
        players: [
          Player(id: 'a', name: 'Ana', createdAt: DateTime(2026)),
          Player(id: 'b', name: 'Beto', createdAt: DateTime(2026)),
        ],
        scoreProvider: scoreProvider,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Round analysis'));
    await tester.pumpAndSettle();

    expect(find.byType(LineChart), findsOneWidget);
    expect(find.text('Round-by-round analysis'), findsOneWidget);
    expect(find.text('Round 1'), findsOneWidget);
    expect(find.text('Round 2'), findsOneWidget);
    expect(find.text('Best: Ana'), findsOneWidget);
    expect(find.text('Best: Beto'), findsOneWidget);
    expect(find.text('Total: 210'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  group('Tracked games outside the collection', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('neutral tracked play counts as a play without win or loss', () async {
      final db = WebDatabase();
      final repo = GameRepository(
        databaseHelper: DatabaseHelper.withInterface(db),
      );
      await repo.create(_game('g1', 'Catan'));
      await repo.recordPlay('g1', true, durationMs: 1000);
      var loaded = (await repo.getById('g1'))!;
      expect(loaded.totalPlays, 1);
      expect(loaded.wins, 1);

      await repo.recordTrackedPlay('g1', null, durationMs: 2000);
      loaded = (await repo.getById('g1'))!;
      expect(loaded.totalPlays, 2);
      expect(loaded.wins, 1);
      expect(loaded.losses, 0);

      final history = await repo.getPlayHistory('g1');
      final neutral = history.firstWhere((r) => !r.outcomeRecorded);
      expect(neutral.won, isFalse);
      await repo.deletePlayRecord('g1', neutral);
      loaded = (await repo.getById('g1'))!;
      expect(loaded.totalPlays, 1);
      expect(loaded.wins, 1);
      expect(loaded.losses, 0);
    });

    test(
      'provider separates owned games and can add tracked to collection',
      () async {
        final db = WebDatabase();
        final repo = GameRepository(
          databaseHelper: DatabaseHelper.withInterface(db),
        );
        final provider = GameProvider(repository: repo);
        await provider.loadGames();

        final tracked = await provider.recordScorePlay(
          title: 'Wingspan',
          won: null,
          durationMs: 90000,
        );
        expect(tracked, isNotNull);
        expect(tracked!.isOwned, isFalse);
        expect(tracked.totalPlays, 1);
        expect(provider.games, isEmpty);
        expect(provider.allGames.single.title, 'Wingspan');
        expect(provider.outsideCollectionGames.single.title, 'Wingspan');
        expect(provider.totalPlays, 1);
        expect(
          provider.recentByDay
              .expand((group) => group.entries)
              .single
              .game
              .title,
          'Wingspan',
        );

        await provider.addToCollection(tracked.id);
        expect(provider.games.single.id, tracked.id);
        expect(provider.games.single.isOwned, isTrue);
        expect(provider.outsideCollectionGames, isEmpty);
      },
    );
  });

  testWidgets('finishing a free-form match records a tracked game', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final helper = DatabaseHelper.withInterface(WebDatabase());
    final gameRepo = GameRepository(databaseHelper: helper);
    final gameProvider = GameProvider(repository: gameRepo);
    await gameProvider.loadGames();
    final scoreProvider = ScoreProvider(
      repository: ScoreRepository(databaseHelper: helper),
    );
    final players = [
      Player(id: 'a', name: 'Ana', createdAt: DateTime(2026)),
      Player(id: 'b', name: 'Beto', createdAt: DateTime(2026)),
    ];
    await pumpTestApp(
      tester,
      const ScoreScreen(),
      providers: await _providers(
        players: players,
        gameProvider: gameProvider,
        scoreProvider: scoreProvider,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ana'));
    await tester.tap(find.text('Beto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Wingspan');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add round'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '45');
    await tester.enterText(find.byType(TextField).last, '30');
    await tester.tap(find.text('Add round').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Finish match'));
    await tester.pumpAndSettle();

    expect(gameProvider.games, isEmpty);
    final tracked = gameProvider.outsideCollectionGames.single;
    expect(tracked.title, 'Wingspan');
    expect(tracked.isOwned, isFalse);
    expect(tracked.totalPlays, 1);
    expect(tracked.wins, 0);
    expect(tracked.losses, 0);
    expect(scoreProvider.detail!.session.gameId, tracked.id);
    final history = await gameRepo.getPlayHistory(tracked.id);
    expect(history.single.outcomeRecorded, isFalse);
  });

  testWidgets('catan rule uses category entries and previews round points', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final repo = ScoreRepository(
      databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
    );
    final scoreProvider = ScoreProvider(repository: repo);
    final players = [
      Player(id: 'a', name: 'Ana', createdAt: DateTime(2026)),
      Player(id: 'b', name: 'Beto', createdAt: DateTime(2026)),
    ];
    await pumpTestApp(
      tester,
      const ScoreScreen(),
      providers: await _providers(
        players: players,
        scoreProvider: scoreProvider,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ana'));
    await tester.tap(find.text('Beto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    // Catan's scoring preset comes from the catalog entry for the game.
    await tester.enterText(find.byType(TextField).first, 'Catan');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.textContaining('Count settlements'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('Count settlements'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('score-rule-catan')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ListTile>(
            find.descendant(
              of: find.byKey(const ValueKey('score-rule-catan')),
              matching: find.byType(ListTile),
            ),
          )
          .selected,
      isTrue,
    );
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(scoreProvider.detail!.session.scoringRule, ScoreRule.catan);

    await tester.tap(find.text('Add round'));
    await tester.pumpAndSettle();
    for (final id in ['settlement', 'city', 'vp_card', 'longest_road']) {
      await tester.tap(find.byKey(ValueKey('score-cat-add-a-$id')));
    }
    await tester.ensureVisible(
      find.byKey(const ValueKey('score-cat-add-b-settlement')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('score-cat-add-b-settlement')));
    await tester.tap(find.byKey(const ValueKey('score-cat-add-b-settlement')));
    await tester.pump();
    expect(find.text('This round: 6'), findsOneWidget);
    expect(find.text('This round: 2'), findsOneWidget);
    await tester.ensureVisible(find.text('Add round').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add round').last);
    await tester.pumpAndSettle();

    expect(ScoreEngine.totals(scoreProvider.detail!), {'a': 6, 'b': 2});
    final reloaded = await repo.getSession(scoreProvider.detail!.session.id);
    expect(reloaded!.session.scoringRule, ScoreRule.catan);
    expect(ScoreEngine.totals(reloaded), {'a': 6, 'b': 2});
  });

  testWidgets('outside collection game is preselected and marked in setup', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final gameRepo = MockGameRepository();
    await gameRepo.create(_game('g1', 'Wingspan').copyWith(isOwned: false));
    await pumpTestApp(
      tester,
      const ScoreScreen(initialGameId: 'g1'),
      providers: await _providers(
        players: [
          Player(id: 'a', name: 'Ana', createdAt: DateTime(2026)),
          Player(id: 'b', name: 'Beto', createdAt: DateTime(2026)),
        ],
        gameProvider: GameProvider(repository: gameRepo),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.widgetWithText(Chip, 'Wingspan'), findsOneWidget);
    await tester.tap(find.text('Ana'));
    await tester.tap(find.text('Beto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Wingspan'), findsOneWidget);
    expect(find.text('Wingspan • Outside collection'), findsOneWidget);
  });
  testWidgets('wizard groups players and round entry sums team points', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final repo = ScoreRepository(
      databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
    );
    final scoreProvider = ScoreProvider(repository: repo);
    final players = [
      Player(id: 'a', name: 'Ana', createdAt: DateTime(2026)),
      Player(id: 'b', name: 'Beto', createdAt: DateTime(2026)),
      Player(id: 'c', name: 'Caio', createdAt: DateTime(2026)),
      Player(id: 'd', name: 'Duda', createdAt: DateTime(2026)),
    ];
    await pumpTestApp(
      tester,
      const ScoreScreen(),
      providers: await _providers(
        players: players,
        scoreProvider: scoreProvider,
      ),
    );
    await tester.pumpAndSettle();
    for (final name in ['Ana', 'Beto', 'Caio', 'Duda']) {
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const ValueKey('score-groups-switch')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('score-groups-switch')));
    await tester.pumpAndSettle();
    expect(find.text('Groups: 2'), findsOneWidget);

    // Add/remove a third group.
    await tester.tap(find.byKey(const ValueKey('score-groups-add')));
    await tester.pumpAndSettle();
    expect(find.text('Groups: 3'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('score-groups-remove')));
    await tester.pumpAndSettle();
    expect(find.text('Groups: 2'), findsOneWidget);

    // Everyone in group 2 is invalid.
    for (final id in ['a', 'b']) {
      final dropdown = find.byKey(ValueKey('score-group-$id'));
      await tester.scrollUntilVisible(
        dropdown,
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(dropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('score-group-$id-2')).last);
      await tester.pumpAndSettle();
    }
    expect(
      find.text('Assign players to at least two groups to start.'),
      findsOneWidget,
    );
    final startFinder = find.text('Start');
    final startButton = tester.widget<FilledButton>(
      find.ancestor(of: startFinder, matching: find.byType(FilledButton)),
    );
    expect(startButton.onPressed, isNull);

    // Back to pairs: Ana + Beto (group 1) and Caio + Duda (group 2).
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 1000));
    await tester.pumpAndSettle();
    for (final id in ['a', 'b']) {
      final dropdown = find.byKey(ValueKey('score-group-$id'));
      await tester.ensureVisible(dropdown);
      await tester.pumpAndSettle();
      await tester.tap(dropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('score-group-$id-1')).last);
      await tester.pumpAndSettle();
    }
    expect(
      find.text('Assign players to at least two groups to start.'),
      findsNothing,
    );
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(scoreProvider.detail!.players.map((p) => p.groupIndex), [
      1,
      1,
      2,
      2,
    ]);
    expect(find.byKey(const ValueKey('score-group-card-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('score-group-card-2')), findsOneWidget);
    expect(find.text('Group 1'), findsOneWidget);
    expect(find.text('Group 2'), findsOneWidget);

    await tester.tap(find.text('Add round'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('score-round-group-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('score-round-group-2')), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('score-points-a')), '10');
    await tester.enterText(find.byKey(const ValueKey('score-points-b')), '5');
    await tester.enterText(find.byKey(const ValueKey('score-points-c')), '3');
    await tester.enterText(find.byKey(const ValueKey('score-points-d')), '2');
    await tester.pump();
    expect(find.text('Group this round: 15'), findsOneWidget);
    expect(find.text('Group this round: 5'), findsOneWidget);
    await tester.ensureVisible(find.text('Add round').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add round').last);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('score-group-card-1')),
        matching: find.text('15'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('score-group-card-2')),
        matching: find.text('5'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Finish match'));
    await tester.pumpAndSettle();
    final finished = scoreProvider.detail!;
    final byId = {for (final p in finished.players) p.playerId: p};
    expect(byId['a']!.finalTotal, 15);
    expect(byId['b']!.finalTotal, 15);
    expect(byId['c']!.finalTotal, 5);
    expect(byId['d']!.finalTotal, 5);
    expect(byId['a']!.placement, 1);
    expect(byId['c']!.placement, 2);
    expect(byId['a']!.groupIndex, 1);
    expect(byId['c']!.groupIndex, 2);
  });

  testWidgets('custom rule templates calculate Carcassonne round points', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final repo = ScoreRepository(
      databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
    );
    final scoreProvider = ScoreProvider(repository: repo);
    final players = [
      Player(id: 'a', name: 'Ana', createdAt: DateTime(2026)),
      Player(id: 'b', name: 'Beto', createdAt: DateTime(2026)),
    ];
    await pumpTestApp(
      tester,
      const ScoreScreen(),
      providers: await _providers(
        players: players,
        scoreProvider: scoreProvider,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ana'));
    await tester.tap(find.text('Beto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('score-personalized-card')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('score-personalized-card')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('score-custom-add')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Scoring items'), findsOneWidget);
    expect(
      find.textContaining('Add at least one scoring item'),
      findsOneWidget,
    );

    // Both ready-made templates fill the item list.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('score-template-ticket')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('score-template-ticket')));
    await tester.pumpAndSettle();
    expect(find.text('1-car routes'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Longest route bonus'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Longest route bonus'), findsOneWidget);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 2000));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('score-template-carcassonne')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('score-template-carcassonne')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Completed cities (tiles + shields)'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Completed cities (tiles + shields)'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Fields (completed cities adjacent)'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Fields (completed cities adjacent)'), findsOneWidget);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(scoreProvider.detail!.session.scoringRule, ScoreRule.custom);
    expect(scoreProvider.detail!.session.customCategories, hasLength(7));

    await tester.tap(find.text('Add round'));
    await tester.pumpAndSettle();
    Future<void> tapCount(String key, int times) async {
      final finder = find.byKey(ValueKey(key));
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      for (var i = 0; i < times; i++) {
        await tester.tap(finder);
        await tester.pump();
      }
    }

    await tapCount('score-cat-add-a-carc_city_done', 2);
    await tapCount('score-cat-add-a-carc_road', 3);
    await tapCount('score-cat-add-a-carc_fields', 1);
    await tapCount('score-cat-add-b-carc_city_done', 1);
    expect(find.text('This round: 10'), findsOneWidget);
    expect(find.text('This round: 2'), findsOneWidget);
    await tapCount('score-cat-dec-a-carc_fields', 1);
    expect(find.text('This round: 7'), findsOneWidget);
    await tapCount('score-cat-add-a-carc_fields', 1);
    await tester.ensureVisible(find.text('Add round').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add round').last);
    await tester.pumpAndSettle();
    expect(ScoreEngine.totals(scoreProvider.detail!), {'a': 10, 'b': 2});
  });

  testWidgets('custom category dialog validates, edits and deletes items', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final players = [
      Player(id: 'a', name: 'Ana', createdAt: DateTime(2026)),
      Player(id: 'b', name: 'Beto', createdAt: DateTime(2026)),
    ];
    await pumpTestApp(
      tester,
      const ScoreScreen(),
      providers: await _providers(players: players),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ana'));
    await tester.tap(find.text('Beto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('score-personalized-card')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('score-personalized-card')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('score-custom-add')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('score-custom-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('score-category-save')));
    await tester.pumpAndSettle();
    expect(find.text('Enter a name for the scoring item.'), findsOneWidget);
    expect(
      find.text('Enter a valid number of points (non-zero integer).'),
      findsOneWidget,
    );
    await tester.enterText(
      find.byKey(const ValueKey('score-category-name')),
      'Bonus',
    );
    await tester.enterText(
      find.byKey(const ValueKey('score-category-points')),
      '5',
    );
    await tester.tap(find.byKey(const ValueKey('score-category-save')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('score-custom-edit-0')),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Bonus'), findsOneWidget);
    expect(find.text('× 5 pts'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('score-custom-edit-0')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('score-category-points')),
      '-2',
    );
    await tester.tap(find.byKey(const ValueKey('score-category-save')));
    await tester.pumpAndSettle();
    expect(find.text('× -2 pts'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('score-custom-delete-0')),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('score-custom-delete-0')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.textContaining('No scoring items yet'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('No scoring items yet'), findsOneWidget);

    // Add through the keyboard action, then open and cancel the dialog.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('score-custom-add')),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('score-custom-add')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('score-category-name')),
      'Keyboard',
    );
    await tester.enterText(
      find.byKey(const ValueKey('score-category-points')),
      '3',
    );
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('Keyboard'), findsOneWidget);
    expect(find.text('× 3 pts'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('score-custom-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('score-category-dialog')), findsNothing);
  });

  testWidgets('wizard suggestions, free mode and exact title lookup', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final repo = ScoreRepository(
      databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
    );
    final scoreProvider = ScoreProvider(repository: repo);
    final gameRepo = MockGameRepository();
    final day = DateTime(2026, 1, 1);
    await gameRepo.create(
      Game(
        id: 'g1',
        title: 'Catan',
        players: '3-4',
        time: '60m',
        category: 'Strategy',
        createdAt: day,
        updatedAt: day,
        lastPlayed: day,
      ),
    );
    await gameRepo.create(
      Game(
        id: 'g2',
        title: 'Azul',
        players: '2-4',
        time: '30m',
        category: 'Abstract',
        createdAt: day.add(const Duration(hours: 1)),
        updatedAt: day,
        lastPlayed: day,
      ),
    );
    await gameRepo.create(
      Game(
        id: 'g3',
        title: 'Atlas',
        players: '2-4',
        time: '45m',
        category: 'Family',
        createdAt: day.add(const Duration(hours: 2)),
        updatedAt: day,
        lastPlayed: day.add(const Duration(days: 1)),
      ),
    );
    final players = [
      Player(id: 'a', name: 'Ana', createdAt: DateTime(2026)),
      Player(id: 'b', name: 'Beto', createdAt: DateTime(2026)),
    ];
    await pumpTestApp(
      tester,
      const ScoreScreen(),
      providers: await _providers(
        players: players,
        gameProvider: GameProvider(repository: gameRepo),
        scoreProvider: scoreProvider,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ana'));
    await tester.tap(find.text('Beto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    final gameField = find.byType(TextField).first;
    await tester.enterText(gameField, 'at');
    await tester.pumpAndSettle();
    expect(find.text('Atlas'), findsOneWidget);
    await tester.tap(find.byTooltip('Suggest a game'));
    await tester.pumpAndSettle();
    await tester.enterText(gameField, 'Catan');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Free play'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Free play'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(scoreProvider.detail!.session.mode, ScoreMode.free);
    expect(scoreProvider.detail!.session.gameId, 'g1');
  });

  testWidgets('wizard resumes an active match from step one', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final repo = ScoreRepository(
      databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
    );
    await repo.createSession(
      ScoreSession(
        id: 'resume-1',
        gameTitle: 'Resume Game',
        mode: ScoreMode.free,
        targetScore: null,
        startedAt: DateTime(2026),
      ),
      const [
        ScoreSessionPlayer(
          sessionId: 'resume-1',
          playerId: 'a',
          playerName: 'Ana',
          seatOrder: 0,
        ),
        ScoreSessionPlayer(
          sessionId: 'resume-1',
          playerId: 'b',
          playerName: 'Beto',
          seatOrder: 1,
        ),
      ],
    );
    final scoreProvider = ScoreProvider(repository: repo);
    await pumpTestApp(
      tester,
      const ScoreScreen(),
      providers: await _providers(
        players: [
          Player(id: 'a', name: 'Ana', createdAt: DateTime(2026)),
          Player(id: 'b', name: 'Beto', createdAt: DateTime(2026)),
        ],
        scoreProvider: scoreProvider,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('In progress'), findsOneWidget);
    await tester.tap(find.text('Resume Game'));
    await tester.pumpAndSettle();
    expect(scoreProvider.detail!.session.id, 'resume-1');
    expect(find.text('Add round'), findsOneWidget);
  });

  testWidgets('mixed groups round entry, owner win and rematch', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final repo = ScoreRepository(
      databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
    );
    await repo.createSession(
      ScoreSession(
        id: 'mix-1',
        gameTitle: 'Mixed Teams',
        mode: ScoreMode.free,
        targetScore: null,
        startedAt: DateTime(2026),
      ),
      const [
        ScoreSessionPlayer(
          sessionId: 'mix-1',
          playerId: 'a',
          playerName: 'Ana',
          seatOrder: 0,
          groupIndex: 1,
        ),
        ScoreSessionPlayer(
          sessionId: 'mix-1',
          playerId: 'b',
          playerName: 'Beto',
          seatOrder: 1,
          groupIndex: 1,
        ),
        ScoreSessionPlayer(
          sessionId: 'mix-1',
          playerId: 'c',
          playerName: 'Caio',
          seatOrder: 2,
        ),
      ],
    );
    final scoreProvider = ScoreProvider(repository: repo);
    await scoreProvider.open('mix-1');
    final gameRepo = MockGameRepository();
    await pumpTestApp(
      tester,
      const ScoreScreen(),
      providers: await _providers(
        players: [
          Player(
            id: 'a',
            name: 'Ana',
            createdAt: DateTime(2026),
            isOwner: true,
          ),
          Player(id: 'b', name: 'Beto', createdAt: DateTime(2026)),
          Player(id: 'c', name: 'Caio', createdAt: DateTime(2026)),
        ],
        gameProvider: GameProvider(repository: gameRepo),
        scoreProvider: scoreProvider,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('score-group-card-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('score-placement-c')), findsOneWidget);

    await tester.tap(find.text('Add round'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('score-round-group-1')), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('score-points-a')), '14');
    await tester.enterText(find.byKey(const ValueKey('score-points-b')), '10');
    await tester.enterText(find.byKey(const ValueKey('score-points-c')), '3');
    await tester.pump();
    expect(find.text('Group this round: 24'), findsOneWidget);
    await tester.ensureVisible(find.text('Add round').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add round').last);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('score-group-card-1')),
        matching: find.text('24'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Finish match'));
    await tester.pumpAndSettle();
    expect(scoreProvider.detail!.session.status, 'finished');
    expect(scoreProvider.detail!.session.id, 'mix-1');
    await tester.ensureVisible(find.text('Rematch'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rematch'));
    await tester.pumpAndSettle();
    expect(scoreProvider.detail!.session.id, isNot('mix-1'));
    expect(scoreProvider.detail!.session.status, 'active');
    expect(scoreProvider.detail!.players.map((p) => p.groupIndex), [
      1,
      1,
      null,
    ]);
  });

  testWidgets('round entry validates standard points and card entries', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final repo = ScoreRepository(
      databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
    );
    await repo.createSession(
      ScoreSession(
        id: 'std-1',
        gameTitle: 'Standard',
        mode: ScoreMode.free,
        targetScore: null,
        startedAt: DateTime(2026),
      ),
      const [
        ScoreSessionPlayer(
          sessionId: 'std-1',
          playerId: 'a',
          playerName: 'Ana',
          seatOrder: 0,
        ),
        ScoreSessionPlayer(
          sessionId: 'std-1',
          playerId: 'b',
          playerName: 'Beto',
          seatOrder: 1,
        ),
      ],
    );
    final scoreProvider = ScoreProvider(repository: repo);
    await scoreProvider.open('std-1');
    await pumpTestApp(
      tester,
      const ScoreScreen(),
      providers: await _providers(
        players: [
          Player(id: 'a', name: 'Ana', createdAt: DateTime(2026)),
          Player(id: 'b', name: 'Beto', createdAt: DateTime(2026)),
        ],
        scoreProvider: scoreProvider,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add round'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('score-points-a')), '-');
    await tester.pump();
    await tester.ensureVisible(find.text('Add round').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add round').last);
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid number for every player'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('score-points-a')), '5');
    await tester.pump();
    await tester.tap(find.text('Add round').last);
    await tester.pumpAndSettle();
    expect(ScoreEngine.totals(scoreProvider.detail!), {'a': 5, 'b': 0});

    await tester.tap(find.text('Add round'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('score-points-a')), '1');
    await tester.enterText(find.byKey(const ValueKey('score-points-b')), '2');
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(ScoreEngine.totals(scoreProvider.detail!), {'a': 6, 'b': 2});
  });

  testWidgets(
    'round entry calculator fills points in basic and advanced modes',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final repo = ScoreRepository(
        databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
      );
      await repo.createSession(
        ScoreSession(
          id: 'calc-1',
          gameTitle: 'Calculator',
          mode: ScoreMode.free,
          targetScore: null,
          startedAt: DateTime(2026),
        ),
        const [
          ScoreSessionPlayer(
            sessionId: 'calc-1',
            playerId: 'a',
            playerName: 'Ana',
            seatOrder: 0,
          ),
          ScoreSessionPlayer(
            sessionId: 'calc-1',
            playerId: 'b',
            playerName: 'Beto',
            seatOrder: 1,
          ),
        ],
      );
      final scoreProvider = ScoreProvider(repository: repo);
      await scoreProvider.open('calc-1');
      await pumpTestApp(
        tester,
        const ScoreScreen(),
        providers: await _providers(
          players: [
            Player(id: 'a', name: 'Ana', createdAt: DateTime(2026)),
            Player(id: 'b', name: 'Beto', createdAt: DateTime(2026)),
          ],
          scoreProvider: scoreProvider,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add round'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('score-calculator-toggle-a')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('score-scan-a')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('score-calculator-toggle-a')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('score-calculator-panel-a')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('score-calculator-key-a-multiply')),
        findsNothing,
      );

      await tester.enterText(
        find.byKey(const ValueKey('score-calculator-expression-a')),
        '10+5',
      );
      await tester.pump();
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey('score-calculator-result-a')),
            )
            .data,
        '= 15',
      );
      final applyA = find.byKey(const ValueKey('score-calculator-apply-a'));
      await tester.ensureVisible(applyA);
      await tester.pumpAndSettle();
      await tester.tap(applyA);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('score-calculator-panel-a')),
        findsNothing,
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('score-points-a')))
            .controller!
            .text,
        '15',
      );

      final toggleB = find.byKey(const ValueKey('score-calculator-toggle-b'));
      await tester.ensureVisible(toggleB);
      await tester.pumpAndSettle();
      await tester.tap(toggleB);
      await tester.pumpAndSettle();
      final advancedB = find.byKey(
        const ValueKey('score-calculator-advanced-b'),
      );
      await tester.ensureVisible(advancedB);
      await tester.pumpAndSettle();
      await tester.tap(advancedB);
      await tester.pump();
      expect(
        find.byKey(const ValueKey('score-calculator-key-b-multiply')),
        findsOneWidget,
      );
      await tester.enterText(
        find.byKey(const ValueKey('score-calculator-expression-b')),
        '(10+5)×2-10%',
      );
      await tester.pump();
      final applyB = find.byKey(const ValueKey('score-calculator-apply-b'));
      await tester.ensureVisible(applyB);
      await tester.pumpAndSettle();
      await tester.tap(applyB);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('score-points-b')))
            .controller!
            .text,
        '27',
      );

      final addRound = find.text('Add round').last;
      await tester.ensureVisible(addRound);
      await tester.pumpAndSettle();
      await tester.tap(addRound);
      await tester.pumpAndSettle();
      expect(ScoreEngine.totals(scoreProvider.detail!), {'a': 15, 'b': 27});
    },
  );

  testWidgets('round entry rejects invalid card sum and submits on done', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final repo = ScoreRepository(
      databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
    );
    await repo.createSession(
      ScoreSession(
        id: 'cards-1',
        gameTitle: 'Cards',
        mode: ScoreMode.free,
        targetScore: null,
        scoringRule: ScoreRule.cards,
        startedAt: DateTime(2026),
      ),
      const [
        ScoreSessionPlayer(
          sessionId: 'cards-1',
          playerId: 'a',
          playerName: 'Ana',
          seatOrder: 0,
        ),
        ScoreSessionPlayer(
          sessionId: 'cards-1',
          playerId: 'b',
          playerName: 'Beto',
          seatOrder: 1,
        ),
      ],
    );
    final scoreProvider = ScoreProvider(repository: repo);
    await scoreProvider.open('cards-1');
    await pumpTestApp(
      tester,
      const ScoreScreen(),
      providers: await _providers(
        players: [
          Player(id: 'a', name: 'Ana', createdAt: DateTime(2026)),
          Player(id: 'b', name: 'Beto', createdAt: DateTime(2026)),
        ],
        scoreProvider: scoreProvider,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add round'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('score-cards-a')), '999');
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Use card numbers and operators'),
      findsOneWidget,
    );
    await tester.ensureVisible(find.text('Add round').last);
    await tester.tap(find.text('Add round').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('score-cards-a')), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('score-cards-a')), '3');
    await tester.enterText(find.byKey(const ValueKey('score-cards-b')), '4');
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(ScoreEngine.totals(scoreProvider.detail!), {'a': 3, 'b': 4});
  });
}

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
