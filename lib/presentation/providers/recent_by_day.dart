import '../../data/models/models.dart';

/// One game played on one day, aggregating every play that day so a
/// marathon session stays a single card ("3 partidas, 2 vitórias")
/// instead of stretching the recently-played list.
class RecentGameDay {
  final Game game;

  /// Plays recorded that day; null for legacy games whose plays
  /// predate dated history (only [Game.lastPlayed] is known).
  final int? plays;
  final int wins;
  final DateTime lastPlayedAt;

  const RecentGameDay({
    required this.game,
    required this.plays,
    required this.wins,
    required this.lastPlayedAt,
  });
}

/// All games played on one calendar day, newest day first.
class RecentDayGroup {
  final DateTime day;
  final List<RecentGameDay> entries;

  const RecentDayGroup({required this.day, required this.entries});

  int get totalPlays => entries.fold(0, (sum, e) => sum + (e.plays ?? 0));
}

/// Groups dated [records] by calendar day, one entry per game per
/// day. Games with a [Game.lastPlayed] but no dated records (plays
/// from before schema v6) still appear once, on that day, without
/// an aggregate count. Days and entries come newest first.
List<RecentDayGroup> groupRecentByDay(
  List<Game> games,
  List<PlayRecord> records,
) {
  final byId = {for (final g in games) g.id: g};
  final days = <DateTime, Map<String, RecentGameDay>>{};
  final gamesWithRecords = <String>{};

  DateTime dayOf(DateTime t) => DateTime(t.year, t.month, t.day);

  for (final record in records) {
    final game = byId[record.gameId];
    if (game == null) continue;
    gamesWithRecords.add(game.id);
    final day = dayOf(record.playedAt);
    final entries = days.putIfAbsent(day, () => {});
    final existing = entries[game.id];
    entries[game.id] = RecentGameDay(
      game: game,
      plays: (existing?.plays ?? 0) + 1,
      wins: (existing?.wins ?? 0) + (record.won ? 1 : 0),
      lastPlayedAt:
          existing == null || record.playedAt.isAfter(existing.lastPlayedAt)
          ? record.playedAt
          : existing.lastPlayedAt,
    );
  }

  for (final game in games) {
    final last = game.lastPlayed;
    if (last == null || gamesWithRecords.contains(game.id)) continue;
    final day = dayOf(last);
    days.putIfAbsent(day, () => {})[game.id] = RecentGameDay(
      game: game,
      plays: null,
      wins: 0,
      lastPlayedAt: last,
    );
  }

  final sortedDays = days.keys.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final day in sortedDays)
      RecentDayGroup(
        day: day,
        entries: days[day]!.values.toList()
          ..sort((a, b) => b.lastPlayedAt.compareTo(a.lastPlayedAt)),
      ),
  ];
}
