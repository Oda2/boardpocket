/// One expansion linked to a collection game (relationship table
/// `game_expansions`). Expansions belong to a game and are not part of
/// the collection shelf themselves.
class GameExpansion {
  final String id;
  final String gameId;
  final String name;
  final String? description;
  final DateTime createdAt;

  const GameExpansion({
    required this.id,
    required this.gameId,
    required this.name,
    this.description,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'game_id': gameId,
    'name': name,
    'description': description,
    'created_at': createdAt.millisecondsSinceEpoch,
  };

  factory GameExpansion.fromMap(Map<String, dynamic> map) {
    final description = map['description']?.toString().trim();
    return GameExpansion(
      id: map['id']?.toString() ?? '',
      gameId: map['game_id']?.toString() ?? '',
      name: map['name']?.toString() ?? '',
      description: (description == null || description.isEmpty)
          ? null
          : description,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['created_at'] as num?)?.toInt() ??
            int.tryParse('${map['created_at']}') ??
            0,
      ),
    );
  }

  GameExpansion copyWith({String? name, Object? description = _unset}) =>
      GameExpansion(
        id: id,
        gameId: gameId,
        name: name ?? this.name,
        description: identical(description, _unset)
            ? this.description
            : description as String?,
        createdAt: createdAt,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GameExpansion &&
          id == other.id &&
          gameId == other.gameId &&
          name == other.name &&
          description == other.description;

  @override
  int get hashCode => Object.hash(id, gameId, name, description);
}

const Object _unset = Object();
