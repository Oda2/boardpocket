import 'dart:convert';

int? _int(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}');

List<String> _stringList(Object? v) {
  if (v is List) return [for (final e in v) '$e'];
  if (v is String && v.trim().isNotEmpty) {
    try {
      final decoded = jsonDecode(v);
      if (decoded is List) return [for (final e in decoded) '$e'];
    } catch (_) {
      return [v];
    }
  }
  return const [];
}

/// A planned game night (schema v18): optional game, date/time,
/// duration, place and invited people from the registry.
class ScheduledMatch {
  final String id;
  final String? gameId;
  final String gameTitle;
  final DateTime scheduledAt;
  final int durationMinutes;
  final String? location;
  final String? notes;
  final List<String> playerIds;
  final List<String> playerNames;

  /// scheduled | converted | cancelled
  final String status;
  final String? sessionId;
  final DateTime createdAt;

  const ScheduledMatch({
    required this.id,
    this.gameId,
    required this.gameTitle,
    required this.scheduledAt,
    this.durationMinutes = 120,
    this.location,
    this.notes,
    this.playerIds = const [],
    this.playerNames = const [],
    this.status = 'scheduled',
    this.sessionId,
    required this.createdAt,
  });

  DateTime get endsAt => scheduledAt.add(Duration(minutes: durationMinutes));
  bool get isUpcoming =>
      status == 'scheduled' && endsAt.isAfter(DateTime.now());

  ScheduledMatch copyWith({String? status, String? sessionId}) =>
      ScheduledMatch(
        id: id,
        gameId: gameId,
        gameTitle: gameTitle,
        scheduledAt: scheduledAt,
        durationMinutes: durationMinutes,
        location: location,
        notes: notes,
        playerIds: playerIds,
        playerNames: playerNames,
        status: status ?? this.status,
        sessionId: sessionId ?? this.sessionId,
        createdAt: createdAt,
      );

  Map<String, dynamic> toMap() => {
    'id': id,
    'game_id': gameId,
    'game_title': gameTitle,
    'scheduled_at': scheduledAt.millisecondsSinceEpoch,
    'duration_minutes': durationMinutes,
    'location': location,
    'notes': notes,
    'player_ids': jsonEncode(playerIds),
    'player_names': jsonEncode(playerNames),
    'status': status,
    'session_id': sessionId,
    'created_at': createdAt.millisecondsSinceEpoch,
  };

  factory ScheduledMatch.fromMap(Map<String, dynamic> m) => ScheduledMatch(
    id: '${m['id'] ?? ''}',
    gameId: m['game_id']?.toString(),
    gameTitle: '${m['game_title'] ?? ''}',
    scheduledAt: DateTime.fromMillisecondsSinceEpoch(
      _int(m['scheduled_at']) ?? 0,
    ),
    durationMinutes: _int(m['duration_minutes']) ?? 120,
    location: m['location']?.toString(),
    notes: m['notes']?.toString(),
    playerIds: _stringList(m['player_ids']),
    playerNames: _stringList(m['player_names']),
    status: '${m['status'] ?? 'scheduled'}',
    sessionId: m['session_id']?.toString(),
    createdAt: DateTime.fromMillisecondsSinceEpoch(_int(m['created_at']) ?? 0),
  );
}

/// A game lent to someone (schema v18). [returnedAt] null = still out;
/// returned rows stay as the loan history of the game.
class GameLoan {
  final String id;
  final String gameId;
  final String borrowerName;
  final String? borrowerPlayerId;
  final DateTime loanedAt;
  final DateTime? returnedAt;
  final String? description;
  final DateTime createdAt;

  const GameLoan({
    required this.id,
    required this.gameId,
    required this.borrowerName,
    this.borrowerPlayerId,
    required this.loanedAt,
    this.returnedAt,
    this.description,
    required this.createdAt,
  });

  bool get isActive => returnedAt == null;
  int get daysOut => (returnedAt ?? DateTime.now()).difference(loanedAt).inDays;

