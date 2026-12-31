import '../models/play_record.dart';
import '../models/score_session.dart';
import 'score_engine.dart';

/// One player's win total at the table for a single game.
class GameWinnerStat {
  final String playerId;
  final String playerName;
  final int wins;

  const GameWinnerStat({
    required this.playerId,
    required this.playerName,
    required this.wins,
  });
}

/// General analysis for one game's "Matches" tab: finished/abandoned
/// score matches, table winners and time played from the dated plays.
class GameMatchStats {
  final List<ScoreSessionDetail> matches;
  final List<ScoreSessionDetail> finishedMatches;
  final List<GameWinnerStat> topWinners;
  final int totalPlayTimeMs;
  final int? averagePlayTimeMs;
  final int timedPlays;

  const GameMatchStats({
    required this.matches,
    required this.finishedMatches,
    required this.topWinners,
    required this.totalPlayTimeMs,
    required this.averagePlayTimeMs,
    required this.timedPlays,
  });

  static const empty = GameMatchStats(
    matches: [],
    finishedMatches: [],
    topWinners: [],
    totalPlayTimeMs: 0,
    averagePlayTimeMs: null,
    timedPlays: 0,
  );

  static GameMatchStats compute({
    required String gameId,
    required String gameTitle,
    required List<ScoreSessionDetail> sessions,
    required List<PlayRecord> records,
  }) {
    final title = gameTitle.trim().toLowerCase();
    final matching = <ScoreSessionDetail>[];
    for (final detail in sessions) {
      final session = detail.session;
      final sameId = session.gameId != null && session.gameId == gameId;
      final sameTitle =
          session.gameId == null &&
          title.isNotEmpty &&
          session.gameTitle.trim().toLowerCase() == title;
      if (sameId || sameTitle) matching.add(detail);
    }
    matching.sort((a, b) {
      final byDate = (b.session.finishedAt ?? b.session.startedAt).compareTo(
        a.session.finishedAt ?? a.session.startedAt,
      );
      return byDate != 0
          ? byDate
          : b.session.startedAt.compareTo(a.session.startedAt);
    });
    final finished = [
      for (final detail in matching)
        if (detail.session.status == 'finished') detail,
    ];

    final wins = <String, int>{};
    final names = <String, String>{};
    for (final detail in finished) {
      final winners = <String>{};
      for (final player in detail.players) {
        if (player.placement == 1) {
          final key = player.playerId.isNotEmpty
              ? player.playerId
              : 'name:${player.playerName}';
          winners.add(key);
          names[key] = player.playerName;
        }
      }
      if (winners.isEmpty) {
        for (final id in ScoreEngine.winnerIds(detail)) {
          final player = detail.players.where((p) => p.playerId == id);
          if (player.isEmpty) continue;
          final key = id.isNotEmpty ? id : 'name:${player.first.playerName}';
          winners.add(key);
          names[key] = player.first.playerName;
        }
      }
      for (final key in winners) {
        wins[key] = (wins[key] ?? 0) + 1;
      }
    }
    final topWinners =
        [
          for (final entry in wins.entries)
            GameWinnerStat(
              playerId: entry.key,
              playerName: names[entry.key] ?? '',
              wins: entry.value,
            ),
        ]..sort((a, b) {
          final byWins = b.wins.compareTo(a.wins);
          return byWins != 0
              ? byWins
              : a.playerName.toLowerCase().compareTo(
                  b.playerName.toLowerCase(),
                );
        });

    final durations = <int>[];
    for (final record in records) {
      final duration = record.durationMs;
      if (duration != null && duration > 0) durations.add(duration);
    }
    if (durations.isEmpty) {
      for (final detail in finished) {
        final duration = detail.session.trackedDuration;
        if (duration != null && duration.inMilliseconds > 0) {
          durations.add(duration.inMilliseconds);
        }
      }
    }
    final totalTime = durations.fold<int>(0, (sum, value) => sum + value);
    return GameMatchStats(
      matches: List.unmodifiable(matching),
      finishedMatches: List.unmodifiable(finished),
      topWinners: List.unmodifiable(topWinners),
      totalPlayTimeMs: totalTime,
      averagePlayTimeMs: durations.isEmpty
          ? null
          : (totalTime / durations.length).round(),
      timedPlays: durations.length,
    );
  }
}
