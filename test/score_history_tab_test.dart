import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:boardpocket/data/database/database_helper.dart';
import 'package:boardpocket/data/database/web_database.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/models/player.dart';
import 'package:boardpocket/data/models/score_session.dart';
import 'package:boardpocket/data/repositories/score_repository.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/player_provider.dart';
import 'package:boardpocket/presentation/providers/score_provider.dart';
import 'package:boardpocket/presentation/screens/score_history_screen.dart';
import 'package:boardpocket/presentation/screens/score_screen.dart';
import 'package:boardpocket/presentation/widgets/bottom_tab_bar.dart';

import 'helpers/fake_repositories.dart';
import 'helpers/test_app.dart';

Game _game(String id, String title) => Game(
  id: id,
  title: title,
  players: '2-4',
  time: '30m',
  category: 'Family',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

Future<({ScoreProvider score, GameProvider games, PlayerProvider players})>
_seeded() async {
  SharedPreferences.setMockInitialValues({});
  final repo = ScoreRepository(
    databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
  );
  final score = ScoreProvider(repository: repo);
  final ana = Player(id: 'a', name: 'Ana', createdAt: DateTime(2026));
  final beto = Player(id: 'b', name: 'Beto', createdAt: DateTime(2026));

  // Finished match with a free-form (wrong) title.
  final finishedId = await score.create(
    title: 'Flip7 errado',
    players: [ana, beto],
    mode: ScoreMode.free,
  );
  await score.addRound({'a': 30, 'b': 10});
  await score.finish();

  // Abandoned match.
  final abandonedId = await score.create(
    title: 'Catan',
    players: [ana, beto],
    mode: ScoreMode.free,
  );
  await score.addRound({'a': 5, 'b': 7});
  await score.abandon();
  expect(abandonedId, isNot(finishedId));

  final gameRepo = MockGameRepository();
  await gameRepo.create(_game('g1', 'Flip 7'));
  final games = GameProvider(repository: gameRepo);
  await games.loadGames();
  final playerRepo = MockPlayerRepository();
  await playerRepo.create(ana);
  await playerRepo.create(beto);
  final players = PlayerProvider(repository: playerRepo);
  await players.loadPlayers();
  await score.loadActive();
  return (score: score, games: games, players: players);
}

Widget Function(Widget) _providers(
  ({ScoreProvider score, GameProvider games, PlayerProvider players}) seeded,
) =>
    (app) => MultiProvider(
      providers: [
        ChangeNotifierProvider<ScoreProvider>.value(value: seeded.score),
        ChangeNotifierProvider<GameProvider>.value(value: seeded.games),
        ChangeNotifierProvider<PlayerProvider>.value(value: seeded.players),
      ],
      child: app,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('history lists past matches, searches and filters', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final seeded = await _seeded();
    await pumpTestApp(
      tester,
      const ScoreHistoryScreen(),
      locale: const Locale('pt'),
      providers: _providers(seeded),
    );
    await tester.pumpAndSettle();

    expect(find.text('Histórico'), findsWidgets);
    expect(find.text('Flip7 errado'), findsOneWidget);
    expect(find.text('Catan'), findsOneWidget);
    expect(find.text('Ana'), findsOneWidget);
    expect(find.byType(BottomTabBar), findsOneWidget);

    // Search by player/game narrows the list.
    await tester.enterText(
      find.byKey(const ValueKey('score-history-search')),
      'catan',
    );
    await tester.pumpAndSettle();
    expect(find.text('Catan'), findsOneWidget);
    expect(find.text('Flip7 errado'), findsNothing);

    await tester.enterText(
      find.byKey(const ValueKey('score-history-search')),
      '',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('score-history-filter-toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Finalizadas'));
    await tester.pumpAndSettle();
    expect(find.text('Flip7 errado'), findsOneWidget);
    expect(find.text('Catan'), findsNothing);
  });

  testWidgets('edit match game links a collection game and reflects', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final seeded = await _seeded();
    await pumpTestApp(
      tester,
      const ScoreHistoryScreen(),
      locale: const Locale('pt'),
      providers: _providers(seeded),
    );
    await tester.pumpAndSettle();

    final finished = seeded.score.pastHistory.firstWhere(
      (d) => d.session.status == 'finished',
    );
    await tester.tap(
      find.byKey(ValueKey('score-match-menu-${finished.session.id}')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Editar partida'));
    await tester.pumpAndSettle();
    expect(find.text('Editar partida'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('score-match-edit-game')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Flip 7').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('score-match-edit-save')));
    await tester.pumpAndSettle();

    expect(find.text('Flip 7'), findsOneWidget);
    expect(find.text('Flip7 errado'), findsNothing);
    final updated = seeded.score.pastHistory.firstWhere(
      (d) => d.session.id == finished.session.id,
    );
    expect(updated.session.gameTitle, 'Flip 7');
    expect(updated.session.gameId, 'g1');
    // Ranking/profile inputs derive from the same session row.
    expect(seeded.score.history.first.session.gameTitle, 'Flip 7');
  });

  testWidgets('edit match game accepts a free-form title', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final seeded = await _seeded();
    await pumpTestApp(
      tester,
      const ScoreHistoryScreen(),
      locale: const Locale('pt'),
      providers: _providers(seeded),
    );
    await tester.pumpAndSettle();

    final abandoned = seeded.score.pastHistory.firstWhere(
      (d) => d.session.status == 'abandoned',
    );
    await tester.tap(
      find.byKey(ValueKey('score-match-menu-${abandoned.session.id}')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Editar partida'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('score-match-edit-title')),
      'Ticket to Ride',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('score-match-edit-save')));
    await tester.pumpAndSettle();

    expect(find.text('Ticket to Ride'), findsOneWidget);
    final updated = seeded.score.pastHistory.firstWhere(
      (d) => d.session.id == abandoned.session.id,
    );
    expect(updated.session.gameTitle, 'Ticket to Ride');
    expect(updated.session.gameId, isNull);
  });

  testWidgets('score tab home shows join, history and latest matches', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final seeded = await _seeded();
    seeded.score.clearDetail();
    await pumpTestApp(
      tester,
      const ScoreScreen(asTab: true),
      locale: const Locale('pt'),
      providers: _providers(seeded),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byType(BottomTabBar), findsOneWidget);
    expect(find.byKey(const ValueKey('score-tab-join')), findsOneWidget);
    expect(find.text('Nova partida'), findsOneWidget);
    // Past matches exist: the onboarding tutorial leaves the home in
    // favor of the history, but stays reachable from the help button.
    expect(find.byKey(const ValueKey('score-empty-state')), findsNothing);
    expect(find.text('Sua mesa começa aqui'), findsNothing);
    expect(find.byKey(const ValueKey('score-help-button')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('score-help-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('score-help-dialog')), findsOneWidget);
    expect(find.text('Sua mesa começa aqui'), findsOneWidget);
    expect(find.text('Como funciona'), findsOneWidget);
    await tester.tap(find.text('Fechar'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('score-tab-history')),
      200,
    );
    expect(find.byKey(const ValueKey('score-tab-history')), findsOneWidget);
    expect(find.text('Últimas partidas'), findsOneWidget);
    // Winner name renders in full, never truncated to 'Pesso...'.
    expect(find.text('Ana'), findsWidgets);
  });
  testWidgets('score tab: wizard opens from Nova partida action', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final seeded = await _seeded();
    seeded.score.clearDetail();
    await pumpTestApp(
      tester,
      const ScoreScreen(asTab: true),
      locale: const Locale('pt'),
      providers: _providers(seeded),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    // Home first: no embedded wizard below the history.
    expect(find.text('Quem joga?'), findsNothing);
    expect(find.byKey(const ValueKey('score-tab-new-match')), findsOneWidget);
    // Mockup home: big title, subtitle, Ver todas.
    expect(find.text('Placar'), findsWidgets);
    expect(find.text('Suas partidas e resultados'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Ver todas'), 200);
    expect(find.text('Ver todas'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('score-tab-new-match')),
      -200,
    );

    await tester.tap(find.byKey(const ValueKey('score-tab-new-match')));
    await tester.pumpAndSettle();
    expect(find.text('Quem joga?'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('score-add-person-button')),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.add), findsWidgets);
  });
}
