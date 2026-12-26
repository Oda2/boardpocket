class Player {
  static const Object _unset = Object();

  final String id;
  final String name;
  final DateTime createdAt;
  final bool isOwner;

  /// Profile image: relative durable storage path (`avatars/<file>`),
  /// data URI on web, or a remote URL (e.g. Robohash). Null keeps the
  /// initial-letter avatar.
  final String? avatar;

  Player({
    required this.id,
    required this.name,
    required this.createdAt,
    this.isOwner = false,
    this.avatar,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'created_at': createdAt.millisecondsSinceEpoch,
      'is_owner': isOwner ? 1 : 0,
      'avatar': avatar,
    };
  }

  /// P1-01: tolerant like Game.fromMap.
  factory Player.fromMap(Map<String, dynamic> map) {
    final avatar = map['avatar']?.toString().trim();
    return Player(
      id: map['id']?.toString() ?? '',
      name: map['name']?.toString() ?? '',
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['created_at'] as num?)?.toInt() ??
            int.tryParse('${map['created_at']}') ??
            0,
      ),
      isOwner: ((map['is_owner'] as num?)?.toInt() ?? 0) != 0,
      avatar: (avatar == null || avatar.isEmpty) ? null : avatar,
    );
  }

  Player copyWith({
    String? id,
    String? name,
    DateTime? createdAt,
    bool? isOwner,
    Object? avatar = _unset,
  }) {
    return Player(
      id: id ?? this.id,
      name: name ?? this.name,
      createdAt: createdAt ?? this.createdAt,
      isOwner: isOwner ?? this.isOwner,
      avatar: identical(avatar, _unset) ? this.avatar : avatar as String?,
    );
  }
}
