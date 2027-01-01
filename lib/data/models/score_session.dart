import 'dart:convert';

import 'score_rule.dart';

enum ScoreMode { target, lowest, fixedRounds, elimination, free }

/// How the match clock works (schema v18): no timer, total match
/// time only, or a per-turn countdown for the player to move.
enum MatchTimerMode { none, total, turn }

extension MatchTimerModeX on MatchTimerMode {
  String get value => name;
  static MatchTimerMode parse(Object? v, {bool trackTime = true}) {
    for (final mode in MatchTimerMode.values) {
      if (mode.value == v) return mode;
    }
    // Legacy rows only had track_time.
    return trackTime ? MatchTimerMode.total : MatchTimerMode.none;
  }
}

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

bool _flag(Object? v, {bool fallback = true}) {
  if (v == null) return fallback;
  if (v is bool) return v;
  return (_int(v) ?? (fallback ? 1 : 0)) != 0;
}

String? _nullableTrim(Object? v) {
  final text = v?.toString().trim();
  return text == null || text.isEmpty ? null : text;
}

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

  /// Whether the match counts its duration from start to finish.
  /// Defaults to true; older rows without the column also count.
  final bool trackTime;

  /// Clock mode chosen in the wizard (none/total/turn).
  final MatchTimerMode timerMode;

  /// Per-turn budget in seconds when [timerMode] is turn.
  final int? turnSeconds;

  /// Optional table judge name. A judge does not play or score; the
  /// match only keeps the name as a role marker at the table.
  final String? judgeName;

  /// Custom scoring items when [scoringRule] is [ScoreRule.custom].
  /// Persisted as JSON in `score_sessions.scoring_config`.
  final List<ScoreCategory> customCategories;

  /// How card-sum round entry is displayed (cards chooser, free text
  /// or both). Persisted alongside categories in `scoring_config`.
  final CardInputMode cardInputMode;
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
    this.trackTime = true,
    this.timerMode = MatchTimerMode.total,
    this.turnSeconds,
    this.judgeName,
    this.customCategories = const [],
    this.cardInputMode = CardInputMode.inputOnly,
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
    'track_time': trackTime ? 1 : 0,
    'timer_mode': timerMode.value,
    'turn_seconds': turnSeconds,
    'judge_name': judgeName,
    'scoring_config':
        customCategories.isEmpty && cardInputMode == CardInputMode.inputOnly
        ? null
        : jsonEncode({
            if (customCategories.isNotEmpty)
              'categories': [
                for (final category in customCategories) category.toMap(),
              ],
            if (cardInputMode != CardInputMode.inputOnly)
              'card_input_mode': cardInputMode.value,
          }),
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
    trackTime: _flag(m['track_time']),
    timerMode: MatchTimerModeX.parse(
      m['timer_mode'],
      trackTime: _flag(m['track_time']),
    ),
    turnSeconds: _int(m['turn_seconds']),
    judgeName: _nullableTrim(m['judge_name']),
    customCategories: _parseScoringCategories(m['scoring_config']),
    cardInputMode: _parseCardInputMode(m['scoring_config']),
    status: '${m['status'] ?? 'active'}',
    winnerPlayerId: m['winner_player_id']?.toString(),
    startedAt: DateTime.fromMillisecondsSinceEpoch(_int(m['started_at']) ?? 0),
    finishedAt: _int(m['finished_at']) == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(_int(m['finished_at'])!),
    playRecordId: m['play_record_id']?.toString(),
  );

  /// Final duration from start to finish when time tracking is on.
  /// Null for active matches, untracked matches or missing end time.
  Duration? get trackedDuration {
    if (!trackTime) return null;
    final end = finishedAt;
    if (end == null) return null;
    final diff = end.difference(startedAt);
    return diff.isNegative ? Duration.zero : diff;
  }

  ScoreSession copyWith({
    String? gameId,
    bool clearGameId = false,
    String? gameTitle,
    String? tieBreak,
    ScoreRule? scoringRule,
    bool? trackTime,
    MatchTimerMode? timerMode,
    int? turnSeconds,
    String? judgeName,
    bool clearJudge = false,
    List<ScoreCategory>? customCategories,
    CardInputMode? cardInputMode,
    String? status,
    String? winnerPlayerId,
    bool clearWinner = false,
    DateTime? startedAt,
    DateTime? finishedAt,
    bool clearFinishedAt = false,
    String? playRecordId,
  }) => ScoreSession(
    id: id,
    gameId: clearGameId ? null : (gameId ?? this.gameId),
    gameTitle: gameTitle ?? this.gameTitle,
    mode: mode,
    targetScore: targetScore,
    totalRounds: totalRounds,
    tieBreak: tieBreak ?? this.tieBreak,
    allowNegative: allowNegative,
    scoringRule: scoringRule ?? this.scoringRule,
    trackTime: trackTime ?? this.trackTime,
    timerMode: timerMode ?? this.timerMode,
    turnSeconds: turnSeconds ?? this.turnSeconds,
    judgeName: clearJudge ? null : (judgeName ?? this.judgeName),
    customCategories: customCategories ?? this.customCategories,
    cardInputMode: cardInputMode ?? this.cardInputMode,
    status: status ?? this.status,
    winnerPlayerId: clearWinner
        ? null
        : (winnerPlayerId ?? this.winnerPlayerId),
    startedAt: startedAt ?? this.startedAt,
    finishedAt: clearFinishedAt ? null : (finishedAt ?? this.finishedAt),
    playRecordId: playRecordId ?? this.playRecordId,
  );
}

