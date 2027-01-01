/// One expansion linked to a collection game (relationship table
/// `game_expansions`). Expansions belong to a game and are not part of
/// the collection shelf themselves.
class GameExpansion {
  final String id;
  final String gameId;
  final String name;
  final String? description;

  /// Whether the user owns this expansion (vs. only linked/wishlist).
  final bool isOwned;
  final DateTime createdAt;

  const GameExpansion({
    required this.id,
    required this.gameId,
    required this.name,
    this.description,
    this.isOwned = false,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'game_id': gameId,
    'name': name,
    'description': description,
    'is_owned': isOwned ? 1 : 0,
    'created_at': createdAt.millisecondsSinceEpoch,
  };

  factory GameExpansion.fromMap(Map<String, dynamic> map) {
    final description = map['description']?.toString().trim();
    final rawOwned = map['is_owned'];
    final isOwned =
        rawOwned == true ||
        rawOwned == 1 ||
        rawOwned == '1' ||
        rawOwned?.toString().toLowerCase() == 'true';
    return GameExpansion(
      id: map['id']?.toString() ?? '',
      gameId: map['game_id']?.toString() ?? '',
      name: map['name']?.toString() ?? '',
      description: (description == null || description.isEmpty)
          ? null
          : description,
      isOwned: isOwned,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        _parseCreatedAt(map['created_at']),
      ),
    );
  }

  GameExpansion copyWith({
    String? name,
    Object? description = _unset,
    bool? isOwned,
  }) => GameExpansion(
    id: id,
    gameId: gameId,
    name: name ?? this.name,
    description: identical(description, _unset)
        ? this.description
        : description as String?,
    isOwned: isOwned ?? this.isOwned,
    createdAt: createdAt,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GameExpansion &&
          id == other.id &&
          gameId == other.gameId &&
          name == other.name &&
          description == other.description &&
          isOwned == other.isOwned;

  @override
  int get hashCode => Object.hash(id, gameId, name, description, isOwned);
}

int _parseCreatedAt(Object? raw) {
  if (raw is num) return raw.toInt();
  return int.tryParse('${raw ?? ''}') ?? 0;
}

const Object _unset = Object();
