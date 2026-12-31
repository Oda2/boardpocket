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

  /// A group stays active while at least one member has not withdrawn.
  bool get active => players.any((player) => player.withdrawnRound == null);
}

/// Pure score rules: totals are always derived from round entries.
class ScoreEngine {
  static bool isWithdrawn(ScoreSessionPlayer player) =>
      player.withdrawnRound != null;

  static List<ScoreSessionPlayer> activePlayers(ScoreSessionDetail d) => [
    for (final player in d.players)
      if (!isWithdrawn(player)) player,
  ];

  static bool isActiveInRound(ScoreSessionPlayer player, int roundNumber) =>
      player.withdrawnRound == null || roundNumber < player.withdrawnRound!;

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
      if (a.active != b.active) return a.active ? -1 : 1;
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
  /// Withdrawn-only groups are not placed. When a finished match stores
  /// an explicit tie-break winner, that unit takes 1st and the other
  /// tied leaders move to 2nd.
  static Map<String, int> groupPlacements(ScoreSessionDetail d) {
    final ordered = groupStandings(d).where((entry) => entry.active).toList();
    final result = <String, int>{};
    for (var i = 0; i < ordered.length; i++) {
      final entry = ordered[i];
      if (i > 0 && entry.total == ordered[i - 1].total) {
        result[entry.key] = result[ordered[i - 1].key]!;
      } else {
        result[entry.key] = i + 1;
      }
    }
    final winnerId = _explicitTieBreakWinner(d);
    if (winnerId != null && result.isNotEmpty) {
      for (final winner in d.players) {
        if (winner.playerId != winnerId) continue;
        final winnerKey = groupKeyFor(winner);
        if (result[winnerKey] == 1) {
          for (final key in result.keys.toList()) {
            if (key != winnerKey && result[key] == 1) result[key] = 2;
          }
        }
        break;
      }
    }
    return result;
  }

  /// Best competing total (group-aware) for banners/dialogs.
  static int topScore(ScoreSessionDetail d) {
    final entries = groupStandings(d);
    if (entries.isEmpty) return 0;
    final active = entries.where((entry) => entry.active);
    return active.isEmpty ? 0 : active.first.total;
  }

