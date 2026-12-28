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

/// What a guest who joined with the app may do. The host promotes,
/// demotes or revokes at any time; no role — not even editor — may
/// finish, abandon or undo the match. Only the host decides the end.
enum ScoreGuestRole { viewer, suggester, editor }

extension ScoreGuestRoleX on ScoreGuestRole {
  String get value => name;
  static ScoreGuestRole parse(Object? v) => ScoreGuestRole.values.firstWhere(
    (r) => r.name == v,
    orElse: () => ScoreGuestRole.suggester,
  );
}

/// One device that joined the shared match from the app. [id] is
/// what the host sees/manages; the guest's secret token never leaves
/// the server except in the join response to that guest.
class ScoreGuest {
  final String id;
  final String? displayName;

  /// Roster player this guest claimed to be ("eu sou a Lurdinha").
  final String? playerId;
  final String? playerName;
  final ScoreGuestRole role;
  final DateTime joinedAt;
  final DateTime lastSeenAt;
  final bool revoked;

  const ScoreGuest({
    required this.id,
    this.displayName,
    this.playerId,
    this.playerName,
    this.role = ScoreGuestRole.suggester,
    required this.joinedAt,
    required this.lastSeenAt,
    this.revoked = false,
  });

  String get label => (displayName != null && displayName!.trim().isNotEmpty)
      ? displayName!.trim()
      : (playerName ?? id);

  ScoreGuest copyWith({
    ScoreGuestRole? role,
    DateTime? lastSeenAt,
    bool? revoked,
  }) => ScoreGuest(
    id: id,
    displayName: displayName,
    playerId: playerId,
    playerName: playerName,
    role: role ?? this.role,
    joinedAt: joinedAt,
    lastSeenAt: lastSeenAt ?? this.lastSeenAt,
    revoked: revoked ?? this.revoked,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'displayName': displayName,
    'playerId': playerId,
    'playerName': playerName,
    'role': role.value,
    'revoked': revoked,
  };
}

/// A full round an editor guest submitted. The host device is the
/// source of truth: it validates/applies (or rejects) and then
/// redistributes the new state to everyone.
class ScoreGuestRound {
  final ScoreGuest guest;
  final int roundNumber;
  final Map<String, int> entries;
  const ScoreGuestRound({
    required this.guest,
    required this.roundNumber,
    required this.entries,
  });
}

/// Host decision for an editor round: applied, or rejected with a
/// machine-readable [error] the guest app can explain.
class ScoreGuestRoundResult {
  final bool applied;
  final String? error;
  const ScoreGuestRoundResult.applied() : applied = true, error = null;
  const ScoreGuestRoundResult.rejected(this.error) : applied = false;
}
