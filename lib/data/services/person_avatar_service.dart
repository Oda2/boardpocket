import 'dart:math';

/// Helpers for person avatars. A "random icon" is a Robohash URL with
/// a fresh seed: the same URL always returns the same character, so
/// it survives restarts and travels in JSON backups.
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
}