  static List<ScoreSessionPlayer> standings(ScoreSessionDetail d) {
    final totals = ScoreEngine.totals(d);
    final players = [...d.players];
    final lowest = _lowerIsBetter(d);
    players.sort((a, b) {
      final aWithdrawn = isWithdrawn(a);
      final bWithdrawn = isWithdrawn(b);
      if (aWithdrawn != bWithdrawn) return aWithdrawn ? 1 : -1;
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
        ? [
            for (final entry in groupEntries(d))
              if (entry.active) entry.total,
          ]
        : [
            for (final player in activePlayers(d))
              totals(d)[player.playerId] ?? 0,
          ];
    if (values.isEmpty) return false;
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
    final winners = _winnerIdsByScore(d);
    final explicit = _explicitTieBreakWinner(d);
    if (explicit != null) return [explicit];
    return winners;
  }

  static List<String> _winnerIdsByScore(ScoreSessionDetail d) {
    final active = activePlayers(d);
    if (active.isEmpty) return const [];
    final lowest = _lowerIsBetter(d);
    if (usesGroups(d)) {
      final entries = groupEntries(d).where((entry) => entry.active).toList();
      if (entries.isEmpty) return const [];
      final best = lowest
          ? entries.map((e) => e.total).reduce((a, b) => a < b ? a : b)
          : entries.map((e) => e.total).reduce((a, b) => a > b ? a : b);
      final winningKeys = {
        for (final entry in entries)
          if (entry.total == best) entry.key,
      };
      return [
        for (final player in active)
          if (winningKeys.contains(groupKeyFor(player))) player.playerId,
      ];
    }
    final totals = ScoreEngine.totals(d);
    final activeTotals = {
      for (final player in active)
        player.playerId: totals[player.playerId] ?? 0,
    };
    final best = lowest
        ? activeTotals.values.reduce((a, b) => a < b ? a : b)
        : activeTotals.values.reduce((a, b) => a > b ? a : b);
    return [
      for (final entry in activeTotals.entries)
        if (entry.value == best) entry.key,
    ];
  }

  /// Tied leaders (more than one competing unit at the best score).
  /// Returns the player ids belonging to those tied units, or empty
  /// when there is a single leader. Used by the tie-break dialog.
  static List<String> tiedLeaderPlayerIds(ScoreSessionDetail d) {
    if (!usesGroups(d)) {
      final winners = _winnerIdsByScore(d);
      return winners.length > 1 ? winners : const [];
    }
    final entries = groupEntries(d).where((entry) => entry.active).toList();
    if (entries.isEmpty) return const [];
    final lowest = _lowerIsBetter(d);
    final entriesByTotal = [...entries]
      ..sort(
        (a, b) =>
            lowest ? a.total.compareTo(b.total) : b.total.compareTo(a.total),
      );
    final best = entriesByTotal.first.total;
    final tied = entries.where((entry) => entry.total == best).toList();
    if (tied.length <= 1) return const [];
    final keys = {for (final entry in tied) entry.key};
    return [
      for (final player in activePlayers(d))
        if (keys.contains(groupKeyFor(player))) player.playerId,
    ];
  }

  /// A finished match may store an explicit winner chosen to break a
  /// tie (random draw). Only honor it while it is still one of the
  /// best-scoring units, so edited rounds always recompute cleanly.
  static String? _explicitTieBreakWinner(ScoreSessionDetail d) {
    final winnerId = d.session.winnerPlayerId;
    if (d.session.status != 'finished' || winnerId == null) return null;
    return _winnerIdsByScore(d).contains(winnerId) ? winnerId : null;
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
  /// Players who had already withdrawn by that round do not compete.
  static List<String> roundBestIds(ScoreSessionDetail d, int roundIndex) {
    if (roundIndex < 0 || roundIndex >= d.rounds.length) return const [];
    final round = d.rounds[roundIndex];
    if (round.entries.isEmpty) return const [];
    final lowest = _lowerIsBetter(d);
    if (usesGroups(d)) {
      final activeIds = {
        for (final player in d.players)
          if (isActiveInRound(player, round.roundNumber)) player.playerId,
      };
      final entries = groupEntries(d).where(
        (entry) => entry.players.any((p) => activeIds.contains(p.playerId)),
      );
      if (entries.isEmpty) return const [];
      final scores = {
        for (final entry in entries)
          entry.key: entry.players.fold<int>(
            0,
            (sum, player) =>
                sum +
                (activeIds.contains(player.playerId)
                    ? (round.entries[player.playerId] ?? 0)
                    : 0),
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
          if (activeIds.contains(player.playerId) &&
              winningKeys.contains(groupKeyFor(player)))
            player.playerId,
      ];
    }
    final points = {
      for (final entry in round.entries.entries)
        if (d.players.any(
          (player) =>
              player.playerId == entry.key &&
              isActiveInRound(player, round.roundNumber),
        ))
          entry.key: entry.value,
    };
    if (points.isEmpty) return const [];
    final best = points.values.reduce(
      (a, b) => lowest ? (a < b ? a : b) : (a > b ? a : b),
    );
    return [
      for (final entry in points.entries)
        if (entry.value == best) entry.key,
    ];
  }

  /// Competition placements: 1, 2, 2, 4. Withdrawn players (and
  /// groups whose members all withdrew) receive no placement. When a
  /// finished match stores an explicit tie-break winner, that player
  /// takes 1st and the other tied leaders move to 2nd.
  static Map<String, int> placements(ScoreSessionDetail d) {
    if (usesGroups(d)) {
      final groupPlacement = groupPlacements(d);
      return {
        for (final player in d.players)
          if (!isWithdrawn(player))
            player.playerId: groupPlacement[groupKeyFor(player)] ?? 0,
      };
    }
    final totals = ScoreEngine.totals(d);
    final ordered = standings(d)
        .where((player) => !isWithdrawn(player))
        .toList();
    final result = <String, int>{};
    for (var i = 0; i < ordered.length; i++) {
      final id = ordered[i].playerId;
      if (i > 0 && totals[id] == totals[ordered[i - 1].playerId]) {
        result[id] = result[ordered[i - 1].playerId]!;
      } else {
        result[id] = i + 1;
      }
    }
    final winnerId = _explicitTieBreakWinner(d);
    if (winnerId != null && result[winnerId] == 1) {
      for (final id in result.keys.toList()) {
        if (id != winnerId && result[id] == 1) result[id] = 2;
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
