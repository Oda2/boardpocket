import 'package:boardpocket/data/models/score_rule.dart';
import 'package:boardpocket/data/models/score_session.dart';
import 'package:boardpocket/data/services/score_analytics.dart';
import 'package:flutter_test/flutter_test.dart';

ScoreSessionDetail _detail({
  ScoreRule rule = ScoreRule.standard,
  List<Map<String, int>> rounds = const [],
}) {
  return ScoreSessionDetail(
    session: ScoreSession(
      id: 's1',
      gameTitle: 'Game',
      scoringRule: rule,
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
      ScoreSessionPlayer(
        sessionId: 's1',
        playerId: 'c',
        playerName: 'Carla',
        seatOrder: 2,
      ),
    ],
    rounds: [
      for (var i = 0; i < rounds.length; i++)
        ScoreRound(
          id: 'r${i + 1}',
          sessionId: 's1',
          roundNumber: i + 1,
          createdAt: DateTime(2026),
          entries: rounds[i],
        ),
    ],
  );
}

void main() {
  group('ScoreAnalytics', () {
    test('computes per-player metrics and match highlights', () {
      final analytics = ScoreAnalytics.analyze(
        _detail(
          rounds: [
            {'a': 12, 'b': 8, 'c': 5},
            {'a': 4, 'b': 10, 'c': 5},
            {'a': 6, 'b': 2, 'c': 20},
          ],
        ),
      );
      expect(analytics.roundCount, 3);
      expect(analytics.playerCount, 3);
      expect(analytics.players.map((p) => p.playerId), ['c', 'a', 'b']);
      final ana = analytics.players.firstWhere((p) => p.playerId == 'a');
      expect(ana.total, 22);
      expect(ana.averagePerRound, closeTo(22 / 3, 0.001));
      expect(ana.bestRoundPoints, 12);
      expect(ana.bestRoundNumber, 1);
      expect(ana.roundWins, 1);
      expect(ana.standardDeviation, closeTo(3.399, 0.01));
      expect(ana.roundsLed, 1);
      expect(ana.bestWinStreak, 1);
      expect(ana.roundScores, [12, 4, 6]);

      final carla = analytics.players.firstWhere((p) => p.playerId == 'c');
      expect(carla.roundsLed, 1);
      expect(analytics.mostRoundsLedPlayerIds, ['c', 'a', 'b']);
      expect(analytics.mostRoundsLedCount, 1);
      expect(analytics.longestStreakCount, 1);
      expect(analytics.longestStreakPlayerIds.toSet(), {'a', 'b', 'c'});
      expect(analytics.bestRoundPlayerId, 'c');
      expect(analytics.bestRoundPlayerName, 'Carla');
      expect(analytics.bestRoundNumber, 3);
      expect(analytics.bestRoundPoints, 20);
      expect(analytics.finalMargin, 8);
      expect(analytics.averagePointsPerRound, closeTo(72 / 9, 0.001));
      expect(analytics.rounds.first.bestIds, ['a']);
    });

    test('honours lowest-score-wins direction', () {
      final analytics = ScoreAnalytics.analyze(
        _detail(
          rule: ScoreRule.lowest,
          rounds: [
            {'a': 5, 'b': 10, 'c': 8},
            {'a': 9, 'b': 2, 'c': 6},
            {'a': 4, 'b': 7, 'c': 8},
          ],
        ),
      );
      final standings = analytics.players.map((p) => p.playerId).toList();
      expect(standings.first, 'a');
      final ana = analytics.players.firstWhere((p) => p.playerId == 'a');
      expect(ana.bestRoundPoints, 4);
      expect(ana.bestRoundNumber, 3);
      expect(ana.roundWins, 2);
      expect(analytics.bestRoundPlayerId, 'b');
      expect(analytics.bestRoundPoints, 2);
      // Carla leads after round 1 (8), Ana leads after rounds 2-3 (9 and 4).
      expect(
        analytics.players.firstWhere((p) => p.playerId == 'a').roundsLed,
        2,
      );
      expect(
        analytics.players.firstWhere((p) => p.playerId == 'b').roundsLed,
        1,
      );
      expect(
        analytics.players.firstWhere((p) => p.playerId == 'c').roundsLed,
        0,
      );
    });

    test('empty or all-zero rounds are safe and not counted as wins', () {
      final empty = ScoreAnalytics.analyze(_detail());
      expect(empty.roundCount, 0);
      expect(empty.averagePointsPerRound, 0);
      expect(empty.bestRoundPoints, isNull);
      expect(empty.mostRoundsLedPlayerIds, isEmpty);
      expect(empty.players.every((p) => p.bestRoundPoints == null), isTrue);

      final zeros = ScoreAnalytics.analyze(
        _detail(
          rounds: [
            {'a': 0, 'b': 0, 'c': 0},
          ],
        ),
      );
      expect(zeros.rounds.single.hasAnyPoints, isFalse);
      expect(zeros.rounds.single.bestIds, isEmpty);
      expect(zeros.mostRoundsLedCount, 0);
      expect(zeros.longestStreakCount, 0);
      expect(zeros.bestRoundPoints, isNull);
      expect(zeros.players.every((p) => p.roundWins == 0), isTrue);
    });
  });
}
