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
      // exercises plain point entry, so switch back to standard.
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
      find.byKey(const ValueKey('score-rule-catan')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('score-rule-catan')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Count settlements'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(scoreProvider.detail!.session.scoringRule, ScoreRule.catan);

    await tester.tap(find.text('Add round'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('score-cat-a-settlement')),
      '1',
    );
    await tester.enterText(find.byKey(const ValueKey('score-cat-a-city')), '1');
    await tester.enterText(
      find.byKey(const ValueKey('score-cat-a-vp_card')),
      '1',
    );
    await tester.enterText(
      find.byKey(const ValueKey('score-cat-a-longest_road')),
      '1',
    );
    await tester.enterText(
      find.byKey(const ValueKey('score-cat-b-settlement')),
      '2',
    );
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
