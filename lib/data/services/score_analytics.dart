import 'dart:math' as math;

import '../models/score_session.dart';
import 'score_engine.dart';
import 'score_rules.dart';

/// Per-player statistics derived from the round entries of one match.
class PlayerScoreAnalytics {
  final String playerId;
  final String playerName;
  final int total;
  final double averagePerRound;
  final int? bestRoundPoints;
  final int? bestRoundNumber;
  final int roundWins;
  final double standardDeviation;
  final int roundsLed;
  final int bestWinStreak;
  final List<int> roundScores;

  const PlayerScoreAnalytics({
    required this.playerId,
    required this.playerName,
    required this.total,
    required this.averagePerRound,
    required this.bestRoundPoints,
    required this.bestRoundNumber,
    required this.roundWins,
    required this.standardDeviation,
    required this.roundsLed,
    required this.bestWinStreak,
    required this.roundScores,
  });
}

/// One round's winner set plus the raw points, for the analysis UI.
class RoundScoreAnalytics {
  final int roundNumber;
  final Map<String, int> points;
  final List<String> bestIds;
  final bool hasAnyPoints;

  const RoundScoreAnalytics({
    required this.roundNumber,
    required this.points,
    required this.bestIds,
    required this.hasAnyPoints,
  });
}

/// Match-level insights and all player rows, computed once from the
/// score detail. Pure data so it is cheap to recompute and easy to test.
class MatchScoreAnalytics {
  final int roundCount;
  final int playerCount;
  final double averagePointsPerRound;
  final int finalMargin;
  final String? bestRoundPlayerId;
  final String? bestRoundPlayerName;
  final int? bestRoundNumber;
  final int? bestRoundPoints;
  final List<String> mostRoundsLedPlayerIds;
  final int mostRoundsLedCount;
  final List<String> longestStreakPlayerIds;
  final int longestStreakCount;
  final List<PlayerScoreAnalytics> players;
  final List<RoundScoreAnalytics> rounds;

  const MatchScoreAnalytics({
    required this.roundCount,
    required this.playerCount,
    required this.averagePointsPerRound,
    required this.finalMargin,
    required this.bestRoundPlayerId,
    required this.bestRoundPlayerName,
    required this.bestRoundNumber,
    required this.bestRoundPoints,
    required this.mostRoundsLedPlayerIds,
    required this.mostRoundsLedCount,
    required this.longestStreakPlayerIds,
    required this.longestStreakCount,
    required this.players,
    required this.rounds,
  });
}

