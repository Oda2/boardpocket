/// A running live-score share endpoint. [url] is the page guests
/// open in any browser on the same network: they follow the score
/// live and may suggest their own points for the current round,
/// which the host reviews in the app before anything counts.
class ScoreShareSession {
  final String url;
  final String token;

  const ScoreShareSession({required this.url, required this.token});
}

class ScoreShareException implements Exception {
  final String message;

  const ScoreShareException(this.message);

  @override
  String toString() => 'ScoreShareException: $message';
}

/// Avatar of one session player as served to guests. Exactly one of
/// [emoji], [imageBytes] (photo/icon held by the host, served from a
/// token-scoped route — never a filesystem path) or [remoteUrl]
/// (public icon URL) is set; all null means the initial letter.
class ScoreShareAvatar {
  final String? emoji;
  final List<int>? imageBytes;
  final String? imageContentType;
  final String? remoteUrl;

  const ScoreShareAvatar({
    this.emoji,
    this.imageBytes,
    this.imageContentType,
    this.remoteUrl,
  });

  bool get hasImage => imageBytes != null && imageBytes!.isNotEmpty;
}

/// Points a guest suggested for one player in the current round.
/// Suggestions never apply by themselves: the host approves (the
/// value pre-fills the round entry), edits or rejects each one.
class ScoreShareSuggestion {
  final String playerId;
  final String playerName;
  final int points;
  final int roundNumber;
  final DateTime receivedAt;

  const ScoreShareSuggestion({
    required this.playerId,
    required this.playerName,
    required this.points,
    required this.roundNumber,
    required this.receivedAt,
  });
}
