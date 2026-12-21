import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Resolves a large cover from an external source that already hosts
/// it, so BoardPocket never hosts cover binaries itself.
///
/// Why: catalog URLs are signed BoardGameGeek CDN `__micro` (64px)
/// thumbnails; rewriting the variant returns HTTP 400 (signature
/// covers it, measured 2026-12-20 on 20/20 sampled games), and the
/// BGG XML API needs a registered token. The Board Game Database
/// (theboardgamedb.com) serves box-front covers around 679x837 with
/// CORS `*`, no key to read, CC BY-NC 4.0 data licence. Its visitor
/// limits (250 requests/week/IP) are why results — including
/// misses — are cached persistently per catalog slug, and why the
/// CDN original is shown immediately while resolution runs.
///
/// A result is only accepted on an exact slug match, so a search
/// can never swap in a different game's art. Any failure (offline,
/// rate limit, no match, no image) resolves to null and the caller
/// keeps the CDN original, then the illustrated initial.
class ExternalCoverService {
  ExternalCoverService({http.Client? client, SharedPreferences? prefs})
    : _client = client ?? http.Client(),
      _prefs = prefs;

  static final ExternalCoverService instance = ExternalCoverService();

  static const String _apiBase = 'https://api.theboardgamedb.com/v1';
  // v2: invalidate misses cached by the first version, which could
  // pin a game to the 64px CDN cover forever after one bad lookup.
  static const String _cachePrefix = 'external_cover_v2_';

  /// P1-05: bound the persistent cache. Keys are tracked oldest-first
  /// in [_cacheKeysKey]; beyond [maxCachedCovers] the oldest entries
  /// are evicted instead of growing SharedPreferences forever.
  static const String _cacheKeysKey = 'external_cover_v2_keys';
  static const int maxCachedCovers = 500;

  final http.Client _client;
  SharedPreferences? _prefs;
  final Map<String, Future<String?>> _inFlight = {};

  Future<SharedPreferences> _preferences() async =>
      _prefs ??= await SharedPreferences.getInstance();

  /// Slug derived from a title, for games saved before catalog
  /// slugs existed (and wishlist items, which have none): legacy
  /// Catan/Takenoko entries never resolved and stayed blurry.
  static String slugify(String title) {
    const accents = {
      'à': 'a',
      'á': 'a',
      'â': 'a',
      'ã': 'a',
      'ä': 'a',
      'è': 'e',
      'é': 'e',
      'ê': 'e',
      'ë': 'e',
      'ì': 'i',
      'í': 'i',
      'î': 'i',
      'ï': 'i',
      'ò': 'o',
      'ó': 'o',
      'ô': 'o',
      'õ': 'o',
      'ö': 'o',
      'ù': 'u',
      'ú': 'u',
      'û': 'u',
      'ü': 'u',
      'ç': 'c',
      'ñ': 'n',
    };
    final lower = title.toLowerCase().trim();
    final buf = StringBuffer();
    for (final ch in lower.split('')) {
      final c = accents[ch] ?? ch;
      if (RegExp(r'[a-z0-9]').hasMatch(c)) {
        buf.write(c);
      } else if (buf.isNotEmpty && !buf.toString().endsWith('-')) {
        buf.write('-');
      }
    }
    return buf.toString().replaceAll(RegExp(r'-+$'), '');
  }

  static String _norm(String value) => slugify(value);

  /// Large external cover URL for [catalogSlug]/[title], or null.
  Future<String?> resolve(String catalogSlug, String title) {
    final slug = catalogSlug.trim();
    if (slug.isEmpty || title.trim().isEmpty) {
      return Future.value(null);
    }
    // P1-05: drop the in-flight entry when it settles, otherwise
    // the map grows for the whole session and a stale future is
    // served forever.
    return _inFlight.putIfAbsent(slug, () {
      final future = _resolve(slug, title.trim());
      future.whenComplete(() => _inFlight.remove(slug));
      return future;
    });
  }

  Future<String?> _resolve(String slug, String title) async {
    try {
      final prefs = await _preferences();
      final cached = prefs.getString('$_cachePrefix$slug');
      if (cached != null) return cached.isEmpty ? null : cached;

      String? url;
      // Title search first; if the exact slug is not in the first
      // page (popular names return 100+ hits), retry by slug words.
      for (final query in {title, slug.replaceAll('-', ' ')}) {
        final uri = Uri.parse('$_apiBase/search').replace(
          queryParameters: {'q': query, 'type': 'games', 'limit': '20'},
        );
        final response = await _client
            .get(uri)
            .timeout(const Duration(seconds: 8));
        if (response.statusCode != 200) return null;
        final decoded = jsonDecode(response.body);
        final data = decoded is Map ? decoded['data'] : null;
        if (data is List) {
          for (final entry in data) {
            if (entry is! Map) continue;
            final entrySlug = entry['slug'];
            final entryName = entry['name'];
            final slugMatch =
                entrySlug is String && _norm(entrySlug) == _norm(slug);
            // Same exact title is the same game even when the
            // source slug carries a year/edition suffix.
            final nameMatch =
                entryName is String && _norm(entryName) == _norm(title);
            if (!slugMatch && !nameMatch) continue;
            final image = entry['image'];
            if (image is String && image.isNotEmpty) {
              url = image.startsWith('http')
                  ? image
                  : 'https://api.theboardgamedb.com$image';
            }
            break;
          }
        }
        if (url != null) break;
      }
      // Cache misses too: a game without external art should not
      // spend the weekly request budget on every render.
      await _cacheResult(prefs, slug, url ?? '');
      return url;
    } catch (_) {
      return null;
    }
  }

  Future<void> _cacheResult(
    SharedPreferences prefs,
    String slug,
    String value,
  ) async {
    await prefs.setString('$_cachePrefix$slug', value);
    final keys = prefs.getStringList(_cacheKeysKey) ?? <String>[];
    keys.remove(slug);
    keys.add(slug);
    while (keys.length > maxCachedCovers) {
      final evicted = keys.removeAt(0);
      await prefs.remove('$_cachePrefix$evicted');
    }
    await prefs.setStringList(_cacheKeysKey, keys);
  }
}
