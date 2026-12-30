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

  /// Running total after each round and the player's position
  /// (1-based, ties share the same place) at that point.
  final List<int> cumulativeScores;
  final List<int> positions;

  /// Points behind the current leader (0 when leading/tied).
  final int gapToLeader;

  /// Share of all points scored at the table, 0-100.
  final double pointsSharePercent;

  /// Rounds scoring exactly zero (a bust in card games, a blank
  /// round elsewhere) and rounds scoring below zero.
  final int zeroRounds;
  final int negativeRounds;

  final int? worstRoundPoints;
  final int? worstRoundNumber;

  /// Average over the last up-to-3 rounds, and how it compares with
  /// the rounds before them (null until there is a "before").
  final double recentAverage;
  final double? trendDelta;

  /// 0-100, 100 = same score every round. Null with <2 rounds,
  /// where consistency would be a made-up number.
  final int? consistencyPercent;

  /// Target mode only: points still needed and, at the current
  /// average pace, how many more rounds that takes.
  final int? pointsToTarget;
  final int? projectedRoundsToTarget;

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
    this.cumulativeScores = const [],
    this.positions = const [],
    this.gapToLeader = 0,
    this.pointsSharePercent = 0,
    this.zeroRounds = 0,
    this.negativeRounds = 0,
    this.worstRoundPoints,
    this.worstRoundNumber,
    this.recentAverage = 0,
    this.trendDelta,
    this.consistencyPercent,
    this.pointsToTarget,
    this.projectedRoundsToTarget,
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

  /// Running totals and leader ids after each round, in round order.
  final List<Map<String, int>> cumulativeByRound;
  final List<List<String>> leadersByRound;

  /// How often the sole/shared lead changed hands between rounds.
  final int leadChanges;

  /// Biggest deficit the current leader(s) ever faced, in points:
  /// the comeback behind the current standings.
  final int leaderComeback;

  final bool lowerIsBetter;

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
    this.cumulativeByRound = const [],
    this.leadersByRound = const [],
    this.leadChanges = 0,
    this.leaderComeback = 0,
    this.lowerIsBetter = false,
  });
}

