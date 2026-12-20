import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/i18n/app_localizations.dart';
import '../models/game.dart';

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
