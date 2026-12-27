import '../models/score_session.dart';
import 'score_engine.dart';
import 'score_rules.dart';

/// Builds the read-only snapshot served to guests watching a live
/// score. Pure data (maps/lists) so it can be unit tested and JSON
/// encoded by both the native server and future transports.
Map<String, Object?> buildScoreShareState(
  ScoreSessionDetail detail,
  Map<String, String> labels,
) {
  final totals = ScoreEngine.totals(detail);
  final standings = ScoreEngine.standings(detail);
  final placements = ScoreEngine.placements(detail);
  final usesGroups = ScoreEngine.usesGroups(detail);
  final groupStandings = usesGroups
      ? ScoreEngine.groupStandings(detail)
      : const <ScoreGroupEntry>[];
  final groupPlacements = usesGroups
      ? ScoreEngine.groupPlacements(detail)
      : const <String, int>{};
  final finished = detail.session.status == 'finished';
  final winners = finished ? ScoreEngine.winnerIds(detail).toSet() : <String>{};
  final lastRound = detail.rounds.isEmpty ? null : detail.rounds.last;
  final lowerIsBetter =
      ScoreRules.of(
        detail.session.scoringRule,
        customCategories: detail.session.customCategories,
      ).lowerIsBetter ||
      detail.session.mode == ScoreMode.lowest;
  final target = detail.session.mode == ScoreMode.free || finished
      ? null
      : detail.session.targetScore;
  final statusActive = detail.session.status == 'active';
  return {
    'title': detail.session.gameTitle,
    'finished': finished,
    'roundNumber': detail.rounds.length + (finished ? 0 : 1),
    'roundsPlayed': detail.rounds.length,
    'target': target,
    'lowerIsBetter': lowerIsBetter,
    'targetReached':
        statusActive &&
        detail.rounds.isNotEmpty &&
        ScoreEngine.isFinished(detail),
    'players': usesGroups
        ? [
            for (final entry in groupStandings)
              {
                'id': entry.key,
                'name': entry.groupIndex == null
                    ? entry.players.single.playerName
                    : '${labels['group'] ?? 'Group'} ${entry.groupIndex} · '
                          '${entry.players.map((p) => p.playerName).join(', ')}',
                'total': entry.total,
                'placement': groupPlacements[entry.key] ?? 0,
                'lastRound': lastRound == null
                    ? null
                    : entry.players.fold<int>(
                        0,
                        (sum, player) =>
                            sum + (lastRound.entries[player.playerId] ?? 0),
                      ),
                'winner': winners.any(
                  (id) => entry.players.any((p) => p.playerId == id),
                ),
              },
          ]
        : [
            for (final player in standings)
              {
                'id': player.playerId,
                'name': player.playerName,
                'total': totals[player.playerId] ?? 0,
                'placement': placements[player.playerId] ?? 0,
                'lastRound': lastRound?.entries[player.playerId],
                'winner': winners.contains(player.playerId),
              },
          ],
    'rounds': [
      for (final round in detail.rounds)
        {
          'round': round.roundNumber,
          'entries': [
            for (final player in detail.players)
              {
                'name': player.playerName,
                'points': round.entries[player.playerId] ?? 0,
              },
          ],
        },
    ],
    'labels': labels,
  };
}
