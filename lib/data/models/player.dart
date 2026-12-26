class Player {
  final String id;
  final String name;
  final DateTime createdAt;
  final bool isOwner;

  Player({
    required this.id,
    required this.name,
    required this.createdAt,
    this.isOwner = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'created_at': createdAt.millisecondsSinceEpoch,
      'is_owner': isOwner ? 1 : 0,
    };
  }

  /// P1-01: tolerant like Game.fromMap.
  factory Player.fromMap(Map<String, dynamic> map) {
    return Player(
      id: map['id']?.toString() ?? '',
      name: map['name']?.toString() ?? '',
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['created_at'] as num?)?.toInt() ??
            int.tryParse('${map['created_at']}') ??
            0,
      ),
      isOwner: ((map['is_owner'] as num?)?.toInt() ?? 0) != 0,
    );
  }

  Player copyWith({
    String? id,
    String? name,
    DateTime? createdAt,
    bool? isOwner,
  }) {
    return Player(
      id: id ?? this.id,
      name: name ?? this.name,
      createdAt: createdAt ?? this.createdAt,
      isOwner: isOwner ?? this.isOwner,
    );
  }
}
