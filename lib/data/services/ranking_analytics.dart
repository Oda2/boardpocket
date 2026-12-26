import '../../core/utils/category_normalize.dart';
import '../models/game.dart';
import '../models/play_record.dart';

/// One game's summarized ranking numbers.
///
/// Play/win/loss counters come from [Game] (they include legacy plays
/// that predate dated history). [neutralPlays] comes from the dated
/// history because a neutral play has no win/loss and must not be
/// mistaken for an old "record just a play" entry.
class RankingGameStat {
  final Game game;
  final int plays;
  final int wins;
  final int losses;
  final int neutralPlays;
  final int decidedPlays;
  final double winRate;

  const RankingGameStat({
    required this.game,
    required this.plays,
    required this.wins,
    required this.losses,
    required this.neutralPlays,
    required this.decidedPlays,
    required this.winRate,
  });
}

/// Plays and results grouped by normalized category.
class RankingCategoryStat {
  final String label;
  final String key;
  final int gamesCount;
  final int plays;
  final int wins;
  final int losses;
  final int decidedPlays;
  final double winRate;

  const RankingCategoryStat({
    required this.label,
    required this.key,
    required this.gamesCount,
    required this.plays,
    required this.wins,
    required this.losses,
    required this.decidedPlays,
    required this.winRate,
  });
}

/// Plays recorded on one calendar day.
class RankingDayActivity {
  final DateTime day;
  final int plays;
  final int wins;
  final int losses;
  final int neutral;

  const RankingDayActivity({
    required this.day,
    required this.plays,
    required this.wins,
    required this.losses,
    required this.neutral,
  });

  int get decided => wins + losses;
}

/// Complete ranking analysis derived from the tracked games and their
/// dated play history.
///
/// The summary totals always use the [Game] counters so legacy plays
/// stay counted; dated-only insights (streaks, activity, sessions,
/// neutral plays) use [PlayRecord]s when available.
class RankingAnalytics {
  /// Minimum decided plays a game needs to be eligible as the best
  /// win-rate highlight, so a single lucky play does not top it.
  static const int bestWinRateMinDecided = 3;

  final List<RankingGameStat> gameStats;
  final List<RankingCategoryStat> categories;
  final List<PlayRecord> records;
  final DateTime computedAt;

  final int totalPlays;
  final int totalWins;
  final int totalLosses;
  final int neutralPlays;
  final int decidedPlays;
  final double winRate;
  final int gamesTotal;
  final int gamesPlayed;
  final int ownedGames;
  final int outsideCollectionGames;
  final double averagePlaysPerPlayedGame;
  final int activeDays;
  final int timedPlays;
  final int totalPlayTimeMs;
  final double? averagePlayTimeMs;
  final int? currentStreak;
  final bool? currentStreakWon;
  final int bestWinStreak;
  final DateTime? lastPlayed;

  final RankingGameStat? topGame;
  final RankingGameStat? bestWinRateGame;
  final RankingCategoryStat? topCategory;

  const RankingAnalytics._({
    required this.gameStats,
    required this.categories,
    required this.records,
    required this.computedAt,
    required this.totalPlays,
    required this.totalWins,
    required this.totalLosses,
    required this.neutralPlays,
    required this.decidedPlays,
    required this.winRate,
    required this.gamesTotal,
    required this.gamesPlayed,
    required this.ownedGames,
    required this.outsideCollectionGames,
    required this.averagePlaysPerPlayedGame,
    required this.activeDays,
    required this.timedPlays,
    required this.totalPlayTimeMs,
    required this.averagePlayTimeMs,
    required this.currentStreak,
    required this.currentStreakWon,
    required this.bestWinStreak,
    required this.lastPlayed,
    required this.topGame,
    required this.bestWinRateGame,
    required this.topCategory,
  });

