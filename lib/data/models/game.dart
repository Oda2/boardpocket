import 'dart:convert';

class Game {
  static const Object _unset = Object();

  final String id;
  final String title;
  final String? imagePath;
  final String players;
  final String time;
  final String category;
  final int? minPlayers;
  final int? maxPlayers;
  final int? playTime;

  /// Duration of the last timed session, in milliseconds.
  final int? lastSessionMs;
  final double? complexity;

  /// Future-ready difficulty rating (0 = not mapped yet). Kept on
  /// every game row so catalog/build updates can fill it later
  /// without another schema change.
  final int difficulty;
  final int totalPlays;
  final int wins;
  final int losses;
  final double winRate;
  final DateTime? lastPlayed;

  /// Slug in the offline catalog (`assets/database/games.json`) when the
  /// game was added from a catalog suggestion; null for manual entries.
  final String? catalogSlug;

  /// Ludopedia game id when the game came from Ludopedia or a sync matched
  /// it; lets recorded plays post to `/partidas` without searching again.
  final int? ludopediaId;

  /// Catalog description snapshot. For catalog games this is a JSON map
  /// `{"en": ..., "ptbr": ...}` so the detail screen can follow the app
  /// language; plain text is also accepted (manual/future entries).
  final String? description;

  /// Catalog rules snapshot in markdown, same localized-JSON convention
  /// as [description]. Stored on the game so rules survive catalog
  /// updates and travel with backups.
  final String? rulesMarkdown;

  /// Whether the game belongs to the user's collection. Games played
  /// outside the collection are tracked for history/stats without
  /// showing up as owned.
  final bool isOwned;

  /// Whose game it is when it belongs to a friend ("De amigos");
  /// null for owned games or when the owner was not recorded.
  final String? ownerName;

  /// "Já tive": owned before, sold/donated since (schema v18).
  /// Preserved for history/stats, outside the shelf count.
  final bool isFormer;

  /// When the game joined the shelf (schema v19). Null for games
  /// registered before the field existed and never edited since.
  final DateTime? acquiredAt;

  /// Price paid, in cents (schema v19); drives cost-per-play stats.
  final int? purchasePriceCents;

  final DateTime createdAt;
  final DateTime updatedAt;

  Game({
    required this.id,
    required this.title,
    this.imagePath,
    required this.players,
    required this.time,
    required this.category,
    this.minPlayers,
    this.maxPlayers,
    this.playTime,
    this.lastSessionMs,
    this.complexity,
    this.difficulty = 0,
    this.totalPlays = 0,
    this.wins = 0,
    this.losses = 0,
    this.winRate = 0.0,
    this.lastPlayed,
    this.catalogSlug,
    this.ludopediaId,
    this.description,
    this.rulesMarkdown,
    this.isOwned = true,
    this.ownerName,
    this.isFormer = false,
    this.acquiredAt,
    this.purchasePriceCents,
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'image_path': imagePath,
      'players': players,
      'time': time,
      'category': category,
      'min_players': minPlayers,
      'max_players': maxPlayers,
      'play_time': playTime,
      'last_session_ms': lastSessionMs,
      'complexity': complexity,
      'difficulty': difficulty,
      'total_plays': totalPlays,
      'wins': wins,
      'losses': losses,
      'win_rate': winRate,
      'last_played': lastPlayed?.millisecondsSinceEpoch,
      'catalog_slug': catalogSlug,
      'ludopedia_id': ludopediaId,
      'description': description,
      'rules_markdown': rulesMarkdown,
      'is_owned': isOwned ? 1 : 0,
      'owner_name': ownerName,
      'is_former': isFormer ? 1 : 0,
      'acquired_at': acquiredAt?.millisecondsSinceEpoch,
      'purchase_price_cents': purchasePriceCents,
      'created_at': createdAt.millisecondsSinceEpoch,
      'updated_at': updatedAt.millisecondsSinceEpoch,
    };
  }

