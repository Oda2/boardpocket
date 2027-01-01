import 'package:boardpocket/data/database/database_helper.dart';
import 'package:boardpocket/data/database/web_database.dart';
import 'package:boardpocket/data/models/score_rule.dart';
import 'package:boardpocket/data/models/score_session.dart';
import 'package:boardpocket/data/repositories/score_repository.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/player_provider.dart';
import 'package:boardpocket/presentation/providers/score_provider.dart';
import 'package:boardpocket/presentation/screens/score_screen.dart';
import 'package:boardpocket/presentation/widgets/score_analysis_view.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_repositories.dart';
import '../helpers/test_app.dart';

ScoreSessionDetail _finishedDetail() => ScoreSessionDetail(
  session: ScoreSession(
    id: 's1',
    gameTitle: 'Catan',
    targetScore: 15,
    scoringRule: ScoreRule.standard,
    status: 'finished',
    startedAt: DateTime(2026),
    finishedAt: DateTime(2026, 1, 1, 1),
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
    ScoreRound(
      id: 'r1',
      sessionId: 's1',
      roundNumber: 1,
      createdAt: DateTime(2026),
      entries: const {'a': 10, 'b': 4},
    ),
    ScoreRound(
      id: 'r2',
      sessionId: 's1',
      roundNumber: 2,
      createdAt: DateTime(2026),
      entries: const {'a': 5, 'b': 8},
    ),
    ScoreRound(
      id: 'r3',
      sessionId: 's1',
      roundNumber: 3,
      createdAt: DateTime(2026),
      entries: const {'a': 5, 'b': 2},
    ),
  ],
);

Future<void> _pumpReplay(WidgetTester tester) async {
  await pumpTestApp(
    tester,
    SingleChildScrollView(child: ScoreAnalysisView(detail: _finishedDetail())),
    scaffold: true,
  );
}

String _label(WidgetTester tester) => tester
    .widget<Text>(find.byKey(const ValueKey('score-replay-round-label')))
    .data!;

String _score(WidgetTester tester, String playerId) => tester
    .widget<Text>(find.byKey(ValueKey('score-replay-score-$playerId')))
    .data!;

