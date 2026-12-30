import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:boardpocket/data/models/score_session.dart';
import 'package:boardpocket/data/services/score_analytics.dart';
import 'package:boardpocket/presentation/widgets/score_analysis_view.dart';

import 'helpers/test_app.dart';

ScoreSessionDetail _detail() {
  // Renato's screenshot shape: leader scored once then blanked,
  // runner-up blanked then scored, rest still on zero.
  return ScoreSessionDetail(
    session: ScoreSession(
      id: 's1',
      gameTitle: 'Flip 7',
      mode: ScoreMode.target,
      targetScore: 200,
      startedAt: DateTime(2026),
    ),
    players: const [
      ScoreSessionPlayer(
        sessionId: 's1',
        playerId: 'l',
        playerName: 'Lurdinha',
        seatOrder: 0,
      ),
      ScoreSessionPlayer(
        sessionId: 's1',
        playerId: 'g',
        playerName: 'Gabriel',
        seatOrder: 1,
      ),
      ScoreSessionPlayer(
        sessionId: 's1',
        playerId: 'c',
        playerName: 'Cecilia',
        seatOrder: 2,
      ),
    ],
    rounds: [
      ScoreRound(
        id: 'r1',
        sessionId: 's1',
        roundNumber: 1,
        createdAt: DateTime(2026),
        entries: const {'l': 51, 'g': 0, 'c': 0},
      ),
      ScoreRound(
        id: 'r2',
        sessionId: 's1',
        roundNumber: 2,
        createdAt: DateTime(2026),
        entries: const {'l': 0, 'g': 35, 'c': 0},
      ),
    ],
  );
}

void main() {
  test('curated metrics: gap, share, blanks, consistency, projection', () {
    final a = ScoreAnalytics.analyze(_detail());
    final lurdinha = a.players.first;
    final gabriel = a.players[1];
    expect(lurdinha.gapToLeader, 0);
    expect(gabriel.gapToLeader, 16);
    expect(lurdinha.zeroRounds, 1);
    expect(lurdinha.pointsSharePercent, closeTo(59.3, 0.1));
    expect(lurdinha.consistencyPercent, 0); // 51 then 0: all-or-nothing
    expect(lurdinha.pointsToTarget, 149);
    expect(lurdinha.projectedRoundsToTarget, 6); // ceil(149 / 25.5)
    expect(lurdinha.worstRoundPoints, 0);
    expect(a.leadChanges, 0);
    expect(a.leaderComeback, 0);
    expect(lurdinha.cumulativeScores, [51, 51]);
    expect(lurdinha.positions, [1, 1]);
    expect(gabriel.cumulativeScores, [0, 35]);
    expect(gabriel.positions, [2, 2]);
    expect(a.cumulativeByRound, [
      {'l': 51, 'g': 0, 'c': 0},
      {'l': 51, 'g': 35, 'c': 0},
    ]);
    expect(a.leadersByRound, [
      ['l'],
      ['l'],
    ]);
  });

  test('lead changes, comeback and trend', () {
    final detail = ScoreSessionDetail(
      session: ScoreSession(
        id: 's2',
        gameTitle: 'Game',
        mode: ScoreMode.free,
        startedAt: DateTime(2026),
      ),
      players: const [
        ScoreSessionPlayer(
          sessionId: 's2',
          playerId: 'a',
          playerName: 'Ana',
          seatOrder: 0,
        ),
        ScoreSessionPlayer(
          sessionId: 's2',
          playerId: 'b',
          playerName: 'Beto',
          seatOrder: 1,
        ),
      ],
      rounds: [
        for (var i = 0; i < 5; i++)
          ScoreRound(
            id: 'r$i',
            sessionId: 's2',
            roundNumber: i + 1,
            createdAt: DateTime(2026),
            entries: i < 2 ? const {'a': 20, 'b': 0} : const {'a': 0, 'b': 30},
          ),
      ],
    );
    final a = ScoreAnalytics.analyze(detail);
    expect(a.players.first.playerName, 'Beto');
    expect(a.leadChanges, 1);
    expect(a.leaderComeback, 40);
    expect(a.players.first.trendDelta, greaterThan(0));
    expect(a.players.first.recentAverage, 30);
    expect(a.leadersByRound.first, ['a']);
    expect(a.leadersByRound.last, ['b']);
    expect(a.players.first.positions, [2, 2, 2, 1, 1]);
  });

  testWidgets('insights, compact stats and blank collapse render', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      wrapTestApp(
        Scaffold(
          body: SingleChildScrollView(
            child: ScoreAnalysisView(detail: _detail()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Match reading'), findsOneWidget);
    expect(find.textContaining('Lurdinha leads by 16'), findsOneWidget);
    // Zero players collapse into one line per round.
    expect(find.textContaining('Blank:'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('score-analysis-tab-stats')));
    await tester.pumpAndSettle();
    expect(find.text('Points share'), findsOneWidget);
    expect(find.text('Round by round'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey('score-analysis-stats-players')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Consistency'), findsWidgets);
    expect(find.text('Leading'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('score-analysis-player-g')));
    await tester.pumpAndSettle();
    expect(find.text('-16 from leader'), findsOneWidget);
  });
}
