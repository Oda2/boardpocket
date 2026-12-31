import 'package:boardpocket/data/models/score_rule.dart';
import 'package:boardpocket/data/models/score_session.dart';
import 'package:boardpocket/presentation/widgets/score_analysis_view.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/test_app.dart';

ScoreSessionDetail _detail() => ScoreSessionDetail(
  session: ScoreSession(
    id: 's1',
    gameTitle: 'Catan',
    targetScore: 15,
    scoringRule: ScoreRule.standard,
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

Future<void> _pump(WidgetTester tester) async {
  await pumpTestApp(
    tester,
    SingleChildScrollView(child: ScoreAnalysisView(detail: _detail())),
    scaffold: true,
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('analysis switches between evolution and statistics', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.byType(LineChart), findsOneWidget);
    expect(find.byKey(const ValueKey('score-analysis-tab-stats')), findsOne);
    expect(find.text('Round 1'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('score-analysis-tab-stats')));
    await tester.pumpAndSettle();
    expect(find.byType(LineChart), findsNothing);
    expect(find.text('Match overview'), findsOneWidget);
    expect(find.text('Rounds'), findsOneWidget);
    expect(find.text('6'), findsWidgets); // final margin
    expect(find.text('1 in a row'), findsOneWidget);
    expect(find.text('Points share'), findsOneWidget);
    expect(find.text('Round by round'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(
      find.byKey(const ValueKey('score-analysis-stats-players')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('score-analysis-stats-players')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Performance by player'), findsOneWidget);
    expect(find.text('6.7'), findsWidgets); // Ana avg / round
    expect(find.text('2/3 · 67%'), findsOneWidget); // Ana round wins
    expect(find.text('Consistency'), findsWidgets);
    expect(find.text('65%'), findsOneWidget); // Ana consistency
    expect(find.text('Round history'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('score-analysis-player-a')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('score-analysis-player-b')));
    await tester.pumpAndSettle();
    expect(find.text('1/3 · 33%'), findsOneWidget);
    expect(find.text('Beto'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(
      find.byKey(const ValueKey('score-analysis-tab-evolution')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('score-analysis-tab-evolution')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(LineChart), findsOneWidget);
  });

  testWidgets('statistics tab fits a narrow phone', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _pump(tester);
    await tester.tap(find.byKey(const ValueKey('score-analysis-tab-stats')));
    await tester.pumpAndSettle();
    expect(find.text('Match overview'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.fling(
      find.byType(SingleChildScrollView),
      const Offset(0, -900),
      1000,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(
      find.byKey(const ValueKey('score-analysis-stats-players')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('score-analysis-stats-players')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Performance by player'), findsOneWidget);
    await tester.fling(
      find.byType(SingleChildScrollView),
      const Offset(0, -900),
      1000,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('stat tiles are uniform and labels are not squeezed', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _pump(tester);
    await tester.tap(find.byKey(const ValueKey('score-analysis-tab-stats')));
    await tester.pumpAndSettle();

    // Metric labels get their own line(s) above the value instead
    // of sharing a narrow row that truncated them with "...".
    final overviewLabel = tester.widget<Text>(
      find.text('Avg / player / round').first,
    );
    expect(overviewLabel.maxLines, 2);

    // Tiles in the same overview row share one height even when
    // only one of them carries a detail line.
    Size tileSize(String label) {
      final container = find.ancestor(
        of: find.text(label).first,
        matching: find.byType(Container),
      );
      return tester.getSize(container.first);
    }

    expect(tileSize('Rounds').height, tileSize('Avg / player / round').height);
    expect(tileSize('Rounds').width, tileSize('Avg / player / round').width);

    await tester.tap(
      find.byKey(const ValueKey('score-analysis-stats-players')),
    );
    await tester.pumpAndSettle();
    final avgLabel = tester.widget<Text>(find.text('Avg / round').first);
    expect(avgLabel.maxLines, 2);
    expect(tester.takeException(), isNull);
  });
}
