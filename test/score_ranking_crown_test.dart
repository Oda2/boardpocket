import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:boardpocket/core/components/ranking_crown.dart';
import 'package:boardpocket/data/database/database_helper.dart';
import 'package:boardpocket/data/database/web_database.dart';
import 'package:boardpocket/data/models/player.dart';
import 'package:boardpocket/data/models/score_rule.dart';
import 'package:boardpocket/data/models/score_session.dart';
import 'package:boardpocket/data/repositories/interfaces/player_repository_interface.dart';
import 'package:boardpocket/data/repositories/score_repository.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/player_provider.dart';
import 'package:boardpocket/presentation/providers/score_provider.dart';
import 'package:boardpocket/presentation/screens/score_screen.dart';
import 'package:boardpocket/presentation/widgets/score_analysis_view.dart';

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

ScoreSessionDetail _detailWithFourPlayers({
  bool finished = false,
  bool withRounds = true,
}) {
  return ScoreSessionDetail(
    session: ScoreSession(
      id: 's1',
      gameTitle: 'Flip 7',
      mode: ScoreMode.target,
      targetScore: 200,
      scoringRule: ScoreRule.standard,
      status: finished ? 'finished' : 'active',
      startedAt: DateTime(2026),
      finishedAt: finished ? DateTime(2026, 1, 1, 1) : null,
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
      ScoreSessionPlayer(
        sessionId: 's1',
        playerId: 'c',
        playerName: 'Caio',
        seatOrder: 2,
      ),
      ScoreSessionPlayer(
        sessionId: 's1',
        playerId: 'd',
        playerName: 'Dani',
        seatOrder: 3,
      ),
    ],
    rounds: withRounds
        ? [
            ScoreRound(
              id: 'r1',
              sessionId: 's1',
              roundNumber: 1,
              createdAt: DateTime(2026),
              entries: const {'a': 100, 'b': 80, 'c': 60, 'd': 20},
            ),
          ]
        : const [],
  );
}

Future<void> _pumpBoard(WidgetTester tester, ScoreSessionDetail detail) async {
  SharedPreferences.setMockInitialValues({});
  final players = [
    for (final p in detail.players)
      Player(id: p.playerId, name: p.playerName, createdAt: DateTime(2026)),
  ];
  final scoreProvider = ScoreProvider(
    repository: ScoreRepository(
      databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
    ),
  )..detail = detail;
  await pumpTestApp(
    tester,
    const ScoreScreen(),
    providers: (app) => MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => PlayerProvider(repository: _FakePlayers(players)),
        ),
        ChangeNotifierProvider(
          create: (_) => GameProvider(repository: MockGameRepository()),
        ),
        ChangeNotifierProvider<ScoreProvider>.value(value: scoreProvider),
      ],
      child: app,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('ranking crown uses gold, silver and bronze only for top 3', (
    tester,
  ) async {
    expect(RankingCrown.colorFor(1), RankingCrown.gold);
    expect(RankingCrown.colorFor(2), RankingCrown.silver);
    expect(RankingCrown.colorFor(3), RankingCrown.bronze);
    expect(RankingCrown.colorFor(4), isNull);
    expect(RankingCrown.foregroundFor(4), Colors.white);

    await pumpTestApp(
      tester,
      const Scaffold(
        body: Row(
          children: [
            RankingCrown(placement: 1),
            RankingCrown(placement: 2),
            RankingCrown(placement: 3),
            RankingCrown(placement: 4),
          ],
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(RankingCrown), findsNWidgets(4));
    // Only the top three render a tooltip/crown; fourth collapses empty.
    expect(find.byType(Tooltip), findsNWidgets(3));
    expect(
      find.descendant(
        of: find.byType(RankingCrown),
        matching: find.byType(CustomPaint),
      ),
      findsNWidgets(3),
    );
  });

  testWidgets('board crowns the top three as scores arrive', (tester) async {
    await _pumpBoard(tester, _detailWithFourPlayers());

    expect(find.text('Ranking'), findsOneWidget);
    expect(find.byType(RankingCrown), findsNWidgets(3));
    expect(find.byKey(const ValueKey('score-rank-crown-a')), findsOneWidget);
    expect(find.byKey(const ValueKey('score-rank-crown-b')), findsOneWidget);
    expect(find.byKey(const ValueKey('score-rank-crown-c')), findsOneWidget);
    expect(find.byKey(const ValueKey('score-rank-crown-d')), findsNothing);
    // Placement numbers remain visible for every player.
    for (final rank in ['1', '2', '3', '4']) {
      expect(find.text(rank), findsOneWidget);
    }
  });

  testWidgets('board hides crowns until someone has points', (tester) async {
    await _pumpBoard(tester, _detailWithFourPlayers(withRounds: false));

    expect(find.text('Ranking'), findsNothing);
    expect(find.byType(RankingCrown), findsNothing);
  });

  testWidgets('statistics cards also crown the top three', (tester) async {
    await pumpTestApp(
      tester,
      SingleChildScrollView(
        child: ScoreAnalysisView(detail: _detailWithFourPlayers()),
      ),
      scaffold: true,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('score-analysis-tab-stats')));
    await tester.pumpAndSettle();

    expect(find.byType(RankingCrown), findsNWidgets(3));
    expect(find.byKey(const ValueKey('analysis-rank-crown-a')), findsOneWidget);
    expect(find.byKey(const ValueKey('analysis-rank-crown-d')), findsNothing);
  });
}
