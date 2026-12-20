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

  const PlayRecord({
    required this.id,
    required this.gameId,
    required this.won,
    required this.playedAt,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'game_id': gameId,
    'won': won ? 1 : 0,
    'played_at': playedAt.millisecondsSinceEpoch,
  };

  factory PlayRecord.fromMap(Map<String, dynamic> map) => PlayRecord(
    id: map['id'] as String,
    gameId: map['game_id'] as String,
    won: (map['won'] as num? ?? 0) != 0,
    playedAt: DateTime.fromMillisecondsSinceEpoch(
      (map['played_at'] as num).toInt(),
    ),
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayRecord &&
          id == other.id &&
          gameId == other.gameId &&
          won == other.won &&
          playedAt == other.playedAt;

  @override
  int get hashCode => Object.hash(id, gameId, won, playedAt);

  @override
  String toString() => 'PlayRecord($id, game $gameId, won: $won, $playedAt)';
}