  GameLoan copyWith({DateTime? returnedAt}) => GameLoan(
    id: id,
    gameId: gameId,
    borrowerName: borrowerName,
    borrowerPlayerId: borrowerPlayerId,
    loanedAt: loanedAt,
    returnedAt: returnedAt ?? this.returnedAt,
    description: description,
    createdAt: createdAt,
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'game_id': gameId,
    'borrower_name': borrowerName,
    'borrower_player_id': borrowerPlayerId,
    'loaned_at': loanedAt.millisecondsSinceEpoch,
    'returned_at': returnedAt?.millisecondsSinceEpoch,
    'description': description,
    'created_at': createdAt.millisecondsSinceEpoch,
  };

  factory GameLoan.fromMap(Map<String, dynamic> m) => GameLoan(
    id: '${m['id'] ?? ''}',
    gameId: '${m['game_id'] ?? ''}',
    borrowerName: '${m['borrower_name'] ?? ''}',
    borrowerPlayerId: m['borrower_player_id']?.toString(),
    loanedAt: DateTime.fromMillisecondsSinceEpoch(_int(m['loaned_at']) ?? 0),
    returnedAt: _int(m['returned_at']) == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(_int(m['returned_at'])!),
    description: m['description']?.toString(),
    createdAt: DateTime.fromMillisecondsSinceEpoch(_int(m['created_at']) ?? 0),
  );
}

/// A photo of the table linked to a match (schema v18). The file
/// itself stays on the device; only its local path is stored.
class MatchPhoto {
  final String id;
  final String sessionId;
  final String filePath;
  final DateTime createdAt;

  const MatchPhoto({
    required this.id,
    required this.sessionId,
    required this.filePath,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'session_id': sessionId,
    'file_path': filePath,
    'created_at': createdAt.millisecondsSinceEpoch,
  };

  factory MatchPhoto.fromMap(Map<String, dynamic> m) => MatchPhoto(
    id: '${m['id'] ?? ''}',
    sessionId: '${m['session_id'] ?? ''}',
    filePath: '${m['file_path'] ?? ''}',
    createdAt: DateTime.fromMillisecondsSinceEpoch(_int(m['created_at']) ?? 0),
  );
}

/// A game leaving the shelf ("Já tive", schema v18): sold, donated
/// or otherwise gone, with date, optional amount and description.
/// The game row (and its match history) is preserved, outside the
/// shelf count; buying it again marks [returnedAt] and restores it.
class GameExit {
  final String id;
  final String gameId;

  /// sold | donated | other
  final String kind;
  final DateTime exitedAt;
  final int? amountCents;
  final String? description;
  final DateTime? returnedAt;
  final DateTime createdAt;

  const GameExit({
    required this.id,
    required this.gameId,
    required this.kind,
    required this.exitedAt,
    this.amountCents,
    this.description,
    this.returnedAt,
    required this.createdAt,
  });

  bool get isActive => returnedAt == null;

  GameExit copyWith({DateTime? returnedAt}) => GameExit(
    id: id,
    gameId: gameId,
    kind: kind,
    exitedAt: exitedAt,
    amountCents: amountCents,
    description: description,
    returnedAt: returnedAt ?? this.returnedAt,
    createdAt: createdAt,
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'game_id': gameId,
    'kind': kind,
    'exited_at': exitedAt.millisecondsSinceEpoch,
    'amount_cents': amountCents,
    'description': description,
    'returned_at': returnedAt?.millisecondsSinceEpoch,
    'created_at': createdAt.millisecondsSinceEpoch,
  };

  factory GameExit.fromMap(Map<String, dynamic> m) => GameExit(
    id: '${m['id'] ?? ''}',
    gameId: '${m['game_id'] ?? ''}',
    kind: '${m['kind'] ?? 'sold'}',
    exitedAt: DateTime.fromMillisecondsSinceEpoch(_int(m['exited_at']) ?? 0),
    amountCents: _int(m['amount_cents']),
    description: m['description']?.toString(),
    returnedAt: _int(m['returned_at']) == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(_int(m['returned_at'])!),
    createdAt: DateTime.fromMillisecondsSinceEpoch(_int(m['created_at']) ?? 0),
  );
}
