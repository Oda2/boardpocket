import '../models/score_rule.dart';
import '../models/score_session.dart';
import 'score_engine.dart';
import 'score_rules.dart';
import 'score_share_server_types.dart';

/// Line/avatar colors by seat order, mirroring the in-app evolution
/// chart palette (game-box terracotta, sage, mustard, wine, ...).
/// Colors follow the seat so a player's line keeps its identity even
/// as the standings reorder during the match.
const List<String> scoreSharePalette = [
  '#c05a2e',
  '#5b7f5e',
  '#b8860b',
  '#7b3b4f',
  '#2f5d62',
  '#6a4c93',
  '#2d7d9a',
  '#a63d40',
];

String scoreShareColor(int seatIndex) =>
    scoreSharePalette[seatIndex % scoreSharePalette.length];

/// Builds the snapshot served to guests watching a live score: pure
/// data (maps/lists) so it can be unit tested and JSON encoded by
/// both the native server and future transports. [avatars] carries
/// each player's photo/emoji/icon; only the emoji, a has-image flag
/// and a public remote URL reach the snapshot — photo bytes stay on
/// the host behind the token-scoped avatar route, and filesystem
/// paths are never exposed.
Map<String, Object?> buildScoreShareState(
  ScoreSessionDetail detail,
  Map<String, String> labels, {
  Map<String, ScoreShareAvatar> avatars = const {},
  int revision = 0,
}) {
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

  final seatIndex = {
    for (var i = 0; i < detail.players.length; i++)
      detail.players[i].playerId: i,
  };

  Map<String, Object?> avatarFields(String playerId) {
    final avatar = avatars[playerId];
    return {
      'avatarEmoji': avatar?.emoji,
      'avatarImage': avatar?.hasImage ?? false,
      'avatarUrl': avatar?.remoteUrl,
    };
  }

  Map<String, Object?> member(ScoreSessionPlayer player) => {
    'id': player.playerId,
    'name': player.playerName,
    'color': scoreShareColor(seatIndex[player.playerId] ?? 0),
    ...avatarFields(player.playerId),
  };

  // Cumulative evolution series, same data the in-app chart draws:
  // one line per player, or per group (members summed) when the
  // match is played in groups so the chart matches the standings.
  final cumulative = ScoreEngine.cumulativeSeries(detail);
  final chartSeries = usesGroups
      ? [
          for (var g = 0; g < groupStandings.length; g++)
            {
              'id': groupStandings[g].key,
              'name': groupStandings[g].groupIndex == null
                  ? groupStandings[g].players.single.playerName
                  : '${labels['group'] ?? 'Group'} '
                        '${groupStandings[g].groupIndex}',
              'color': scoreShareColor(g),
              'points': [
                for (var r = 0; r < detail.rounds.length; r++)
                  groupStandings[g].players.fold<int>(
                    0,
                    (sum, player) =>
                        sum + (cumulative[player.playerId]?[r] ?? 0),
                  ),
              ],
            },
        ]
      : [
          for (final player in detail.players)
            {
              'id': player.playerId,
              'name': player.playerName,
              'color': scoreShareColor(seatIndex[player.playerId] ?? 0),
              ...avatarFields(player.playerId),
              'points': cumulative[player.playerId] ?? const <int>[],
            },
        ];

  return {
    'revision': revision,
    // Full session + roster so a guest with the app can rebuild the
    // native match (standings, chart, analysis, save-a-copy). The
    // HTML page simply ignores these keys.
    'session': {
      'id': detail.session.id,
      'gameTitle': detail.session.gameTitle,
      'mode': detail.session.mode.value,
      'targetScore': detail.session.targetScore,
      'totalRounds': detail.session.totalRounds,
      'tieBreak': detail.session.tieBreak,
      'allowNegative': detail.session.allowNegative,
      'scoringRule': detail.session.scoringRule.value,
      'judgeName': detail.session.judgeName,
      'timeTracking': detail.session.trackTime,
      'customCategories': [
        for (final c in detail.session.customCategories) c.toMap(),
      ],
      'cardInputMode': detail.session.cardInputMode.value,
      'status': detail.session.status,
      'startedAt': detail.session.startedAt.millisecondsSinceEpoch,
      'finishedAt': detail.session.finishedAt?.millisecondsSinceEpoch,
    },
    'roster': [
      for (final player in detail.players)
        {
          'id': player.playerId,
          'name': player.playerName,
          'seatOrder': player.seatOrder,
          'groupIndex': player.groupIndex,
          'withdrawnRound': player.withdrawnRound,
          'color': scoreShareColor(seatIndex[player.playerId] ?? 0),
          ...avatarFields(player.playerId),
        },
    ],
    'title': detail.session.gameTitle,
    'judgeName': detail.session.judgeName,
    'timeTracking': detail.session.trackTime,
    'finished': finished,
    'roundNumber': detail.rounds.length + (finished ? 0 : 1),
    'roundsPlayed': detail.rounds.length,
    'target': target,
    'lowerIsBetter': lowerIsBetter,
    'targetReached':
        statusActive &&
        detail.rounds.isNotEmpty &&
        ScoreEngine.isFinished(detail),
    // Guests may suggest their points only while the match runs;
    // the host reviews every suggestion in the app.
    'suggestionsEnabled': statusActive && !finished,
    'players': usesGroups
        ? [
            for (var g = 0; g < groupStandings.length; g++)
              {
                'id': groupStandings[g].key,
                'name': groupStandings[g].groupIndex == null
                    ? groupStandings[g].players.single.playerName
                    : '${labels['group'] ?? 'Group'} '
                          '${groupStandings[g].groupIndex} · '
                          '${groupStandings[g].players.map((p) => p.playerName).join(', ')}',
                'color': scoreShareColor(g),
                'members': [
                  for (final player in groupStandings[g].players)
                    member(player),
                ],
                'total': groupStandings[g].total,
                'placement': groupPlacements[groupStandings[g].key] ?? 0,
                'lastRound': lastRound == null
                    ? null
                    : groupStandings[g].players.fold<int>(
                        0,
                        (sum, player) =>
                            sum + (lastRound.entries[player.playerId] ?? 0),
                      ),
                'winner': winners.any(
                  (id) =>
                      groupStandings[g].players.any((p) => p.playerId == id),
                ),
                'withdrawn': !groupStandings[g].active,
              },
          ]
        : [
            for (final player in standings)
              {
                'id': player.playerId,
                'name': player.playerName,
                'color': scoreShareColor(seatIndex[player.playerId] ?? 0),
                ...avatarFields(player.playerId),
                'members': [member(player)],
                'total': totals[player.playerId] ?? 0,
                'placement': placements[player.playerId] ?? 0,
                'lastRound': lastRound?.entries[player.playerId],
                'winner': winners.contains(player.playerId),
                'withdrawn': player.withdrawnRound != null,
              },
          ],
    'chart': {'series': chartSeries},
    'rounds': [
      for (final round in detail.rounds)
        {
          'round': round.roundNumber,
          'entries': [
            for (final player in detail.players)
              {
                'id': player.playerId,
                'name': player.playerName,
                'color': scoreShareColor(seatIndex[player.playerId] ?? 0),
                ...avatarFields(player.playerId),
                'points': round.entries[player.playerId] ?? 0,
              },
          ],
        },
    ],
    'labels': labels,
  };
}
