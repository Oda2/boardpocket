import '../models/score_session.dart';
import 'score_rules.dart';

/// One competing unit on the board: a team/group when the session has
/// groups, or a single player competing individually.
class ScoreGroupEntry {
  final String key;
  final int? groupIndex;
  final List<ScoreSessionPlayer> players;
  final int total;

  const ScoreGroupEntry({
    required this.key,
    required this.groupIndex,
    required this.players,
    required this.total,
  });

  bool get isGroup => groupIndex != null;
}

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
      ScoreRules.of(
        d.session.scoringRule,
        customCategories: d.session.customCategories,
      ).lowerIsBetter ||
      d.session.mode == ScoreMode.lowest;

  static String groupKeyFor(ScoreSessionPlayer player) =>
      player.groupIndex == null
      ? 'player:${player.playerId}'
      : 'group:${player.groupIndex}';

  /// Whether any player belongs to a team/group.
  static bool usesGroups(ScoreSessionDetail d) =>
      d.players.any((player) => player.groupIndex != null);

  /// Competing units in table order: grouped players collapse into one
  /// entry whose total is the sum of its members (or the saved group
  /// snapshot for finished history without rounds), while ungrouped
  /// players stay individual entries.
  static List<ScoreGroupEntry> groupEntries(ScoreSessionDetail d) {
    final playerTotals = totals(d);
    final snapshotOnly = d.session.status == 'finished' && d.rounds.isEmpty;
    final ordered = [...d.players]
      ..sort((a, b) => a.seatOrder.compareTo(b.seatOrder));
    final builders = <String, _GroupBuilder>{};
    for (final player in ordered) {
      final key = groupKeyFor(player);
      final builder = builders.putIfAbsent(
        key,
        () => _GroupBuilder(key: key, groupIndex: player.groupIndex),
      );
      builder.players.add(player);
      if (snapshotOnly && player.groupIndex != null) {
        // The finish snapshot stores the team total on each member;
        // take it once instead of summing it per person.
        builder.total ??= player.finalTotal ?? 0;
      } else {
        builder.total =
            (builder.total ?? 0) + (playerTotals[player.playerId] ?? 0);
      }
    }
    final entries = [
      for (final builder in builders.values)
        ScoreGroupEntry(
          key: builder.key,
          groupIndex: builder.groupIndex,
          players: List.unmodifiable(builder.players),
          total: builder.total ?? 0,
        ),
    ];
    entries.sort((a, b) {
      final bySeat = a.players.first.seatOrder.compareTo(
        b.players.first.seatOrder,
      );
      return bySeat != 0
          ? bySeat
          : (a.groupIndex ?? 0).compareTo(b.groupIndex ?? 0);
    });
    return entries;
  }

  /// Competing units sorted best-first using the session's higher/lower
  /// wins rule. Ties preserve table order.
  static List<ScoreGroupEntry> groupStandings(ScoreSessionDetail d) {
    final entries = groupEntries(d);
    final lowest = _lowerIsBetter(d);
    entries.sort((a, b) {
      final byTotal = lowest
          ? a.total.compareTo(b.total)
          : b.total.compareTo(a.total);
      return byTotal != 0
          ? byTotal
          : a.players.first.seatOrder.compareTo(b.players.first.seatOrder);
    });
    return entries;
  }

  /// Placement per competing unit key (competition ranking 1,2,2,4).
  static Map<String, int> groupPlacements(ScoreSessionDetail d) {
    final ordered = groupStandings(d);
    final result = <String, int>{};
    for (var i = 0; i < ordered.length; i++) {
      final entry = ordered[i];
      if (i > 0 && entry.total == ordered[i - 1].total) {
        result[entry.key] = result[ordered[i - 1].key]!;
      } else {
        result[entry.key] = i + 1;
      }
    }
    return result;
  }

  /// Best competing total (group-aware) for banners/dialogs.
  static int topScore(ScoreSessionDetail d) {
    final entries = groupStandings(d);
    return entries.isEmpty ? 0 : entries.first.total;
  }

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
    final values = usesGroups(d)
        ? [for (final entry in groupEntries(d)) entry.total]
        : ScoreEngine.totals(d).values.toList();
    return switch (d.session.mode) {
      ScoreMode.target =>
        d.session.targetScore != null &&
            values.any((t) => t >= d.session.targetScore!),
      ScoreMode.fixedRounds =>
        d.session.totalRounds != null &&
            d.rounds.length >= d.session.totalRounds!,
      ScoreMode.lowest || ScoreMode.elimination =>
        d.session.targetScore != null &&
            values.any((t) => t >= d.session.targetScore!),
      ScoreMode.free => false,
    };
  }

  static List<String> winnerIds(ScoreSessionDetail d) {
    if (d.players.isEmpty) return const [];
    final lowest = _lowerIsBetter(d);
    if (usesGroups(d)) {
      final entries = groupEntries(d);
      final best = lowest
          ? entries.map((e) => e.total).reduce((a, b) => a < b ? a : b)
          : entries.map((e) => e.total).reduce((a, b) => a > b ? a : b);
      final winningKeys = {
        for (final entry in entries)
          if (entry.total == best) entry.key,
      };
      return [
        for (final player in d.players)
          if (winningKeys.contains(groupKeyFor(player))) player.playerId,
      ];
    }
    final totals = ScoreEngine.totals(d);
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
    final round = d.rounds[roundIndex];
    if (round.entries.isEmpty) return const [];
    final lowest = _lowerIsBetter(d);
    if (usesGroups(d)) {
      final entries = groupEntries(d);
      final scores = {
        for (final entry in entries)
          entry.key: entry.players.fold<int>(
            0,
            (sum, player) => sum + (round.entries[player.playerId] ?? 0),
          ),
      };
      final best = scores.values.reduce(
        (a, b) => lowest ? (a < b ? a : b) : (a > b ? a : b),
      );
      final winningKeys = {
        for (final entry in scores.entries)
          if (entry.value == best) entry.key,
      };
      return [
        for (final player in d.players)
          if (winningKeys.contains(groupKeyFor(player))) player.playerId,
      ];
    }
    final points = roundPoints(d, round);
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
    if (usesGroups(d)) {
      final groupPlacement = groupPlacements(d);
      return {
        for (final player in d.players)
          player.playerId: groupPlacement[groupKeyFor(player)] ?? 0,
      };
    }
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

class _GroupBuilder {
  final String key;
  final int? groupIndex;
  final List<ScoreSessionPlayer> players = [];
  int? total;

  _GroupBuilder({required this.key, required this.groupIndex});
}
