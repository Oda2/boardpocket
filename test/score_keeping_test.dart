import 'package:material_ui/material_ui.dart';
import 'package:boardpocket/data/database/database_helper.dart';
import 'package:boardpocket/data/database/web_database.dart';
import 'package:boardpocket/data/models/player.dart';
import 'package:boardpocket/data/models/score_session.dart';
import 'package:boardpocket/data/repositories/score_repository.dart';
import 'package:boardpocket/data/services/score_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';
import 'package:boardpocket/data/repositories/interfaces/player_repository_interface.dart';
import 'package:boardpocket/presentation/providers/player_provider.dart';
import 'package:boardpocket/presentation/providers/score_provider.dart';
import 'package:boardpocket/presentation/screens/score_screen.dart';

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

    test('creates, scores, finishes and undoes', () async {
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

  testWidgets('score screen starts a Flip7 match and adds a round', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final players = _FakePlayers([
      Player(id: 'a', name: 'Ana', createdAt: DateTime(2026)),
      Player(id: 'b', name: 'Beto', createdAt: DateTime(2026)),
    ]);
    await pumpTestApp(
      tester,
      const ScoreScreen(),
      providers: (app) => MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) => PlayerProvider(repository: players),
          ),
          ChangeNotifierProvider(
            create: (_) => ScoreProvider(
              repository: ScoreRepository(
                databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
              ),
            ),
          ),
        ],
        child: app,
      ),
    );
    await tester.pumpAndSettle();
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
    expect(find.textContaining('Winner: Ana'), findsOneWidget);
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
