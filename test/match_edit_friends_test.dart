import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:boardpocket/core/components/images/adaptive_image.dart';
import 'package:boardpocket/data/database/database_helper.dart';
import 'package:boardpocket/data/database/web_database.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/models/player.dart';
import 'package:boardpocket/data/models/score_session.dart';
import 'package:boardpocket/data/repositories/score_repository.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/score_provider.dart';
import 'package:boardpocket/presentation/screens/score_history_screen.dart';
import 'package:boardpocket/presentation/screens/score_match_edit_screen.dart';

import 'helpers/fake_repositories.dart';
import 'helpers/test_app.dart';

Game _game(String id, String title, {bool owned = true, String? owner}) => Game(
  id: id,
  title: title,
  players: '2-4',
  time: '30m',
  category: 'Family',
  isOwned: owned,
  ownerName: owner,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

Future<({ScoreRepository repo, ScoreProvider score, String id})>
_finishedMatch() async {
  SharedPreferences.setMockInitialValues({});
  final repo = ScoreRepository(
    databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
  );
  final score = ScoreProvider(repository: repo);
  final id = await score.create(
    title: 'Flip7 errado',
    players: [
      Player(id: 'a', name: 'Ana', createdAt: DateTime(2026)),
      Player(id: 'b', name: 'Beto', createdAt: DateTime(2026)),
    ],
    mode: ScoreMode.free,
  );
  await score.addRound({'a': 30, 'b': 10});
  await score.addRound({'a': 5, 'b': 40});
  await score.finish();
  return (repo: repo, score: score, id: id);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('editMatch corrects game/date/players/points with audit', () async {
    final seeded = await _finishedMatch();
    final audit = await seeded.repo.editMatch(
      seeded.id,
      title: 'Flip 7',
      gameId: 'g1',
      date: DateTime(2026, 12, 20),
      players: [(id: 'a', name: 'Ana'), (id: 'b', name: 'Beto Silva')],
      roundsPoints: [
        {'a': 30, 'b': 10},
        {'a': 50, 'b': 40},
      ],
      now: DateTime(2026, 12, 29, 12),
    );
    expect(
      audit.map((e) => e.field),
      containsAll(['game', 'date', 'player', 'points']),
    );
    final detail = await seeded.repo.getSession(seeded.id);
    expect(detail!.session.gameTitle, 'Flip 7');
    expect(detail.session.gameId, 'g1');
    expect(detail.session.finishedAt!.day, 20);
    // Totals/winner recomputed: Ana 80 beats Beto 50 now.
    final ana = detail.players.firstWhere((p) => p.playerId == 'a');
    expect(ana.finalTotal, 80);
    expect(ana.placement, 1);
    expect(detail.session.winnerPlayerId, 'a');
    expect(detail.audit.length, audit.length);
    expect(
      detail.audit.firstWhere((e) => e.field == 'points').before,
      contains('5'),
    );
    // No-change edit records nothing.
    final again = await seeded.repo.editMatch(
      seeded.id,
      title: 'Flip 7',
      gameId: 'g1',
      date: DateTime(2026, 12, 20),
      players: [(id: 'a', name: 'Ana'), (id: 'b', name: 'Beto Silva')],
      roundsPoints: [
        {'a': 30, 'b': 10},
        {'a': 50, 'b': 40},
      ],
    );
    expect(again, isEmpty);
  });

  test('editMatch adds/removes players; delete removes everywhere', () async {
    final seeded = await _finishedMatch();
    await seeded.repo.editMatch(
      seeded.id,
      title: 'Flip7 errado',
      date: DateTime.now(),
      players: [(id: 'a', name: 'Ana'), (id: 'c', name: 'Cida')],
      roundsPoints: [
        {'a': 30, 'c': 1},
        {'a': 5, 'c': 2},
      ],
    );
    var detail = await seeded.repo.getSession(seeded.id);
    expect(detail!.players.map((p) => p.playerName), ['Ana', 'Cida']);
    expect(
      detail.audit.map((e) => e.field),
      containsAll(['player_added', 'player_removed']),
    );
    await seeded.score.deleteMatch(seeded.id);
    detail = await seeded.repo.getSession(seeded.id);
    expect(detail, isNull);
    expect(seeded.score.pastHistory, isEmpty);
    expect(seeded.score.history, isEmpty);
  });

  test(
    "friends category filters outside games, shelf count untouched",
    () async {
      final repo = MockGameRepository();
      await repo.create(_game('g1', 'Catan'));
      await repo.create(_game('g2', 'Flip 7', owned: false, owner: 'Gabriel'));
      final provider = GameProvider(repository: repo);
      await provider.loadGames();
      expect(provider.games.length, 1);
      provider.setCategory(GameProvider.friendsCategory);
      expect(provider.filteredGames.map((g) => g.title), ['Flip 7']);
      expect(provider.filteredGames.single.ownerName, 'Gabriel');
      provider.setSearchQuery('gabriel');
      expect(provider.filteredGames.length, 1);
      // Owner round-trips through the map.
      final game = provider.filteredGames.single;
      expect(Game.fromMap(game.toMap()).ownerName, 'Gabriel');
    },
  );

  testWidgets('history tile shows cover and delete confirms', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final seeded = await _finishedMatch();
    final gameRepo = MockGameRepository();
    await gameRepo.create(_game('g1', 'Flip7 errado'));
    final games = GameProvider(repository: gameRepo);
    await games.loadGames();
    await seeded.score.loadActive();
    await pumpTestApp(
      tester,
      const ScoreHistoryScreen(),
      locale: const Locale('pt'),
      providers: (app) => MultiProvider(
        providers: [
          ChangeNotifierProvider<ScoreProvider>.value(value: seeded.score),
          ChangeNotifierProvider<GameProvider>.value(value: games),
        ],
        child: app,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(AdaptiveImage), findsWidgets);
    await tester.tap(find.byKey(ValueKey('score-match-menu-${seeded.id}')));
    await tester.pumpAndSettle();
    expect(find.text('Editar partida'), findsOneWidget);
    await tester.tap(find.text('Excluir partida'));
    await tester.pumpAndSettle();
    expect(find.text('Excluir esta partida?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('score-delete-match-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('Flip7 errado'), findsNothing);
  });

  testWidgets('edit screen saves points and shows audit', (tester) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final seeded = await _finishedMatch();
    final gameRepo = MockGameRepository();
    final games = GameProvider(repository: gameRepo);
    await games.loadGames();
    await pumpTestApp(
      tester,
      ScoreMatchEditScreen(sessionId: seeded.id),
      locale: const Locale('pt'),
      providers: (app) => MultiProvider(
        providers: [
          ChangeNotifierProvider<ScoreProvider>.value(value: seeded.score),
          ChangeNotifierProvider<GameProvider>.value(value: games),
        ],
        child: app,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Histórico de edições'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('score-match-edit-points-1-a')),
      '50',
    );
    await tester.tap(find.byKey(const ValueKey('score-match-edit-save')));
    await tester.pumpAndSettle();
    final detail = await seeded.repo.getSession(seeded.id);
    expect(detail!.audit, isNotEmpty);
    expect(detail.players.firstWhere((p) => p.playerId == 'a').finalTotal, 80);
  });

  testWidgets('edit screen works without GameProvider and audits changes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1500, 3600);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final seeded = await _finishedMatch();
    await seeded.repo.editMatch(
      seeded.id,
      title: 'Catan',
      gameId: 'g1',
      date: DateTime(2026, 12, 20),
      players: [(id: 'a', name: 'Ana'), (id: 'b', name: 'Beto')],
      roundsPoints: [
        {'a': 30, 'b': 10},
        {'a': 5, 'b': 40},
      ],
      now: DateTime(2026, 12, 29),
    );
    final gameRepo = MockGameRepository();
    await gameRepo.create(_game('g1', 'Catan', owner: null));
    await gameRepo.create(_game('g2', 'Azul', owned: false, owner: 'Gabriel'));
    final games = GameProvider(repository: gameRepo);
    await games.loadGames();
    await pumpTestApp(
      tester,
      ScoreMatchEditScreen(sessionId: seeded.id),
      locale: const Locale('pt'),
      providers: (app) => MultiProvider(
        providers: [
          ChangeNotifierProvider<ScoreProvider>.value(value: seeded.score),
          ChangeNotifierProvider<GameProvider>.value(value: games),
        ],
        child: app,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Histórico de edições'), findsOneWidget);
    expect(find.textContaining('→'), findsWidgets);

    await tester.enterText(
      find.byKey(const ValueKey('score-match-edit-title')),
      'Outro nome',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('score-match-edit-game')));
    await tester.pumpAndSettle();
    expect(find.text("Azul · De amigos"), findsOneWidget);
    await tester.tap(find.text("Azul · De amigos").last);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(
            find.byKey(const ValueKey('score-match-edit-title')),
          )
          .controller
          ?.text,
      'Azul',
    );

    final beforePlayers = find
        .byIcon(Icons.person_remove_outlined)
        .evaluate()
        .length;
    await tester.tap(find.byKey(const ValueKey('score-match-edit-add-player')));
    await tester.pumpAndSettle();
    expect(
      find.byIcon(Icons.person_remove_outlined).evaluate().length,
      beforePlayers + 1,
    );
    final removeButtons = find.byIcon(Icons.person_remove_outlined);
    await tester.tap(removeButtons.last);
    await tester.pumpAndSettle();
    expect(
      find.byIcon(Icons.person_remove_outlined).evaluate().length,
      beforePlayers,
    );

    await tester.tap(find.byKey(const ValueKey('score-match-edit-date')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('edit screen remains usable without a GameProvider', (
    tester,
  ) async {
    final seeded = await _finishedMatch();
    await pumpTestApp(
      tester,
      ScoreMatchEditScreen(sessionId: seeded.id),
      locale: const Locale('pt'),
      providers: (app) => ChangeNotifierProvider<ScoreProvider>.value(
        value: seeded.score,
        child: app,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Editar partida'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('score-match-edit-title')),
      findsOneWidget,
    );
  });
}
