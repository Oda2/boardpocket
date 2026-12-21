import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:share_plus/share_plus.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/components/images/adaptive_image.dart';
import '../../core/utils/image_paths.dart';
import '../models/game.dart';
import 'external_cover_service.dart';

/// Aggregated numbers + cover picks for the shareable collection card.
class CollectionShareData {
  final int totalGames;
  final int totalPlays;
  final int totalWins;

  /// Up to [maxCovers] games whose covers illustrate the card:
  /// most played first, then most recently added, so the card shows
  /// the games that actually hit the table.
  final List<Game> coverGames;

  static const int maxCovers = 6;

  const CollectionShareData({
    required this.totalGames,
    required this.totalPlays,
    required this.totalWins,
    required this.coverGames,
  });

  factory CollectionShareData.fromGames(List<Game> games) {
    final sorted = [...games]
      ..sort((a, b) {
        final byPlays = b.totalPlays.compareTo(a.totalPlays);
        return byPlays != 0 ? byPlays : b.createdAt.compareTo(a.createdAt);
      });
    return CollectionShareData(
      totalGames: games.length,
      totalPlays: games.fold(0, (sum, g) => sum + g.totalPlays),
      totalWins: games.fold(0, (sum, g) => sum + g.wins),
      coverGames: sorted.take(maxCovers).toList(),
    );
  }

  bool get isEmpty => totalGames == 0;

  /// Localized caption that travels with the card image.
  String shareText(AppLocalizations l10n) =>
      l10n.shareText(totalGames, totalPlays, totalWins);
}

/// Seam over the platform share sheet + clipboard so the share flow
/// (including the web fallback) is testable without platform channels.
abstract class ShareGateway {
  /// Shares a PNG card image with a text caption. Throws when the
  /// platform cannot share files (e.g. some web browsers), which is
  /// the caller's cue to fall back to [copyText].
  Future<void> sharePng({
    required Uint8List pngBytes,
    required String text,
    required String subject,
  });

  /// Copies [text] to the clipboard (fallback when file sharing is
  /// unavailable).
  Future<void> copyText(String text);
}

/// Production [ShareGateway] backed by share_plus, the same plugin
/// the backup export already uses.
class SharePlusGateway implements ShareGateway {
  const SharePlusGateway();

  @override
  Future<void> sharePng({
    required Uint8List pngBytes,
    required String text,
    required String subject,
  }) async {
    final result = await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            pngBytes,
            name: 'boardpocket_collection.png',
            mimeType: 'image/png',
          ),
        ],
        text: text,
        subject: subject,
      ),
    );
    // On web, share_plus reports unavailable when the browser has no
    // Web Share API for files; treat it like a failure so the caller
    // copies the caption instead of silently doing nothing.
    if (result.status == ShareResultStatus.unavailable) {
      throw StateError('File sharing unavailable on this platform');
    }
  }

  @override
  Future<void> copyText(String text) =>
      Clipboard.setData(ClipboardData(text: text));
}

/// Loads cover bytes for the share card so the PNG capture contains
/// the art. Rendering covers as network/HTML images does not work:
/// on web they are <img> elements outside the canvas, so
/// RepaintBoundary captured blank space. Bytes rendered with
/// Image.memory are painted by Flutter itself and always capture.
///
/// Source order mirrors AdaptiveImage: external large cover first
/// (CORS-enabled, downloadable on web), then the stored URL. Any
/// failure simply omits the game; the card shows its fallback tile.
class ShareCoverLoader {
  ShareCoverLoader({
    http.Client? client,
    Future<String?> Function(String slug, String title)? resolveExternal,
  }) : _client = client ?? http.Client(),
       _resolveExternal = resolveExternal;

  final http.Client _client;
  final Future<String?> Function(String slug, String title)? _resolveExternal;

  Future<Map<String, Uint8List>> load(List<Game> games) async {
    final entries = await Future.wait(games.map(_loadOne));
    return {
      for (final e in entries)
        if (e != null) e.key: e.value,
    };
  }

  Future<MapEntry<String, Uint8List>?> _loadOne(Game game) async {
    for (final url in await _candidateUrls(game)) {
      try {
        if (url.startsWith('data:')) {
          final bytes = base64Decode(url.split(',').last);
          if (bytes.isNotEmpty) return MapEntry(game.id, bytes);
          continue;
        }
        final response = await _client
            .get(Uri.parse(url))
            .timeout(const Duration(seconds: 8));
        if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
          return MapEntry(game.id, response.bodyBytes);
        }
      } catch (_) {
        // Try the next candidate; fallback tile covers total failure.
      }
    }
    return null;
  }

  Future<List<String>> _candidateUrls(Game game) async {
    final urls = <String>[];
    final slug = (game.catalogSlug == null || game.catalogSlug!.isEmpty)
        ? ExternalCoverService.slugify(game.title)
        : game.catalogSlug!;
    if (slug.isNotEmpty) {
      try {
        final external =
            await (_resolveExternal ?? ExternalCoverService.instance.resolve)(
              slug,
              game.title,
            ).timeout(const Duration(seconds: 8));
        if (external != null && external.isNotEmpty) urls.add(external);
      } catch (_) {}
    }
    final stored = game.imagePath;
    if (stored != null && isRemoteImagePath(stored)) {
      final canonical = AdaptiveImage.canonicalCoverUrl(stored);
      if (canonical != null && !urls.contains(canonical)) urls.add(canonical);
    }
    return urls;
  }
}
