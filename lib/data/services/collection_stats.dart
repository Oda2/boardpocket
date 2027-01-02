import '../models/game.dart';
import '../models/score_session.dart';

/// One game in the cost-per-play ranking.
class CostPerPlay {
  final Game game;
  final int costCents;
  const CostPerPlay(this.game, this.costCents);
}

/// One dusty shelf game: never played, or not played for a while.
class StaleGame {
  final Game game;

  /// Days since the last play; null = never played.
  final int? daysSincePlay;
  const StaleGame(this.game, this.daysSincePlay);
}

/// Head-to-head between two people across finished matches.
class Rivalry {
  final String playerA;
  final String playerB;
  final int winsA;
  final int winsB;
  final int matches;
  const Rivalry({
    required this.playerA,
    required this.playerB,
    required this.winsA,
    required this.winsB,
    required this.matches,
  });
}

/// Collection statistics that matter at the table, derived only
/// from local data (games + finished score sessions).
class CollectionStats {
  final int shelfGames;
  final int totalPlays;
  final int playedGames;
  final int neverPlayed;
  final double? averageComplexity;
  final int investedCents;
  final int hIndex;
  final List<CostPerPlay> costPerPlay;
  final List<StaleGame> staleGames;
  final List<Rivalry> rivalries;

  const CollectionStats({
    required this.shelfGames,
    required this.totalPlays,
    required this.playedGames,
    required this.neverPlayed,
    required this.averageComplexity,
    required this.investedCents,
    required this.hIndex,
    required this.costPerPlay,
    required this.staleGames,
    required this.rivalries,
  });
}

/// [staleDays]: a shelf game counts as dusty when its last play is
/// older than this (or it was never played).
CollectionStats computeCollectionStats({
  required List<Game> games,
  required List<ScoreSessionDetail> finishedMatches,
  required DateTime now,
  int staleDays = 180,
}) {
  final shelf = games.where((g) => g.isOwned && !g.isFormer).toList();
  final totalPlays = shelf.fold(0, (sum, g) => sum + g.totalPlays);
  final played = shelf.where((g) => g.totalPlays > 0).length;
  final complexities = [
    for (final g in shelf)
      if (g.complexity != null) g.complexity!,
  ];
  final invested = shelf.fold(0, (sum, g) => sum + (g.purchasePriceCents ?? 0));

  // H-index: largest h with at least h games played h+ times.
  final playsDesc = shelf.map((g) => g.totalPlays).toList()
    ..sort((a, b) => b.compareTo(a));
  var hIndex = 0;
  for (var i = 0; i < playsDesc.length; i++) {
    if (playsDesc[i] >= i + 1) {
      hIndex = i + 1;
    } else {
      break;
    }
  }

  final costPerPlay = [
    for (final g in shelf)
      if (g.purchasePriceCents != null &&
          g.purchasePriceCents! > 0 &&
          g.totalPlays > 0)
        CostPerPlay(g, (g.purchasePriceCents! / g.totalPlays).round()),
  ]..sort((a, b) => a.costCents.compareTo(b.costCents));

  final stale = <StaleGame>[];
  for (final g in shelf) {
    if (g.lastPlayed == null) {
      stale.add(StaleGame(g, null));
    } else {
      final days = now.difference(g.lastPlayed!).inDays;
      if (days >= staleDays) stale.add(StaleGame(g, days));
    }
  }
  stale.sort((a, b) {
    // Never played first (oldest acquisition first), then longest
    // without a play.
    if (a.daysSincePlay == null && b.daysSincePlay == null) {
      final aDate = a.game.acquiredAt ?? a.game.createdAt;
      final bDate = b.game.acquiredAt ?? b.game.createdAt;
      return aDate.compareTo(bDate);
    }
    if (a.daysSincePlay == null) return -1;
    if (b.daysSincePlay == null) return 1;
    return b.daysSincePlay!.compareTo(a.daysSincePlay!);
  });

  // Rivalries: every pair that shared a finished table, wins from
  // the session winner / first placement.
  final pairs = <String, _PairAcc>{};
  for (final match in finishedMatches) {
    final players = match.players;
    if (players.length < 2) continue;
    final winnerId =
        match.session.winnerPlayerId ??
        (players.where((p) => p.placement == 1).length == 1
            ? players.firstWhere((p) => p.placement == 1).playerId
            : null);
    for (var i = 0; i < players.length; i++) {
      for (var j = i + 1; j < players.length; j++) {
        final a = players[i];
        final b = players[j];
        if (a.playerId == b.playerId) continue;
        final ordered = a.playerId.compareTo(b.playerId) < 0 ? (a, b) : (b, a);
        final key = '${ordered.$1.playerId}|${ordered.$2.playerId}';
        final acc = pairs.putIfAbsent(
          key,
          () => _PairAcc(ordered.$1.playerName, ordered.$2.playerName),
        );
        acc.matches++;
        if (winnerId == ordered.$1.playerId) acc.winsA++;
        if (winnerId == ordered.$2.playerId) acc.winsB++;
      }
    }
  }
  final rivalries = [
    for (final acc in pairs.values)
      if (acc.matches >= 2)
        Rivalry(
          playerA: acc.nameA,
          playerB: acc.nameB,
          winsA: acc.winsA,
          winsB: acc.winsB,
          matches: acc.matches,
        ),
  ]..sort((a, b) => b.matches.compareTo(a.matches));

  return CollectionStats(
    shelfGames: shelf.length,
    totalPlays: totalPlays,
    playedGames: played,
    neverPlayed: shelf.length - played,
    averageComplexity: complexities.isEmpty
        ? null
        : complexities.reduce((a, b) => a + b) / complexities.length,
    investedCents: invested,
    hIndex: hIndex,
    costPerPlay: costPerPlay,
    staleGames: stale,
    rivalries: rivalries,
  );
}

class _PairAcc {
  final String nameA;
  final String nameB;
  int winsA = 0;
  int winsB = 0;
  int matches = 0;
  _PairAcc(this.nameA, this.nameB);
}