  /// P1-01: tolerant of missing/legacy/mistyped fields. One bad row
  /// (old backup, partial import, schema drift) must degrade to
  /// defaults instead of throwing and taking the whole list down.
  /// Numbers may arrive as int/double/String, dates as epoch millis
  /// or ISO-8601 strings.
  factory Game.fromMap(Map<String, dynamic> map) {
    final createdAt = _asDate(map['created_at']);
    final updatedAt = _asDate(map['updated_at']);
    return Game(
      id: _asString(map['id']) ?? '',
      title: _asString(map['title']) ?? '',
      imagePath: _asString(map['image_path']),
      players: _asString(map['players']) ?? '',
      time: _asString(map['time']) ?? '',
      category: _asString(map['category']) ?? 'Family',
      minPlayers: _asInt(map['min_players']),
      maxPlayers: _asInt(map['max_players']),
      playTime: _asInt(map['play_time']),
      lastSessionMs: _asInt(map['last_session_ms']),
      complexity: _asDouble(map['complexity']),
      difficulty: _asInt(map['difficulty']) ?? 0,
      totalPlays: _asInt(map['total_plays']) ?? 0,
      wins: _asInt(map['wins']) ?? 0,
      losses: _asInt(map['losses']) ?? 0,
      winRate: _asDouble(map['win_rate']) ?? 0.0,
      lastPlayed: _asDate(map['last_played']),
      catalogSlug: _asString(map['catalog_slug']),
      ludopediaId: _asInt(map['ludopedia_id']),
      description: _asString(map['description']),
      rulesMarkdown: _asString(map['rules_markdown']),
      isOwned: _asBool(map['is_owned']),
      ownerName: _asString(map['owner_name']),
      isFormer: _asBool(map['is_former'], fallback: false),
      acquiredAt: _asDate(map['acquired_at']),
      purchasePriceCents: _asInt(map['purchase_price_cents']),
      createdAt:
          createdAt ?? updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0),
      updatedAt:
          updatedAt ?? createdAt ?? DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  static String? _asString(Object? value) {
    if (value is String) return value;
    if (value is num || value is bool) return value.toString();
    return null;
  }

  static int? _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) {
      return int.tryParse(value) ?? double.tryParse(value)?.toInt();
    }
    return null;
  }

  static double? _asDouble(Object? value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value.replaceAll(',', '.'));
    return null;
  }

  /// Missing/legacy values default to owned, keeping old backups and
  /// pre-v10 rows in the collection.
  static bool _asBool(Object? value, {bool fallback = true}) {
    if (value == null) return fallback;
    if (value is bool) return value;
    if (value is num) return value != 0;
    final text = value.toString().trim().toLowerCase();
    if (text == '0' || text == 'false' || text == 'no') return false;
    return true;
  }

  static DateTime? _asDate(Object? value) {
    final millis = _asInt(value);
    if (millis != null) return DateTime.fromMillisecondsSinceEpoch(millis);
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  Game copyWith({
    String? id,
    String? title,
    Object? imagePath = _unset,
    String? players,
    String? time,
    String? category,
    Object? minPlayers = _unset,
    Object? maxPlayers = _unset,
    Object? playTime = _unset,
    Object? lastSessionMs = _unset,
    Object? complexity = _unset,
    int? difficulty,
    int? totalPlays,
    int? wins,
    int? losses,
    double? winRate,
    Object? lastPlayed = _unset,
    Object? catalogSlug = _unset,
    Object? ludopediaId = _unset,
    Object? description = _unset,
    Object? rulesMarkdown = _unset,
    bool? isOwned,
    Object? ownerName = _unset,
    bool? isFormer,
    Object? acquiredAt = _unset,
    Object? purchasePriceCents = _unset,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Game(
      id: id ?? this.id,
      title: title ?? this.title,
      imagePath: identical(imagePath, _unset)
          ? this.imagePath
          : imagePath as String?,
      players: players ?? this.players,
      time: time ?? this.time,
      category: category ?? this.category,
      minPlayers: identical(minPlayers, _unset)
          ? this.minPlayers
          : minPlayers as int?,
      maxPlayers: identical(maxPlayers, _unset)
          ? this.maxPlayers
          : maxPlayers as int?,
      playTime: identical(playTime, _unset) ? this.playTime : playTime as int?,
      lastSessionMs: identical(lastSessionMs, _unset)
          ? this.lastSessionMs
          : lastSessionMs as int?,
      complexity: identical(complexity, _unset)
          ? this.complexity
          : complexity as double?,
      difficulty: difficulty ?? this.difficulty,
      totalPlays: totalPlays ?? this.totalPlays,
      wins: wins ?? this.wins,
      losses: losses ?? this.losses,
      winRate: winRate ?? this.winRate,
      lastPlayed: identical(lastPlayed, _unset)
          ? this.lastPlayed
          : lastPlayed as DateTime?,
      catalogSlug: identical(catalogSlug, _unset)
          ? this.catalogSlug
          : catalogSlug as String?,
      ludopediaId: identical(ludopediaId, _unset)
          ? this.ludopediaId
          : ludopediaId as int?,
      description: identical(description, _unset)
          ? this.description
          : description as String?,
      rulesMarkdown: identical(rulesMarkdown, _unset)
          ? this.rulesMarkdown
          : rulesMarkdown as String?,
      isOwned: isOwned ?? this.isOwned,
      ownerName: identical(ownerName, _unset)
          ? this.ownerName
          : ownerName as String?,
      isFormer: isFormer ?? this.isFormer,
      acquiredAt: identical(acquiredAt, _unset)
          ? this.acquiredAt
          : acquiredAt as DateTime?,
      purchasePriceCents: identical(purchasePriceCents, _unset)
          ? this.purchasePriceCents
          : purchasePriceCents as int?,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Description in the app language (`pt` -> ptbr, `es` -> en fallback).
  String? localizedDescription(String languageCode) =>
      _localized(description, languageCode);

  /// Rules markdown in the app language (`pt` -> ptbr, `es` -> en).
  String? localizedRules(String languageCode) =>
      _localized(rulesMarkdown, languageCode);

  static String? _localized(String? stored, String languageCode) {
    if (stored == null || stored.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(stored);
      if (decoded is Map) {
        final preferred = languageCode == 'pt' ? 'ptbr' : 'en';
        final value = decoded[preferred] ?? decoded['en'] ?? decoded['ptbr'];
        if (value is String && value.trim().isNotEmpty) return value;
        return null;
      }
    } catch (_) {
      // Plain text snapshot (not JSON): use as-is.
    }
    return stored;
  }

  // Calculate win rate based on wins and losses
  double calculateWinRate() {
    final total = wins + losses;
    if (total == 0) return 0.0;
    return (wins / total) * 100;
  }

  // Record a win
  Game recordWin() {
    final newWins = wins + 1;
    final newTotalPlays = totalPlays + 1;
    final newWinRate = calculateWinRateWith(newWins, losses);
    return copyWith(
      wins: newWins,
      totalPlays: newTotalPlays,
      winRate: newWinRate,
      lastPlayed: DateTime.now(),
      updatedAt: DateTime.now(),
    );
  }

  // Record a loss
  Game recordLoss() {
    final newLosses = losses + 1;
    final newTotalPlays = totalPlays + 1;
    final newWinRate = calculateWinRateWith(wins, newLosses);
    return copyWith(
      losses: newLosses,
      totalPlays: newTotalPlays,
      winRate: newWinRate,
      lastPlayed: DateTime.now(),
      updatedAt: DateTime.now(),
    );
  }

  // Record just a play (for backward compatibility)
  Game recordPlay() {
    return copyWith(
      totalPlays: totalPlays + 1,
      lastPlayed: DateTime.now(),
      updatedAt: DateTime.now(),
    );
  }

  double calculateWinRateWith(int wins, int losses) {
    final total = wins + losses;
    if (total == 0) return 0.0;
    return (wins / total) * 100;
  }
}
