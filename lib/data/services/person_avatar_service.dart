import 'dart:math';

import 'package:http/http.dart' as http;

import 'cover_storage_service.dart';

/// Helpers for person avatars. A "random icon" starts as a Robohash
/// URL with a fresh seed, but is downloaded once and persisted
/// locally so it works offline and travels in JSON backups; the URL
/// is only the fallback when the fetch fails.
class PersonAvatarService {
  static const String robohashBase = 'https://robohash.org/';

  /// Builds a new random Robohash avatar URL. [random] is injectable
  /// for deterministic tests.
  static String randomAvatarUrl({Random? random}) {
    final rng = random ?? Random.secure();
    final seed =
        '${rng.nextInt(0x7fffffff).toRadixString(36)}'
        '${rng.nextInt(0x7fffffff).toRadixString(36)}';
    return '$robohashBase${Uri.encodeComponent(seed)}'
        '?set=set3&size=160x160';
  }

  /// Fetches a fresh Robohash icon and persists it locally,
  /// returning the durable avatar value. On any fetch failure the
  /// URL itself is returned (previous behavior) instead of failing
  /// the whole action.
  static Future<String> randomAvatar({
    Random? random,
    http.Client? client,
    CoverStorageService? storage,
  }) async {
    final url = randomAvatarUrl(random: random);
    try {
      final response = await (client ?? http.Client())
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200 || response.bodyBytes.isEmpty) {
        return url;
      }
      return await (storage ?? CoverStorageService()).persistAvatarBytes(
        response.bodyBytes,
      );
    } catch (_) {
      return url;
    }
  }
}