void main() {
  testWidgets('finished match replays round by round and can restart', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _pumpReplay(tester);
    await tester.pump();

    expect(_label(tester), 'Start');
    expect(_score(tester, 'a'), '0');
    expect(_score(tester, 'b'), '0');

    // Midway through round 1 the scores are counting up one player at
    // a time, not fixed.
    await tester.pump(const Duration(milliseconds: 150));
    expect(_label(tester), 'Round 1 of 3');
    final midAna = int.parse(_score(tester, 'a'));
    expect(midAna, greaterThan(0));
    expect(midAna, lessThan(10));
    expect(_score(tester, 'b'), '0');

    await tester.pumpAndSettle();
    expect(_label(tester), 'Final');
    expect(_score(tester, 'a'), '20');
    expect(_score(tester, 'b'), '14');
    final chart = tester.widget<LineChart>(find.byType(LineChart));
    expect(chart.data.lineBarsData.first.spots.length, 3);
    // Only the restart control remains once the replay reached the end.
    expect(find.byKey(const ValueKey('score-replay-restart')), findsOneWidget);
    expect(find.byKey(const ValueKey('score-replay-toggle')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('score-replay-restart')));
    await tester.pump();
    expect(_label(tester), 'Start');
    expect(_score(tester, 'a'), '0');

    await tester.pumpAndSettle();
    expect(_label(tester), 'Final');
    expect(_score(tester, 'a'), '20');
    expect(tester.takeException(), isNull);
  });

  testWidgets('replay can be paused and resumed', (tester) async {
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _pumpReplay(tester);
    await tester.pump(const Duration(milliseconds: 150));

    await tester.tap(find.byKey(const ValueKey('score-replay-toggle')));
    await tester.pump();
    final pausedLabel = _label(tester);
    final pausedScore = _score(tester, 'a');
    await tester.pump(const Duration(seconds: 3));
    expect(_label(tester), pausedLabel);
    expect(_score(tester, 'a'), pausedScore);

    await tester.tap(find.byKey(const ValueKey('score-replay-toggle')));
    await tester.pumpAndSettle();
    expect(_label(tester), 'Final');
    expect(_score(tester, 'a'), '20');
    expect(tester.takeException(), isNull);
  });

  testWidgets('finished board replay button opens the animated analysis', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final scoreProvider = ScoreProvider(
      repository: ScoreRepository(
        databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
      ),
    )..detail = _finishedDetail();
    await pumpTestApp(
      tester,
      const ScoreScreen(),
      providers: (app) => MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) => PlayerProvider(repository: MockPlayerRepository()),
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
    expect(find.byKey(const ValueKey('score-final-replay')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('score-final-replay')));
    await tester.pump();
    expect(find.byKey(const ValueKey('score-replay-round-label')), findsOne);
    expect(_label(tester), 'Start');

    await tester.pumpAndSettle();
    expect(_label(tester), 'Final');
    expect(find.byType(LineChart), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Tapping the explicit replay button on the board re-arms the
    // animation even though the detail already played once.
    await tester.tap(find.text('Scoreboard'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('score-final-replay')));
    await tester.pump();
    expect(_label(tester), 'Start');
    await tester.pumpAndSettle();
    expect(_label(tester), 'Final');
  });

  testWidgets('chart avatars follow the replayed scores', (tester) async {
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _pumpReplay(tester);
    await tester.pump();

    final ana = find.byKey(const ValueKey('score-replay-chart-avatar-a'));
    final beto = find.byKey(const ValueKey('score-replay-chart-avatar-b'));
    expect(ana, findsOneWidget);
    expect(beto, findsOneWidget);
    final startTop = tester.getTopLeft(ana).dy;

    await tester.pump(const Duration(milliseconds: 150));
    final midTop = tester.getTopLeft(ana).dy;
    expect(midTop, lessThan(startTop));

    await tester.pumpAndSettle();
    final finalTop = tester.getTopLeft(ana).dy;
    expect(finalTop, lessThan(midTop));
    expect(tester.getTopLeft(beto).dy, greaterThan(finalTop));
    expect(tester.takeException(), isNull);
  });

  testWidgets('returning to the analysis tab does not auto-replay', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final detail = _finishedDetail();
    await pumpTestApp(
      tester,
      SingleChildScrollView(child: ScoreAnalysisView(detail: detail)),
      scaffold: true,
    );
    await tester.pumpAndSettle();
    expect(_label(tester), 'Final');

    await tester.tap(find.byKey(const ValueKey('score-analysis-tab-stats')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('score-analysis-tab-evolution')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('score-analysis-tab-evolution')),
    );
    await tester.pump();
    expect(_label(tester), 'Final');
    expect(_score(tester, 'a'), '20');
    expect(tester.takeException(), isNull);
  });

  testWidgets('replay panel fits a narrow phone', (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _pumpReplay(tester);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const ValueKey('score-replay-row-a')), findsOneWidget);
    expect(find.byKey(const ValueKey('score-replay-restart')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('long match replay duration, tooltip touch and detail update', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final base = _finishedDetail();
    final longRounds = [
      for (var i = 0; i < 15; i++)
        ScoreRound(
          id: 'long-$i',
          sessionId: 's1',
          roundNumber: i + 1,
          createdAt: DateTime(2026),
          entries: {'a': i.isEven ? 4 : 1, 'b': i.isOdd ? 5 : 2},
        ),
    ];
    final first = ScoreSessionDetail(
      session: base.session,
      players: base.players,
      rounds: longRounds,
    );
    var current = first;
    late StateSetter setHostState;
    await pumpTestApp(
      tester,
      Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) {
            setHostState = setState;
            return SingleChildScrollView(
              child: ScoreAnalysisView(detail: current),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    final chart = find.byType(LineChart);
    await tester.ensureVisible(chart);
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(tester.getCenter(chart));
    await tester.pump(const Duration(milliseconds: 80));
    await gesture.moveBy(const Offset(24, 0));
    await tester.pump(const Duration(milliseconds: 80));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Updating the detail with a shorter active match resets the replay.
    final shorter = ScoreSessionDetail(
      session: base.session.copyWith(status: 'active'),
      players: base.players,
      rounds: longRounds.take(3).toList(),
    );
    setHostState(() => current = shorter);
    await tester.pump();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
