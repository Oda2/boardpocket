/// One recorded play of a game: when it happened and whether it was
/// a win. Stored in the `play_records` table (schema v6) so the
/// detail screen can show a dated history and a mistaken tap can be
/// removed without touching the other plays. Counters on [Game]
/// (totalPlays/wins/losses/winRate/lastPlayed) stay as the summary.
class PlayRecord {
  final String id;
  final String gameId;
  final bool won;
  final DateTime playedAt;

  /// Timed session length, when the play came from the stopwatch.
  /// Null for manual win/loss taps and pre-v7 records.
  final int? durationMs;

  /// False for tracked plays whose win/loss is unknown (e.g. a score
  /// match with no owner player). They still count as plays but do
  /// not affect wins/losses or win rate.
  final bool outcomeRecorded;

  const PlayRecord({
    required this.id,
    required this.gameId,
    required this.won,
    required this.playedAt,
    this.durationMs,
    this.outcomeRecorded = true,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'game_id': gameId,
    'won': won ? 1 : 0,
    'played_at': playedAt.millisecondsSinceEpoch,
    'duration_ms': durationMs,
    'outcome_recorded': outcomeRecorded ? 1 : 0,
  };

  /// P1-01: tolerant like [Game.fromMap] — a legacy/mistyped row
  /// degrades to defaults instead of breaking the whole history.
  factory PlayRecord.fromMap(Map<String, dynamic> map) => PlayRecord(
    id: map['id']?.toString() ?? '',
    gameId: map['game_id']?.toString() ?? '',
    won: map['won'] == true || (map['won'] is num && map['won'] != 0),
    playedAt: DateTime.fromMillisecondsSinceEpoch(
      (map['played_at'] as num?)?.toInt() ??
          int.tryParse('${map['played_at']}') ??
          0,
    ),
    durationMs: (map['duration_ms'] as num?)?.toInt(),
    outcomeRecorded: map['outcome_recorded'] == null
        ? true
        : (map['outcome_recorded'] is bool
              ? map['outcome_recorded'] as bool
              : (map['outcome_recorded'] as num?)?.toInt() != 0),
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayRecord &&
          id == other.id &&
          gameId == other.gameId &&
          won == other.won &&
          playedAt == other.playedAt &&
          durationMs == other.durationMs &&
          outcomeRecorded == other.outcomeRecorded;

  @override
  int get hashCode =>
      Object.hash(id, gameId, won, playedAt, durationMs, outcomeRecorded);

  @override
  String toString() => 'PlayRecord($id, game $gameId, won: $won, $playedAt)';
}
