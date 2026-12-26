import 'package:material_ui/material_ui.dart';
import 'package:boardpocket/data/database/database_helper.dart';
import 'package:boardpocket/data/database/web_database.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/models/player.dart';
import 'package:boardpocket/data/models/score_session.dart';
import 'package:boardpocket/data/repositories/score_repository.dart';
import 'package:boardpocket/data/services/score_engine.dart';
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

ScoreSessionDetail detail(List<Map<String, int>> rounds, {int target = 200}) {
  return ScoreSessionDetail(
    session: ScoreSession(
      id: 's1',
      gameTitle: 'Flip7',
      targetScore: target,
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

      expect(find.text('Catan'), findsOneWidget);
      await tester.tap(find.text('Catan'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, 'Catan'), findsOneWidget);
      await tester.tap(find.text('Ana'));
      await tester.tap(find.text('Beto'));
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
