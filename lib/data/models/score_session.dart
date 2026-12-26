import 'score_rule.dart';

enum ScoreMode { target, lowest, fixedRounds, elimination, free }

extension ScoreModeX on ScoreMode {
  String get value => switch (this) {
    ScoreMode.target => 'target',
    ScoreMode.lowest => 'lowest',
    ScoreMode.fixedRounds => 'fixed_rounds',
    ScoreMode.elimination => 'elimination',
    ScoreMode.free => 'free',
  };
  static ScoreMode parse(Object? v) => ScoreMode.values.firstWhere(
    (m) => m.value == v,
    orElse: () => ScoreMode.target,
  );
}

int? _int(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}');

class ScoreSession {
  final String id;
  final String? gameId;
  final String gameTitle;
  final ScoreMode mode;
  final int? targetScore;
  final int? totalRounds;
  final String tieBreak;
  final bool allowNegative;
  final ScoreRule scoringRule;
  final String status;
  final String? winnerPlayerId;
  final DateTime startedAt;
  final DateTime? finishedAt;
  final String? playRecordId;
  const ScoreSession({
    required this.id,
    this.gameId,
    required this.gameTitle,
    this.mode = ScoreMode.target,
    this.targetScore = 200,
    this.totalRounds,
    this.tieBreak = 'shared',
    this.allowNegative = true,
    this.scoringRule = ScoreRule.standard,
    this.status = 'active',
    this.winnerPlayerId,
    required this.startedAt,
    this.finishedAt,
    this.playRecordId,
  });
  Map<String, dynamic> toMap() => {
    'id': id,
    'game_id': gameId,
    'game_title': gameTitle,
    'mode': mode.value,
    'target_score': targetScore,
    'total_rounds': totalRounds,
    'tie_break': tieBreak,
    'allow_negative': allowNegative ? 1 : 0,
    'scoring_rule': scoringRule.value,
    'status': status,
    'winner_player_id': winnerPlayerId,
    'started_at': startedAt.millisecondsSinceEpoch,
    'finished_at': finishedAt?.millisecondsSinceEpoch,
    'play_record_id': playRecordId,
  };
  factory ScoreSession.fromMap(Map<String, dynamic> m) => ScoreSession(
    id: '${m['id'] ?? ''}',
    gameId: m['game_id']?.toString(),
    gameTitle: '${m['game_title'] ?? ''}',
    mode: ScoreModeX.parse(m['mode']),
    targetScore: _int(m['target_score']),
    totalRounds: _int(m['total_rounds']),
    tieBreak: '${m['tie_break'] ?? 'shared'}',
    allowNegative: (_int(m['allow_negative']) ?? 1) != 0,
    scoringRule: ScoreRuleX.parse(m['scoring_rule']),
    status: '${m['status'] ?? 'active'}',
    winnerPlayerId: m['winner_player_id']?.toString(),
    startedAt: DateTime.fromMillisecondsSinceEpoch(_int(m['started_at']) ?? 0),
    finishedAt: _int(m['finished_at']) == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(_int(m['finished_at'])!),
    playRecordId: m['play_record_id']?.toString(),
  );
  ScoreSession copyWith({
    String? gameId,
    ScoreRule? scoringRule,
    String? status,
    String? winnerPlayerId,
    DateTime? finishedAt,
    String? playRecordId,
  }) => ScoreSession(
    id: id,
    gameId: gameId ?? this.gameId,
    gameTitle: gameTitle,
    mode: mode,
    targetScore: targetScore,
    totalRounds: totalRounds,
    tieBreak: tieBreak,
    allowNegative: allowNegative,
    scoringRule: scoringRule ?? this.scoringRule,
    status: status ?? this.status,
    winnerPlayerId: winnerPlayerId ?? this.winnerPlayerId,
    startedAt: startedAt,
    finishedAt: finishedAt ?? this.finishedAt,
    playRecordId: playRecordId ?? this.playRecordId,
  );
}

class ScoreSessionPlayer {
  final String sessionId;
  final String playerId;
  final String playerName;
  final int seatOrder;
  final int? finalTotal;
  final int? placement;
  final int? eliminatedRound;
  const ScoreSessionPlayer({
    required this.sessionId,
    required this.playerId,
    required this.playerName,
    required this.seatOrder,
    this.finalTotal,
    this.placement,
    this.eliminatedRound,
  });
  Map<String, dynamic> toMap() => {
    'session_id': sessionId,
    'player_id': playerId,
    'player_name': playerName,
    'seat_order': seatOrder,
    'final_total': finalTotal,
    'placement': placement,
    'eliminated_round': eliminatedRound,
  };
  factory ScoreSessionPlayer.fromMap(Map<String, dynamic> m) =>
      ScoreSessionPlayer(
        sessionId: '${m['session_id'] ?? ''}',
        playerId: '${m['player_id'] ?? ''}',
        playerName: '${m['player_name'] ?? ''}',
        seatOrder: _int(m['seat_order']) ?? 0,
        finalTotal: _int(m['final_total']),
        placement: _int(m['placement']),
        eliminatedRound: _int(m['eliminated_round']),
      );
}

class ScoreRound {
  final String id;
  final String sessionId;
  final int roundNumber;
  final DateTime createdAt;
  final Map<String, int> entries;
  const ScoreRound({
    required this.id,
    required this.sessionId,
    required this.roundNumber,
    required this.createdAt,
    this.entries = const {},
  });
  Map<String, dynamic> toMap() => {
    'id': id,
    'session_id': sessionId,
    'round_number': roundNumber,
    'created_at': createdAt.millisecondsSinceEpoch,
  };
  factory ScoreRound.fromMap(
    Map<String, dynamic> m, {
    Map<String, int> entries = const {},
  }) => ScoreRound(
    id: '${m['id'] ?? ''}',
    sessionId: '${m['session_id'] ?? ''}',
    roundNumber: _int(m['round_number']) ?? 0,
    createdAt: DateTime.fromMillisecondsSinceEpoch(_int(m['created_at']) ?? 0),
    entries: entries,
  );
}

class ScoreSessionDetail {
  final ScoreSession session;
  final List<ScoreSessionPlayer> players;
  final List<ScoreRound> rounds;
  const ScoreSessionDetail({
    required this.session,
    required this.players,
    required this.rounds,
  });
}