class ScoreAnalytics {
  /// Builds the full analysis for [detail]. Empty matches yield empty
  /// lists and zeroed highlights without throwing.
  static MatchScoreAnalytics analyze(ScoreSessionDetail detail) {
    final totals = ScoreEngine.totals(detail);
    final standings = ScoreEngine.standings(detail);
    final lower =
        ScoreRules.of(
          detail.session.scoringRule,
          customCategories: detail.session.customCategories,
        ).lowerIsBetter ||
        detail.session.mode == ScoreMode.lowest;

    final roundScores = {
      for (final player in standings) player.playerId: <int>[],
    };
    final running = {for (final player in standings) player.playerId: 0};
    final rounds = <RoundScoreAnalytics>[];
    final leaderSets = <Set<String>>[];
    final cumulativeByRound = <Map<String, int>>[];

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
      cumulativeByRound.add(Map.unmodifiable(Map.of(running)));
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

    final leaderTotal = standings.isEmpty
        ? 0
        : (totals[standings.first.playerId] ?? 0);
    final tableTotal = totals.values.fold<int>(0, (sum, v) => sum + v);
    final target =
        detail.session.mode == ScoreMode.target &&
            !lower &&
            (detail.session.targetScore ?? 0) > 0
        ? detail.session.targetScore
        : null;

    // Position after each round (ties share the same place), used by
    // the per-player history in the analysis UI.
    final positionsByPlayer = {
      for (final player in standings) player.playerId: <int>[],
    };
    for (final snapshot in cumulativeByRound) {
      final ordered = [...standings]
        ..sort((a, b) {
          final totalA = snapshot[a.playerId] ?? 0;
          final totalB = snapshot[b.playerId] ?? 0;
          final byTotal = lower
              ? totalA.compareTo(totalB)
              : totalB.compareTo(totalA);
          return byTotal != 0 ? byTotal : a.seatOrder.compareTo(b.seatOrder);
        });
      final roundPlacements = <String, int>{};
      for (var i = 0; i < ordered.length; i++) {
        final id = ordered[i].playerId;
        if (i > 0) {
          final previousId = ordered[i - 1].playerId;
          if ((snapshot[id] ?? 0) == (snapshot[previousId] ?? 0)) {
            roundPlacements[id] = roundPlacements[previousId]!;
          } else {
            roundPlacements[id] = i + 1;
          }
        } else {
          roundPlacements[id] = 1;
        }
      }
      for (final player in standings) {
        positionsByPlayer[player.playerId]!.add(
          roundPlacements[player.playerId] ?? 0,
        );
      }
    }

    final players = <PlayerScoreAnalytics>[];
    for (final player in standings) {
      final id = player.playerId;
      final scores = roundScores[id] ?? const <int>[];
      final total = totals[id] ?? 0;
      final average = scores.isEmpty ? 0.0 : total / scores.length;

      int? bestPoints;
      int? bestNumber;
      int? worstPoints;
      int? worstNumber;
      for (var i = 0; i < scores.length; i++) {
        final score = scores[i];
        if (bestPoints == null ||
            (lower ? score < bestPoints : score > bestPoints)) {
          bestPoints = score;
          bestNumber = i + 1;
        }
        if (worstPoints == null ||
            (lower ? score > worstPoints : score < worstPoints)) {
          worstPoints = score;
          worstNumber = i + 1;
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

      final recentCount = math.min(3, scores.length);
      final recent = scores.sublist(scores.length - recentCount);
      final recentAverage = recent.isEmpty
          ? 0.0
          : recent.fold<int>(0, (sum, v) => sum + v) / recent.length;
      final prior = scores.sublist(0, scores.length - recentCount);
      final trendDelta = prior.isEmpty
          ? null
          : recentAverage -
                prior.fold<int>(0, (sum, v) => sum + v) / prior.length;
      final meanAbs = scores.isEmpty
          ? 0.0
          : scores.fold<int>(0, (sum, v) => sum + v.abs()) / scores.length;
      final sd = math.sqrt(variance);
      final consistency = scores.length < 2
          ? null
          : meanAbs == 0
          ? 100
          : (100 * (1 - math.min(1.0, sd / meanAbs))).round();
      final pointsToTarget = target == null
          ? null
          : math.max(0, target - total);
      final projected = pointsToTarget == null
          ? null
          : pointsToTarget == 0
          ? 0
          : average > 0
          ? (pointsToTarget / average).ceil()
          : null;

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
          cumulativeScores: List.unmodifiable([
            for (final snapshot in cumulativeByRound) snapshot[id] ?? 0,
          ]),
          positions: List.unmodifiable(positionsByPlayer[id] ?? const <int>[]),
          gapToLeader: lower ? total - leaderTotal : leaderTotal - total,
          pointsSharePercent: tableTotal > 0 ? total / tableTotal * 100 : 0,
          zeroRounds: scores.where((v) => v == 0).length,
          negativeRounds: scores.where((v) => v < 0).length,
          worstRoundPoints: worstPoints,
          worstRoundNumber: worstNumber,
          recentAverage: recentAverage,
          trendDelta: trendDelta,
          consistencyPercent: consistency,
          pointsToTarget: pointsToTarget,
          projectedRoundsToTarget: projected,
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

    var leadChanges = 0;
    Set<String>? previousLeaders;
    for (final leaders in leaderSets) {
      if (leaders.isEmpty) continue;
      if (previousLeaders != null &&
          (leaders.length != previousLeaders.length ||
              !leaders.containsAll(previousLeaders))) {
        leadChanges++;
      }
      previousLeaders = leaders;
    }
    var leaderComeback = 0;
    if (standings.isNotEmpty) {
      final leaderId = standings.first.playerId;
      for (final snapshot in cumulativeByRound) {
        final mine = snapshot[leaderId] ?? 0;
        final bestOther = snapshot.entries
            .where((e) => e.key != leaderId)
            .fold<int?>(null, (best, e) {
              if (best == null) return e.value;
              return lower ? math.min(best, e.value) : math.max(best, e.value);
            });
        if (bestOther != null) {
          final deficit = lower ? mine - bestOther : bestOther - mine;
          if (deficit > leaderComeback) leaderComeback = deficit;
        }
      }
    }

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
      cumulativeByRound: List.unmodifiable(cumulativeByRound),
      leadersByRound: List.unmodifiable([
        for (final leaders in leaderSets) List<String>.unmodifiable(leaders),
      ]),
      leadChanges: leadChanges,
      leaderComeback: leaderComeback,
      lowerIsBetter: lower,
    );
  }
}
