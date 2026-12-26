import '../models/score_session.dart';

/// One finished match from a person's point of view.
class PlayerHistoryEntry {
  final ScoreSession session;
  final int? placement;
  final int total;

  const PlayerHistoryEntry({
    required this.session,
    required this.placement,
    required this.total,
  });

  bool get won => placement == 1;
  DateTime get date => session.finishedAt ?? session.startedAt;
}

/// Aggregated numbers for one game a person has played.
class PlayerGameStats {
  final String title;
  final int matches;
  final int wins;
  final int bestScore;

  const PlayerGameStats({
    required this.title,
    required this.matches,
    required this.wins,
    required this.bestScore,
  });
}

/// Profile numbers derived from finished score sessions.
///
/// Everything here is aggregation over rows already stored
/// (`score_sessions` + `score_session_players` snapshots): removing
/// a person from the roster does not erase this history, and no
/// schema change was needed to compute it.
class PlayerStats {
  final int matches;
  final int wins;
  final int podiums;
  final int? bestScore;
  final double? averageScore;

  /// Consecutive wins counting back from the most recent match.
  final int currentWinStreak;
  final List<PlayerGameStats> byGame;

  /// Most recent first.
  final List<PlayerHistoryEntry> history;

  const PlayerStats({
    required this.matches,
    required this.wins,
    required this.podiums,
    required this.bestScore,
    required this.averageScore,
    required this.currentWinStreak,
    required this.byGame,
    required this.history,
  });

  static const empty = PlayerStats(
    matches: 0,
    wins: 0,
    podiums: 0,
    bestScore: null,
    averageScore: null,
    currentWinStreak: 0,
    byGame: [],
    history: [],
  );

  bool get hasMatches => matches > 0;

  /// 0..1, or null when the person has not played yet.
  double? get winRate => matches == 0 ? null : wins / matches;
}

abstract final class PlayerStatsCalculator {
  /// [finished] may arrive in any order; entries are sorted newest
  /// first here. Only sessions where [playerId] actually sat at the
  /// table count. A shared first place counts as a win (placement 1).
  static PlayerStats forPlayer(
    String playerId,
    List<ScoreSessionDetail> finished,
  ) {
    final entries = <PlayerHistoryEntry>[];
    for (final detail in finished) {
      if (detail.session.status != 'finished') continue;
      for (final player in detail.players) {
        if (player.playerId != playerId) continue;
        entries.add(
          PlayerHistoryEntry(
            session: detail.session,
            placement: player.placement,
            total: player.finalTotal ?? 0,
          ),
        );
      }
    }
    if (entries.isEmpty) return PlayerStats.empty;
    entries.sort((a, b) {
      final byDate = b.date.compareTo(a.date);
      return byDate != 0
          ? byDate
          : b.session.startedAt.compareTo(a.session.startedAt);
    });

    var wins = 0;
    var podiums = 0;
    var totalPoints = 0;
    int? best;
    final games = <String, _GameAccumulator>{};
    for (final entry in entries) {
      if (entry.won) wins++;
      final placement = entry.placement;
      if (placement != null && placement <= 3) podiums++;
      totalPoints += entry.total;
      if (best == null || entry.total > best) best = entry.total;
      // Group by linked game when there is one, else by title, so a
      // free-form "Flip7" and the collection "Flip7" still merge
      // once the session gets linked.
      final key =
          entry.session.gameId ??
          'title:${entry.session.gameTitle.trim().toLowerCase()}';
      final acc = games.putIfAbsent(
        key,
        () => _GameAccumulator(entry.session.gameTitle),
      );
      acc.matches++;
      if (entry.won) acc.wins++;
      if (acc.bestScore == null || entry.total > acc.bestScore!) {
        acc.bestScore = entry.total;
      }
    }

    var streak = 0;
    for (final entry in entries) {
      if (!entry.won) break;
      streak++;
    }

    final byGame =
        games.values
            .map(
              (acc) => PlayerGameStats(
                title: acc.title,
                matches: acc.matches,
                wins: acc.wins,
                bestScore: acc.bestScore ?? 0,
              ),
            )
            .toList()
          ..sort((a, b) {
            final byMatches = b.matches.compareTo(a.matches);
            return byMatches != 0
                ? byMatches
                : a.title.toLowerCase().compareTo(b.title.toLowerCase());
          });

    return PlayerStats(
      matches: entries.length,
      wins: wins,
      podiums: podiums,
      bestScore: best,
      averageScore: totalPoints / entries.length,
      currentWinStreak: streak,
      byGame: byGame,
      history: entries,
    );
  }
}

class _GameAccumulator {
  final String title;
  int matches = 0;
  int wins = 0;
  int? bestScore;

  _GameAccumulator(this.title);
}
