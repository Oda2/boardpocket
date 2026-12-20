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
  static const String _cachePrefix = 'external_cover_';

  final http.Client _client;
  SharedPreferences? _prefs;
  final Map<String, Future<String?>> _inFlight = {};

  Future<SharedPreferences> _preferences() async =>
      _prefs ??= await SharedPreferences.getInstance();

  /// Large external cover URL for [catalogSlug]/[title], or null.
  Future<String?> resolve(String catalogSlug, String title) {
    final slug = catalogSlug.trim();
    if (slug.isEmpty || title.trim().isEmpty) {
      return Future.value(null);
    }
    return _inFlight.putIfAbsent(slug, () => _resolve(slug, title.trim()));
  }

  Future<String?> _resolve(String slug, String title) async {
    try {
      final prefs = await _preferences();
      final cached = prefs.getString('$_cachePrefix$slug');
      if (cached != null) return cached.isEmpty ? null : cached;

      final uri = Uri.parse(
        '$_apiBase/search',
      ).replace(queryParameters: {'q': title, 'type': 'games', 'limit': '20'});
      final response = await _client
          .get(uri)
          .timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) return null;

      final decoded = jsonDecode(response.body);
      final data = decoded is Map ? decoded['data'] : null;
      String? url;
      if (data is List) {
        for (final entry in data) {
          if (entry is Map && entry['slug'] == slug) {
            final image = entry['image'];
            if (image is String && image.isNotEmpty) {
              url = image.startsWith('http')
                  ? image
                  : 'https://api.theboardgamedb.com$image';
            }
            break;
          }
        }
      }
      // Cache misses too: a game without external art should not
      // spend the weekly request budget on every render.
      await prefs.setString('$_cachePrefix$slug', url ?? '');
      return url;
    } catch (_) {
      return null;
    }
  }
}