  factory RankingAnalytics.compute({
    required List<Game> games,
    List<PlayRecord> records = const [],
    DateTime? now,
  }) {
    final computedAt = now ?? DateTime.now();
    final gameIds = {for (final game in games) game.id};
    final filteredRecords =
        records.where((record) => gameIds.contains(record.gameId)).toList()
          ..sort((a, b) => b.playedAt.compareTo(a.playedAt));

    final neutralByGame = <String, int>{};
    for (final record in filteredRecords) {
      if (!record.outcomeRecorded) {
        neutralByGame[record.gameId] = (neutralByGame[record.gameId] ?? 0) + 1;
      }
    }

    final stats =
        [for (final game in games) _gameStat(game, neutralByGame[game.id] ?? 0)]
          ..sort((a, b) {
            final byPlays = b.plays.compareTo(a.plays);
            return byPlays != 0
                ? byPlays
                : a.game.title.toLowerCase().compareTo(
                    b.game.title.toLowerCase(),
                  );
          });

    var totalPlays = 0;
    var totalWins = 0;
    var totalLosses = 0;
    var neutral = 0;
    var gamesPlayed = 0;
    var ownedGames = 0;
    var outsideGames = 0;
    DateTime? lastPlayed;
    final categoriesByKey = <String, _CategoryAccumulator>{};

    for (final stat in stats) {
      totalPlays += stat.plays;
      totalWins += stat.wins;
      totalLosses += stat.losses;
      neutral += stat.neutralPlays;
      if (stat.plays > 0) gamesPlayed++;
      if (stat.game.isOwned) {
        ownedGames++;
      } else {
        outsideGames++;
      }
      final played = stat.game.lastPlayed;
      if (played != null &&
          (lastPlayed == null || played.isAfter(lastPlayed))) {
        lastPlayed = played;
      }
      if (stat.plays > 0) {
        final key = categoryKey(stat.game.category);
        final category = categoriesByKey.putIfAbsent(
          key,
          () => _CategoryAccumulator(
            key: key,
            label: canonicalCategory(stat.game.category),
          ),
        );
        category
          ..gamesCount += 1
          ..plays += stat.plays
          ..wins += stat.wins
          ..losses += stat.losses;
      }
    }

    for (final record in filteredRecords) {
      if (lastPlayed == null || record.playedAt.isAfter(lastPlayed)) {
        lastPlayed = record.playedAt;
      }
    }

    final categories =
        [for (final category in categoriesByKey.values) category.toStat()]
          ..sort((a, b) {
            final byPlays = b.plays.compareTo(a.plays);
            if (byPlays != 0) return byPlays;
            final byRate = b.winRate.compareTo(a.winRate);
            if (byRate != 0) return byRate;
            return a.label.toLowerCase().compareTo(b.label.toLowerCase());
          });

    final decidedPlays = totalWins + totalLosses;
    final winRate = decidedPlays == 0 ? 0.0 : (totalWins / decidedPlays) * 100;

    final playedStats = stats.where((stat) => stat.plays > 0).toList();
    final topGame = playedStats.isEmpty ? null : playedStats.first;

    RankingGameStat? bestWinRateGame;
    for (final stat in stats) {
      if (stat.decidedPlays < bestWinRateMinDecided) continue;
      if (bestWinRateGame == null ||
          stat.winRate > bestWinRateGame.winRate ||
          (stat.winRate == bestWinRateGame.winRate &&
              stat.wins > bestWinRateGame.wins) ||
          (stat.winRate == bestWinRateGame.winRate &&
              stat.wins == bestWinRateGame.wins &&
              stat.plays > bestWinRateGame.plays)) {
        bestWinRateGame = stat;
      }
    }
    final topCategory = categories.isEmpty ? null : categories.first;

    final activeDayKeys = <DateTime>{};
    var timedPlays = 0;
    var totalPlayTimeMs = 0;
    for (final record in filteredRecords) {
      activeDayKeys.add(_dayOf(record.playedAt));
      final duration = record.durationMs;
      if (duration != null && duration > 0) {
        timedPlays++;
        totalPlayTimeMs += duration;
      }
    }
    final averagePlayTimeMs = timedPlays == 0
        ? null
        : totalPlayTimeMs / timedPlays;

    final decidedRecords =
        filteredRecords.where((record) => record.outcomeRecorded).toList()
          ..sort((a, b) => a.playedAt.compareTo(b.playedAt));

    var bestWinStreak = 0;
    var winRun = 0;
    for (final record in decidedRecords) {
      if (record.won) {
        winRun++;
        if (winRun > bestWinStreak) bestWinStreak = winRun;
      } else {
        winRun = 0;
      }
    }

    int? currentStreak;
    bool? currentStreakWon;
    if (decidedRecords.isNotEmpty) {
      final streakWon = decidedRecords.last.won;
      var count = 0;
      for (var i = decidedRecords.length - 1; i >= 0; i--) {
        if (decidedRecords[i].won != streakWon) break;
        count++;
      }
      currentStreakWon = streakWon;
      currentStreak = count;
    }

    return RankingAnalytics._(
      gameStats: List.unmodifiable(stats),
      categories: List.unmodifiable(categories),
      records: List.unmodifiable(filteredRecords),
      computedAt: computedAt,
      totalPlays: totalPlays,
      totalWins: totalWins,
      totalLosses: totalLosses,
      neutralPlays: neutral,
      decidedPlays: decidedPlays,
      winRate: winRate,
      gamesTotal: stats.length,
      gamesPlayed: gamesPlayed,
      ownedGames: ownedGames,
      outsideCollectionGames: outsideGames,
      averagePlaysPerPlayedGame: gamesPlayed == 0
          ? 0
          : totalPlays / gamesPlayed,
      activeDays: activeDayKeys.length,
      timedPlays: timedPlays,
      totalPlayTimeMs: totalPlayTimeMs,
      averagePlayTimeMs: averagePlayTimeMs,
      currentStreak: currentStreak,
      currentStreakWon: currentStreakWon,
      bestWinStreak: bestWinStreak,
      lastPlayed: lastPlayed,
      topGame: topGame,
      bestWinRateGame: bestWinRateGame,
      topCategory: topCategory,
    );
  }