class ScoreAnalytics {
  /// Builds the full analysis for [detail]. Empty matches yield empty
  /// lists and zeroed highlights without throwing.
  static MatchScoreAnalytics analyze(ScoreSessionDetail detail) {
    final totals = ScoreEngine.totals(detail);
    final standings = ScoreEngine.standings(detail);
    final lower =
        ScoreRules.of(detail.session.scoringRule).lowerIsBetter ||
        detail.session.mode == ScoreMode.lowest;

    final roundScores = {
      for (final player in standings) player.playerId: <int>[],
    };
    final running = {for (final player in standings) player.playerId: 0};
    final rounds = <RoundScoreAnalytics>[];
    final leaderSets = <Set<String>>[];

    for (var i = 0; i < detail.rounds.length; i++) {
      final round = detail.rounds[i];
      final points = ScoreEngine.roundPoints(detail, round);
      final hasAnyPoints = points.values.any((value) => value != 0);
      final bestIds = hasAnyPoints
          ? ScoreEngine.roundBestIds(detail, i)
          : const <String>[];
      for (final player in standings) {
        final pointsInRound = points[player.playerId] ?? 0;
        roundScores[player.playerId]!.add(pointsInRound);
        running[player.playerId] =
            (running[player.playerId] ?? 0) + pointsInRound;
      }
      final hasAnyTotal = running.values.any((value) => value != 0);
      if (!hasAnyTotal) {
        leaderSets.add(const {});
      } else {
        final bestTotal = running.values.reduce(
          (a, b) => lower ? (a < b ? a : b) : (a > b ? a : b),
        );
        leaderSets.add({
          for (final entry in running.entries)
            if (entry.value == bestTotal) entry.key,
        });
      }
      rounds.add(
        RoundScoreAnalytics(
          roundNumber: round.roundNumber,
          points: Map.unmodifiable(points),
          bestIds: List.unmodifiable(bestIds),
          hasAnyPoints: hasAnyPoints,
        ),
      );
    }

    final players = <PlayerScoreAnalytics>[];
    for (final player in standings) {
      final id = player.playerId;
      final scores = roundScores[id] ?? const <int>[];
      final total = totals[id] ?? 0;
      final average = scores.isEmpty ? 0.0 : total / scores.length;

      int? bestPoints;
      int? bestNumber;
      for (var i = 0; i < scores.length; i++) {
        final score = scores[i];
        if (bestPoints == null ||
            (lower ? score < bestPoints : score > bestPoints)) {
          bestPoints = score;
          bestNumber = i + 1;
        }
      }

      final variance = scores.isEmpty
          ? 0.0
          : scores
                    .map((score) => math.pow(score - average, 2))
                    .fold<double>(0, (sum, value) => sum + value) /
                scores.length;
      final roundWins = rounds.where((r) => r.bestIds.contains(id)).length;
      var bestStreak = 0;
      var currentStreak = 0;
      for (final round in rounds) {
        if (round.bestIds.contains(id)) {
          currentStreak++;
          if (currentStreak > bestStreak) bestStreak = currentStreak;
        } else {
          currentStreak = 0;
        }
      }
      final roundsLed = leaderSets
          .where((leaders) => leaders.contains(id))
          .length;

      players.add(
        PlayerScoreAnalytics(
          playerId: id,
          playerName: player.playerName,
          total: total,
          averagePerRound: average,
          bestRoundPoints: bestPoints,
          bestRoundNumber: bestNumber,
          roundWins: roundWins,
          standardDeviation: math.sqrt(variance),
          roundsLed: roundsLed,
          bestWinStreak: bestStreak,
          roundScores: List.unmodifiable(scores),
        ),
      );
    }

    String? bestPlayerId;
    String? bestPlayerName;
    int? bestRoundNumber;
    int? bestRoundPoints;
    for (final round in rounds) {
      if (!round.hasAnyPoints) continue;
      for (final player in detail.players) {
        final points = round.points[player.playerId] ?? 0;
        if (bestRoundPoints == null ||
            (lower ? points < bestRoundPoints : points > bestRoundPoints)) {
          bestRoundPoints = points;
          bestPlayerId = player.playerId;
          bestPlayerName = player.playerName;
          bestRoundNumber = round.roundNumber;
        }
      }
    }

    var mostRoundsLedCount = 0;
    for (final player in players) {
      if (player.roundsLed > mostRoundsLedCount) {
        mostRoundsLedCount = player.roundsLed;
      }
    }
    final mostRoundsLedIds = mostRoundsLedCount == 0
        ? const <String>[]
        : [
            for (final player in players)
              if (player.roundsLed == mostRoundsLedCount) player.playerId,
          ];

    var longestStreakCount = 0;
    for (final player in players) {
      if (player.bestWinStreak > longestStreakCount) {
        longestStreakCount = player.bestWinStreak;
      }
    }
    final longestStreakIds = longestStreakCount == 0
        ? const <String>[]
        : [
            for (final player in players)
              if (player.bestWinStreak == longestStreakCount) player.playerId,
          ];

    var finalMargin = 0;
    if (standings.length >= 2) {
      final first = totals[standings[0].playerId] ?? 0;
      final second = totals[standings[1].playerId] ?? 0;
      finalMargin = math.max(0, lower ? second - first : first - second);
    }

    var totalRoundPoints = 0;
    for (final round in rounds) {
      for (final player in standings) {
        totalRoundPoints += round.points[player.playerId] ?? 0;
      }
    }
    final averagePointsPerRound = rounds.isEmpty || standings.isEmpty
        ? 0.0
        : totalRoundPoints / rounds.length / standings.length;

    return MatchScoreAnalytics(
      roundCount: detail.rounds.length,
      playerCount: standings.length,
      averagePointsPerRound: averagePointsPerRound,
      finalMargin: finalMargin,
      bestRoundPlayerId: bestPlayerId,
      bestRoundPlayerName: bestPlayerName,
      bestRoundNumber: bestRoundNumber,
      bestRoundPoints: bestRoundPoints,
      mostRoundsLedPlayerIds: List.unmodifiable(mostRoundsLedIds),
      mostRoundsLedCount: mostRoundsLedCount,
      longestStreakPlayerIds: List.unmodifiable(longestStreakIds),
      longestStreakCount: longestStreakCount,
      players: List.unmodifiable(players),
      rounds: List.unmodifiable(rounds),
    );
  }
}
