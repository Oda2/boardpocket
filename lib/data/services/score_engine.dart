import '../models/score_session.dart';
import 'score_rules.dart';

/// Pure score rules: totals are always derived from round entries.
class ScoreEngine {
  static Map<String, int> totals(ScoreSessionDetail d) {
    // A finished session viewed from history may carry only the
    // final snapshot (no rounds loaded): trust finalTotal then,
    // instead of showing everyone on zero.
    if (d.session.status == 'finished' && d.rounds.isEmpty) {
      return {for (final p in d.players) p.playerId: p.finalTotal ?? 0};
    }
    final totals = {for (final p in d.players) p.playerId: 0};
    for (final round in d.rounds) {
      round.entries.forEach((id, points) {
        totals[id] = (totals[id] ?? 0) + points;
      });
    }
    return totals;
  }

  static bool _lowerIsBetter(ScoreSessionDetail d) =>
      ScoreRules.of(d.session.scoringRule).lowerIsBetter ||
      d.session.mode == ScoreMode.lowest;

  static List<ScoreSessionPlayer> standings(ScoreSessionDetail d) {
    final totals = ScoreEngine.totals(d);
    final players = [...d.players];
    final lowest = _lowerIsBetter(d);
    players.sort((a, b) {
      final byTotal = lowest
          ? (totals[a.playerId] ?? 0).compareTo(totals[b.playerId] ?? 0)
          : (totals[b.playerId] ?? 0).compareTo(totals[a.playerId] ?? 0);
      return byTotal != 0 ? byTotal : a.seatOrder.compareTo(b.seatOrder);
    });
    return players;
  }

  static bool isFinished(ScoreSessionDetail d) {
    if (d.rounds.isEmpty) return false;
    final totals = ScoreEngine.totals(d);
    return switch (d.session.mode) {
      ScoreMode.target =>
        d.session.targetScore != null &&
            totals.values.any((t) => t >= d.session.targetScore!),
      ScoreMode.fixedRounds =>
        d.session.totalRounds != null &&
            d.rounds.length >= d.session.totalRounds!,
      ScoreMode.lowest || ScoreMode.elimination =>
        d.session.targetScore != null &&
            totals.values.any((t) => t >= d.session.targetScore!),
      ScoreMode.free => false,
    };
  }

  static List<String> winnerIds(ScoreSessionDetail d) {
    if (d.players.isEmpty) return const [];
    final totals = ScoreEngine.totals(d);
    final lowest = _lowerIsBetter(d);
    final best = lowest
        ? totals.values.reduce((a, b) => a < b ? a : b)
        : totals.values.reduce((a, b) => a > b ? a : b);
    return [
      for (final p in d.players)
        if ((totals[p.playerId] ?? 0) == best) p.playerId,
    ];
  }

  /// Cumulative total for each player after every round, keyed by player id.
  ///
  /// The list for a player always has one entry per round (missing entries
  /// count as 0), which is exactly what the round-by-round chart plots.
  static Map<String, List<int>> cumulativeSeries(ScoreSessionDetail d) {
    final running = {for (final p in d.players) p.playerId: 0};
    final series = {for (final p in d.players) p.playerId: <int>[]};
    for (final round in d.rounds) {
      for (final p in d.players) {
        final points = round.entries[p.playerId] ?? 0;
        final total = (running[p.playerId] ?? 0) + points;
        running[p.playerId] = total;
        series[p.playerId]!.add(total);
      }
    }
    return series;
  }

  /// Points scored in one round by every player (missing = 0).
  static Map<String, int> roundPoints(ScoreSessionDetail d, ScoreRound round) =>
      {for (final p in d.players) p.playerId: round.entries[p.playerId] ?? 0};

  /// Player(s) with the best score in a given round, respecting the
  /// session's lowest-score mode. Empty when there are no rounds yet.
  static List<String> roundBestIds(ScoreSessionDetail d, int roundIndex) {
    if (roundIndex < 0 || roundIndex >= d.rounds.length) return const [];
    final points = roundPoints(d, d.rounds[roundIndex]);
    if (points.isEmpty) return const [];
    final lowest = _lowerIsBetter(d);
    final best = points.values.reduce(
      (a, b) => lowest ? (a < b ? a : b) : (a > b ? a : b),
    );
    return [
      for (final entry in points.entries)
        if (entry.value == best) entry.key,
    ];
  }

  /// Competition placements: 1, 2, 2, 4.
  static Map<String, int> placements(ScoreSessionDetail d) {
    final totals = ScoreEngine.totals(d);
    final ordered = standings(d);
    final result = <String, int>{};
    for (var i = 0; i < ordered.length; i++) {
      final id = ordered[i].playerId;
      if (i > 0 && totals[id] == totals[ordered[i - 1].playerId]) {
        result[id] = result[ordered[i - 1].playerId]!;
      } else {
        result[id] = i + 1;
      }
    }
    return result;
  }
}