List<ScoreCategory> _parseScoringCategories(Object? raw) {
  if (raw == null) return const [];
  Object? decoded = raw;
  if (raw is String) {
    if (raw.trim().isEmpty) return const [];
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      return const [];
    }
  }
  final list = decoded is Map ? decoded['categories'] : decoded;
  if (list is! List) return const [];
  final categories = <ScoreCategory>[];
  for (final entry in list) {
    if (entry is Map) {
      final category = ScoreCategory.fromMap(Map<String, dynamic>.from(entry));
      if (category.id.isNotEmpty) categories.add(category);
    }
  }
  return List.unmodifiable(categories);
}

class ScoreSessionPlayer {
  final String sessionId;
  final String playerId;
  final String playerName;
  final int seatOrder;
  final int? finalTotal;
  final int? placement;
  final int? eliminatedRound;

  /// Round at which the player withdrew (1-based, the next round they
  /// would have played). Null while still playing.
  final int? withdrawnRound;

  /// 1-based team/group number when the match is played in groups;
  /// null keeps the person competing individually.
  final int? groupIndex;

  /// Accumulated turn time (ms) and completed turns, for the
  /// average turn time in the result (schema v18).
  final int turnTotalMs;
  final int turnCount;
  const ScoreSessionPlayer({
    required this.sessionId,
    required this.playerId,
    required this.playerName,
    required this.seatOrder,
    this.finalTotal,
    this.placement,
    this.eliminatedRound,
    this.withdrawnRound,
    this.groupIndex,
    this.turnTotalMs = 0,
    this.turnCount = 0,
  });

  Duration? get averageTurn =>
      turnCount == 0 ? null : Duration(milliseconds: turnTotalMs ~/ turnCount);

  bool get hasWithdrawn => withdrawnRound != null;

  ScoreSessionPlayer copyWith({
    int? finalTotal,
    bool clearFinalTotal = false,
    int? placement,
    bool clearPlacement = false,
    int? eliminatedRound,
    bool clearEliminatedRound = false,
    int? withdrawnRound,
    bool clearWithdrawn = false,
    int? groupIndex,
    bool clearGroupIndex = false,
    int? turnTotalMs,
    int? turnCount,
  }) => ScoreSessionPlayer(
    sessionId: sessionId,
    playerId: playerId,
    playerName: playerName,
    seatOrder: seatOrder,
    finalTotal: clearFinalTotal ? null : (finalTotal ?? this.finalTotal),
    placement: clearPlacement ? null : (placement ?? this.placement),
    eliminatedRound: clearEliminatedRound
        ? null
        : (eliminatedRound ?? this.eliminatedRound),
    withdrawnRound: clearWithdrawn
        ? null
        : (withdrawnRound ?? this.withdrawnRound),
    groupIndex: clearGroupIndex ? null : (groupIndex ?? this.groupIndex),
    turnTotalMs: turnTotalMs ?? this.turnTotalMs,
    turnCount: turnCount ?? this.turnCount,
  );
  Map<String, dynamic> toMap() => {
    'session_id': sessionId,
    'player_id': playerId,
    'player_name': playerName,
    'seat_order': seatOrder,
    'final_total': finalTotal,
    'placement': placement,
    'eliminated_round': eliminatedRound,
    'withdrawn_round': withdrawnRound,
    'group_index': groupIndex,
    'turn_total_ms': turnTotalMs,
    'turn_count': turnCount,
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
        withdrawnRound: _int(m['withdrawn_round']),
        groupIndex: _int(m['group_index']),
        turnTotalMs: _int(m['turn_total_ms']) ?? 0,
        turnCount: _int(m['turn_count']) ?? 0,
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

/// One recorded correction to a match: what changed, before -> after
/// and when. Append-only; editing never erases the original history.
class ScoreAuditEntry {
  final String id;
  final String sessionId;
  final DateTime changedAt;

  /// Stable field key: game, date, player, player_added,
  /// player_removed or points.
  final String field;
  final String before;
  final String after;
  const ScoreAuditEntry({
    required this.id,
    required this.sessionId,
    required this.changedAt,
    required this.field,
    required this.before,
    required this.after,
  });
  Map<String, dynamic> toMap() => {
    'id': id,
    'session_id': sessionId,
    'changed_at': changedAt.millisecondsSinceEpoch,
    'field': field,
    'before_value': before,
    'after_value': after,
  };
  factory ScoreAuditEntry.fromMap(Map<String, dynamic> m) => ScoreAuditEntry(
    id: '${m['id'] ?? ''}',
    sessionId: '${m['session_id'] ?? ''}',
    changedAt: DateTime.fromMillisecondsSinceEpoch(_int(m['changed_at']) ?? 0),
    field: '${m['field'] ?? ''}',
    before: '${m['before_value'] ?? ''}',
    after: '${m['after_value'] ?? ''}',
  );
}

class ScoreSessionDetail {
  final ScoreSession session;
  final List<ScoreSessionPlayer> players;
  final List<ScoreRound> rounds;

  /// Corrections recorded for this match, oldest first.
  final List<ScoreAuditEntry> audit;
  const ScoreSessionDetail({
    required this.session,
    required this.players,
    required this.rounds,
    this.audit = const [],
  });
}

CardInputMode _parseCardInputMode(Object? raw) {
  if (raw == null) return CardInputMode.inputOnly;
  if (raw is Map) {
    return CardInputModeX.parse(
      raw['card_input_mode'] ?? raw['input_mode'] ?? raw['entrada'],
    );
  }
  if (raw is String && raw.trim().isNotEmpty) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return CardInputModeX.parse(
          decoded['card_input_mode'] ??
              decoded['input_mode'] ??
              decoded['entrada'],
        );
      }
    } catch (_) {
      // Plain category list JSON or legacy data.
    }
  }
  return CardInputMode.inputOnly;
}
