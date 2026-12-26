import '../models/score_session.dart';

/// Pure score rules: totals are always derived from round entries.
class ScoreEngine {
  static Map<String, int> totals(ScoreSessionDetail d) {
    final totals = {for (final p in d.players) p.playerId: 0};
    for (final round in d.rounds) {
      round.entries.forEach((id, points) {
        totals[id] = (totals[id] ?? 0) + points;
      });
    }
    return totals;
  }

  static List<ScoreSessionPlayer> standings(ScoreSessionDetail d) {
    final totals = ScoreEngine.totals(d);
    final players = [...d.players];
    final lowest = d.session.mode == ScoreMode.lowest;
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
    final lowest = d.session.mode == ScoreMode.lowest;
    final best = lowest
        ? totals.values.reduce((a, b) => a < b ? a : b)
        : totals.values.reduce((a, b) => a > b ? a : b);
    return [
      for (final p in d.players)
        if ((totals[p.playerId] ?? 0) == best) p.playerId,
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
