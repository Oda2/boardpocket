import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:boardpocket/data/database/database_helper.dart';
import 'package:boardpocket/data/database/web_database.dart';
import 'package:boardpocket/data/models/player.dart';
import 'package:boardpocket/data/models/score_session.dart';
import 'package:boardpocket/data/repositories/interfaces/player_repository_interface.dart';
import 'package:boardpocket/data/repositories/score_repository.dart';
import 'package:boardpocket/data/services/score_engine.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/player_provider.dart';
import 'package:boardpocket/presentation/providers/score_provider.dart';
import 'package:boardpocket/presentation/screens/score_screen.dart';

import 'helpers/fake_repositories.dart';
import 'helpers/test_app.dart';

class _FakePlayers implements IPlayerRepository {
  _FakePlayers(this.items);
  final List<Player> items;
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

Future<({ScoreProvider score, PlayerProvider players, GameProvider games})>
_seedTie() async {
  SharedPreferences.setMockInitialValues({});
  final helper = DatabaseHelper.withInterface(WebDatabase());
  final score = ScoreProvider(
    repository: ScoreRepository(databaseHelper: helper),
  );
  final ana = Player(id: 'a', name: 'Ana', createdAt: DateTime(2026));
  final beto = Player(id: 'b', name: 'Beto', createdAt: DateTime(2026));
  final caio = Player(id: 'c', name: 'Caio', createdAt: DateTime(2026));
  final players = PlayerProvider(repository: _FakePlayers([ana, beto, caio]));
  await players.loadPlayers();
  final games = GameProvider(repository: MockGameRepository());
  await games.loadGames();
  await score.create(
    title: 'Catan',
    players: [ana, beto, caio],
    mode: ScoreMode.target,
    target: 10,
  );
  return (score: score, players: players, games: games);
}

Widget Function(Widget) _providers(
  ({ScoreProvider score, PlayerProvider players, GameProvider games}) seeded,
) =>
    (app) => MultiProvider(
      providers: [
        ChangeNotifierProvider<ScoreProvider>.value(value: seeded.score),
        ChangeNotifierProvider<PlayerProvider>.value(value: seeded.players),
        ChangeNotifierProvider<GameProvider>.value(value: seeded.games),
      ],
      child: app,
    );

Future<void> _addRound(
  WidgetTester tester, {
  required int a,
  required int b,
  int? c,
}) async {
  await tester.tap(find.text('Add round'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const ValueKey('score-points-a')), '$a');
  await tester.enterText(find.byKey(const ValueKey('score-points-b')), '$b');
  final cField = find.byKey(const ValueKey('score-points-c'));
  if (c != null && cField.evaluate().isNotEmpty) {
    await tester.enterText(cField, '$c');
  }
  await tester.tap(find.text('Add round').last);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('repository settles a tie with an explicit random winner', () async {
    SharedPreferences.setMockInitialValues({});
    final helper = DatabaseHelper.withInterface(WebDatabase());
    final repo = ScoreRepository(databaseHelper: helper);
    await repo.createSession(
      ScoreSession(
        id: 's1',
        gameTitle: 'Catan',
        targetScore: 10,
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
    await repo.addRound('s1', {'a': 10, 'b': 10});
    var detail = (await repo.getSession('s1'))!;
    expect(ScoreEngine.tiedLeaderPlayerIds(detail), ['a', 'b']);
    expect(ScoreEngine.placements(detail), {'a': 1, 'b': 1});

    await repo.finishSession('s1', winnerPlayerId: 'b');
    detail = (await repo.getSession('s1'))!;
    expect(detail.session.status, 'finished');
    expect(detail.session.tieBreak, 'random');
    expect(detail.session.winnerPlayerId, 'b');
    expect(ScoreEngine.winnerIds(detail), ['b']);
    expect(ScoreEngine.placements(detail), {'a': 2, 'b': 1});
  });

  testWidgets(
    'tie dialog offers random, tied-only and end tied; tied-only withdraws others',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final seeded = await _seedTie();
      await pumpTestApp(
        tester,
        const ScoreScreen(),
        locale: const Locale('en'),
        providers: _providers(seeded),
      );
      await tester.pumpAndSettle();

      await _addRound(tester, a: 10, b: 10, c: 3);

      expect(find.text('Tie at the target!'), findsOneWidget);
      expect(find.byKey(const ValueKey('score-tie-random')), findsOneWidget);
      expect(find.byKey(const ValueKey('score-tie-continue')), findsOneWidget);
      expect(find.byKey(const ValueKey('score-tie-end')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('score-tie-continue')));
      await tester.pumpAndSettle();

      final detail = seeded.score.detail!;
      expect(detail.session.status, 'active');
      final byId = {for (final p in detail.players) p.playerId: p};
      expect(byId['a']!.withdrawnRound, isNull);
      expect(byId['b']!.withdrawnRound, isNull);
      expect(byId['c']!.withdrawnRound, isNotNull);
      expect(
        find.textContaining('Challenge continues between'),
        findsOneWidget,
      );

      // A following round that breaks the tie prompts the normal winner dialog.
      await _addRound(tester, a: 4, b: 1);
      expect(find.textContaining('reached the highest score'), findsOneWidget);
      expect(find.text('End game'), findsOneWidget);
    },
  );

  testWidgets('random winner settles the finished match with one champion', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final seeded = await _seedTie();
    await pumpTestApp(
      tester,
      const ScoreScreen(),
      locale: const Locale('en'),
      providers: _providers(seeded),
    );
    await tester.pumpAndSettle();
    await _addRound(tester, a: 10, b: 10, c: 3);

    await tester.tap(find.byKey(const ValueKey('score-tie-random')));
    await tester.pumpAndSettle();

    final detail = seeded.score.detail!;
    expect(detail.session.status, 'finished');
    expect(
      detail.session.winnerPlayerId == 'a' ||
          detail.session.winnerPlayerId == 'b',
      isTrue,
    );
    expect(ScoreEngine.winnerIds(detail), [detail.session.winnerPlayerId]);
    final placements = ScoreEngine.placements(detail);
    expect(placements[detail.session.winnerPlayerId], 1);
    expect(placements[detail.session.winnerPlayerId == 'a' ? 'b' : 'a'], 2);
    expect(find.textContaining('was picked as the winner!'), findsOneWidget);
  });

  testWidgets('ending a tied match keeps both leaders in first place', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final seeded = await _seedTie();
    await pumpTestApp(
      tester,
      const ScoreScreen(),
      locale: const Locale('en'),
      providers: _providers(seeded),
    );
    await tester.pumpAndSettle();
    await _addRound(tester, a: 10, b: 10, c: 3);

    await tester.tap(find.byKey(const ValueKey('score-tie-end')));
    await tester.pumpAndSettle();

    final detail = seeded.score.detail!;
    expect(detail.session.status, 'finished');
    expect(detail.session.tieBreak, 'shared');
    expect(detail.session.winnerPlayerId, isNull);
    expect(ScoreEngine.winnerIds(detail), ['a', 'b']);
    expect(ScoreEngine.placements(detail)['a'], 1);
    expect(ScoreEngine.placements(detail)['b'], 1);
  });
}