  static RankingGameStat _gameStat(Game game, int neutralPlays) {
    final plays = game.totalPlays < 0 ? 0 : game.totalPlays;
    final wins = game.wins < 0 ? 0 : game.wins;
    final losses = game.losses < 0 ? 0 : game.losses;
    final decided = wins + losses;
    return RankingGameStat(
      game: game,
      plays: plays,
      wins: wins,
      losses: losses,
      neutralPlays: neutralPlays,
      decidedPlays: decided,
      winRate: decided == 0 ? 0.0 : (wins / decided) * 100,
    );
  }

  /// Calendar days with activity, oldest first and including zero-play
  /// days, for a compact bar chart ending on [now] (default [computedAt]).
  List<RankingDayActivity> activityByDay({int days = 14, DateTime? now}) {
    if (days <= 0) return const [];
    final reference = now ?? computedAt;
    final endDay = _dayOf(reference);
    final startDay = DateTime(endDay.year, endDay.month, endDay.day - days + 1);
    final byDay = <DateTime, _DayAccumulator>{};

    for (final record in records) {
      final day = _dayOf(record.playedAt);
      if (day.isBefore(startDay) || day.isAfter(endDay)) continue;
      final activity = byDay.putIfAbsent(day, () => _DayAccumulator());
      activity.plays++;
      if (!record.outcomeRecorded) {
        activity.neutral++;
      } else if (record.won) {
        activity.wins++;
      } else {
        activity.losses++;
      }
    }

    return [
      for (var i = 0; i < days; i++)
        _dayActivity(
          DateTime(startDay.year, startDay.month, startDay.day + i),
          byDay,
        ),
    ];
  }

  static RankingDayActivity _dayActivity(
    DateTime day,
    Map<DateTime, _DayAccumulator> byDay,
  ) {
    final activity = byDay[day];
    return RankingDayActivity(
      day: day,
      plays: activity?.plays ?? 0,
      wins: activity?.wins ?? 0,
      losses: activity?.losses ?? 0,
      neutral: activity?.neutral ?? 0,
    );
  }

  /// Plays recorded in the calendar window ending on [now].
  int playsInLastDays(int days, {DateTime? now}) => activityByDay(
    days: days,
    now: now,
  ).fold(0, (sum, activity) => sum + activity.plays);

  static DateTime _dayOf(DateTime date) =>
      DateTime(date.year, date.month, date.day);
}

class _CategoryAccumulator {
  final String key;
  final String label;
  int gamesCount = 0;
  int plays = 0;
  int wins = 0;
  int losses = 0;

  _CategoryAccumulator({required this.key, required this.label});

  RankingCategoryStat toStat() {
    final decided = wins + losses;
    return RankingCategoryStat(
      label: label,
      key: key,
      gamesCount: gamesCount,
      plays: plays,
      wins: wins,
      losses: losses,
      decidedPlays: decided,
      winRate: decided == 0 ? 0.0 : (wins / decided) * 100,
    );
  }
}

class _DayAccumulator {
  int plays = 0;
  int wins = 0;
  int losses = 0;
  int neutral = 0;
}
