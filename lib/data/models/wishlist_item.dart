import 'dart:convert';

import '../../core/utils/price_format.dart';

/// One recorded current-price value (schema v8). History is append-only:
/// a new entry is added whenever the current price changes.
class WishlistPriceEntry {
  final DateTime recordedAt;
  final int cents;

  const WishlistPriceEntry({required this.recordedAt, required this.cents});

  Map<String, dynamic> toMap() => {
    'at': recordedAt.millisecondsSinceEpoch,
    'cents': cents,
  };

  factory WishlistPriceEntry.fromMap(Map<String, dynamic> map) {
    return WishlistPriceEntry(
      recordedAt: DateTime.fromMillisecondsSinceEpoch(
        (map['at'] as num?)?.toInt() ?? int.tryParse('${map['at']}') ?? 0,
      ),
      cents:
          (map['cents'] as num?)?.toInt() ??
          int.tryParse('${map['cents']}') ??
          0,
    );
  }
}

class WishlistItem {
  static const Object _unset = Object();

  final String id;
  final String title;
  final String? imagePath;
  final String? imageUrl;

  /// Legacy free-text price (pre-v8). Kept for old rows/backups; the
  /// form now writes the formatted BRL value here too, but
  /// [currentPriceCents] is the source of truth.
  final String? price;
  final String? purchaseUrl;
  final String players;
  final String time;
  final String? tag;
  final String? category;
  final DateTime createdAt;

  /// Manually recorded current price, in cents (schema v8).
  final int? currentPriceCents;

  /// Price the user is waiting for, in cents (schema v8).
  final int? targetPriceCents;

  /// Append-only history of [currentPriceCents], oldest first.
  final List<WishlistPriceEntry> priceHistory;

  /// User priority: 1 high, 0 normal, -1 low (schema v14).
  final int priority;

  WishlistItem({
    required this.id,
    required this.title,
    this.imagePath,
    this.imageUrl,
    this.price,
    this.purchaseUrl,
    this.players = '2-4',
    this.time = '60m',
    this.tag,
    this.category,
    required this.createdAt,
    this.currentPriceCents,
    this.targetPriceCents,
    this.priceHistory = const [],
    this.priority = 0,
  });

  /// True when both prices are set and the current price has reached
  /// the target — drives the "at target" badge in the list.
  bool get isAtOrBelowTarget =>
      currentPriceCents != null &&
      targetPriceCents != null &&
      currentPriceCents! <= targetPriceCents!;

  /// How far the current price sits from the target, as a ratio:
  /// negative below target, positive above. Null without both prices
  /// (or with a zero target). Drives the best-deal ordering.
  double? get targetRatio {
    final current = currentPriceCents;
    final target = targetPriceCents;
    if (current == null || target == null || target <= 0) return null;
    return (current - target) / target;
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'image_path': imagePath,
      'image_url': imageUrl,
      'price': price,
      'purchase_url': purchaseUrl,
      'players': players,
      'time': time,
      'tag': tag,
      'category': category,
      'created_at': createdAt.millisecondsSinceEpoch,
      'current_price_cents': currentPriceCents,
      'target_price_cents': targetPriceCents,
      'priority': priority,
      'price_history': jsonEncode(
        priceHistory.map((entry) => entry.toMap()).toList(),
      ),
    };
  }

  /// P1-01: tolerant like Game.fromMap — one legacy row must not
  /// break the whole wishlist.
  factory WishlistItem.fromMap(Map<String, dynamic> map) {
    final legacyPrice = map['price']?.toString();
    String? str(String key) => map[key]?.toString();
    return WishlistItem(
      id: str('id') ?? '',
      title: str('title') ?? '',
      imagePath: str('image_path'),
      imageUrl: str('image_url'),
      price: legacyPrice,
      purchaseUrl: str('purchase_url'),
      players: str('players') ?? '2-4',
      time: str('time') ?? '60m',
      tag: str('tag'),
      category: str('category'),
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['created_at'] as num?)?.toInt() ??
            int.tryParse('${map['created_at']}') ??
            0,
      ),
      // Pre-v8 rows/backups only have the free-text price: interpret it
      // when it is a recognizable amount so display/sort/badge work.
      currentPriceCents:
          (map['current_price_cents'] as num?)?.toInt() ??
          (legacyPrice == null ? null : parsePriceToCents(legacyPrice)),
      targetPriceCents: (map['target_price_cents'] as num?)?.toInt(),
      priceHistory: _decodeHistory(map['price_history']),
      priority: ((map['priority'] as num?)?.toInt() ?? 0).clamp(-1, 1),
    );
  }

  /// History is a JSON string in SQLite; web storage and backups may
  /// hand it back already decoded as a list. Anything malformed reads
  /// as empty instead of breaking the whole wishlist.
  static List<WishlistPriceEntry> _decodeHistory(Object? raw) {
    try {
      final decoded = raw is String ? jsonDecode(raw) : raw;
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map>()
          .map(
            (entry) =>
                WishlistPriceEntry.fromMap(Map<String, dynamic>.from(entry)),
          )
          .toList();
    } catch (_) {
      return const [];
    }
  }

  WishlistItem copyWith({
    String? id,
    String? title,
    Object? imagePath = _unset,
    Object? imageUrl = _unset,
    Object? price = _unset,
    Object? purchaseUrl = _unset,
    String? players,
    String? time,
    Object? tag = _unset,
    Object? category = _unset,
    DateTime? createdAt,
    Object? currentPriceCents = _unset,
    Object? targetPriceCents = _unset,
    List<WishlistPriceEntry>? priceHistory,
    int? priority,
  }) {
    return WishlistItem(
      id: id ?? this.id,
      title: title ?? this.title,
      imagePath: identical(imagePath, _unset)
          ? this.imagePath
          : imagePath as String?,
      imageUrl: identical(imageUrl, _unset)
          ? this.imageUrl
          : imageUrl as String?,
      price: identical(price, _unset) ? this.price : price as String?,
      purchaseUrl: identical(purchaseUrl, _unset)
          ? this.purchaseUrl
          : purchaseUrl as String?,
      players: players ?? this.players,
      time: time ?? this.time,
      tag: identical(tag, _unset) ? this.tag : tag as String?,
      category: identical(category, _unset)
          ? this.category
          : category as String?,
      createdAt: createdAt ?? this.createdAt,
      currentPriceCents: identical(currentPriceCents, _unset)
          ? this.currentPriceCents
          : currentPriceCents as int?,
      targetPriceCents: identical(targetPriceCents, _unset)
          ? this.targetPriceCents
          : targetPriceCents as int?,
      priceHistory: priceHistory ?? this.priceHistory,
      priority: priority ?? this.priority,
    );
  }
}
