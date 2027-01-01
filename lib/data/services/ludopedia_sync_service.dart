import 'dart:convert';

import '../../core/utils/category_normalize.dart';
import '../catalog/catalog_service.dart' show normalizeForSearch;
import '../models/game.dart';
import 'ludopedia_service.dart';

/// Summary of one collection sync against Ludopedia.
class LudopediaSyncResult {
  final LudopediaStatus status;
  final int total;
  final int updated;
  final int notFound;
  final int failed;

  const LudopediaSyncResult({
    required this.status,
    this.total = 0,
    this.updated = 0,
    this.notFound = 0,
    this.failed = 0,
  });

  bool get isOk => status == LudopediaStatus.ok;
}

/// Updates existing games from their Ludopedia record.
///
/// Each local title is searched, matched conservatively (normalized
/// exact/containment match) and then hydrated from `/jogos/{id}` so
/// cover, player count, play time, complexity and description follow
/// the Ludopedia sheet. Local play stats, ownership and the user's
/// title are never touched.
class LudopediaSyncService {
  final LudopediaService service;

  LudopediaSyncService({LudopediaService? service})
    : service = service ?? LudopediaService();

  Future<LudopediaSyncResult> syncGames({
    required String token,
    required List<Game> games,
    required Future<void> Function(Game updated) onUpdate,
    void Function(int done, int total)? onProgress,
  }) async {
    if (token.trim().isEmpty) {
      return LudopediaSyncResult(
        status: LudopediaStatus.unauthorized,
        total: games.length,
      );
    }
    if (games.isEmpty) {
      return const LudopediaSyncResult(status: LudopediaStatus.ok);
    }

    var updated = 0;
    var notFound = 0;
    var failed = 0;
    LudopediaStatus? firstFailure;

    for (var i = 0; i < games.length; i++) {
      onProgress?.call(i, games.length);
      final game = games[i];

      final search = await service.search(token, game.title);
      if (!search.isOk) {
        if (_abortsSync(search.status)) {
          return LudopediaSyncResult(
            status: search.status,
            total: games.length,
            updated: updated,
            notFound: notFound,
            failed: failed,
          );
        }
        failed++;
        firstFailure ??= search.status;
        continue;
      }

      final candidate = bestLudopediaMatch(game.title, search.games);
      if (candidate == null) {
        notFound++;
        continue;
      }

      final detail = await service.detail(token, candidate.id);
      if (!detail.isOk) {
        if (_abortsSync(detail.status)) {
          return LudopediaSyncResult(
            status: detail.status,
            total: games.length,
            updated: updated,
            notFound: notFound,
            failed: failed,
          );
        }
        failed++;
        firstFailure ??= detail.status;
        continue;
      }

      final merged = candidate.mergedWith(detail.game!);
      await onUpdate(applyLudopediaToGame(game, merged));
      updated++;
    }

    onProgress?.call(games.length, games.length);
    final status =
        updated == 0 && failed == games.length && firstFailure != null
        ? firstFailure
        : LudopediaStatus.ok;
    return LudopediaSyncResult(
      status: status,
      total: games.length,
      updated: updated,
      notFound: notFound,
      failed: failed,
    );
  }

  static bool _abortsSync(LudopediaStatus status) =>
      status == LudopediaStatus.unauthorized ||
      status == LudopediaStatus.forbidden;
}

/// Conservative title match against Ludopedia search results, shared
/// by metadata sync and play sharing.
LudopediaGame? bestLudopediaMatch(
  String title,
  List<LudopediaGame> candidates,
) {
  final needle = normalizeForSearch(title);
  if (needle.isEmpty) return null;
  LudopediaGame? best;
  var bestScore = 0;
  var bestDelta = 1 << 30;

  for (final candidate in candidates) {
    final names = [
      candidate.name,
      if (candidate.originalName != null) candidate.originalName!,
    ];
    for (final name in names) {
      final normalized = normalizeForSearch(name);
      if (normalized.isEmpty) continue;
      int score;
      if (normalized == needle) {
        score = 3;
      } else {
        final shorter = normalized.length < needle.length
            ? normalized.length
            : needle.length;
        if (shorter < 3) continue;
        if (normalized.startsWith(needle) || needle.startsWith(normalized)) {
          score = 2;
        } else if (normalized.contains(needle) || needle.contains(normalized)) {
          score = 1;
        } else {
          continue;
        }
      }
      final delta = (normalized.length - needle.length).abs();
      if (score > bestScore || (score == bestScore && delta < bestDelta)) {
        best = candidate;
        bestScore = score;
        bestDelta = delta;
      }
    }
  }
  return best;
}

/// Applies a Ludopedia sheet to a local game, preserving user data
/// (id, title, ownership, play stats, rules and catalog slug) and
/// only replacing metadata the API actually provided.
Game applyLudopediaToGame(Game game, LudopediaGame data, {DateTime? now}) {
  var minPlayers = game.minPlayers;
  var maxPlayers = game.maxPlayers;
  var players = game.players;
  if (data.minPlayers != null || data.maxPlayers != null) {
    final min = (data.minPlayers ?? game.minPlayers ?? 1).clamp(1, 99).toInt();
    final max = (data.maxPlayers ?? game.maxPlayers ?? min)
        .clamp(min, 99)
        .toInt();
    minPlayers = min;
    maxPlayers = max;
    players = min == max ? '$min' : '$min-$max';
  }

  var playTime = game.playTime;
  var time = game.time;
  if (data.playTimeMinutes != null && data.playTimeMinutes! > 0) {
    playTime = data.playTimeMinutes;
    time = '${data.playTimeMinutes}m';
  }

  final cover = _canonicalCoverUrl(data.thumbUrl);
  final category = data.category?.trim();
  final description = data.description?.trim();
  final complexity = data.complexity;

  return game.copyWith(
    imagePath: cover ?? game.imagePath,
    ludopediaId: data.id,
    players: players,
    time: time,
    minPlayers: minPlayers,
    maxPlayers: maxPlayers,
    playTime: playTime,
    complexity: complexity ?? game.complexity,
    difficulty: complexity == null
        ? game.difficulty
        : complexity.round().clamp(1, 5).toInt(),
    category: (category == null || category.isEmpty)
        ? game.category
        : canonicalCategory(category),
    description: (description == null || description.isEmpty)
        ? game.description
        : jsonEncode({'ptbr': description, 'en': ''}),
    updatedAt: now ?? DateTime.now(),
  );
}

String? _canonicalCoverUrl(String? url) {
  if (url == null) return null;
  final trimmed = url.trim();
  if (trimmed.isEmpty) return null;
  return trimmed.startsWith('http://')
      ? 'https://${trimmed.substring(7)}'
      : trimmed;
}
