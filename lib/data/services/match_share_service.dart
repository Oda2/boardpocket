import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:http/http.dart' as http;
import 'package:share_plus/share_plus.dart';

import '../../core/i18n/app_localizations.dart';
import '../models/game.dart';
import '../models/score_session.dart';
import 'cover_storage_service.dart';
import 'external_cover_service.dart';
import 'platform_files.dart';
import 'score_engine.dart';

/// One row of the shareable match result: a player or a team/group.
class MatchShareEntry {
  final String key;
  final List<String> playerIds;
  final String name;
  final int score;
  final int placement;
  final bool isWinner;
  final String? avatar;

  const MatchShareEntry({
    required this.key,
    required this.playerIds,
    required this.name,
    required this.score,
    required this.placement,
    required this.isWinner,
    this.avatar,
  });

  String get firstPlayerId => playerIds.isEmpty ? '' : playerIds.first;
}

/// Pure snapshot of a finished match used by the photo card and reel.
class MatchShareData {
  final String gameTitle;
  final String? gameId;
  final String? gameImagePath;
  final String? catalogSlug;
  final DateTime playedAt;
  final int roundCount;
  final List<MatchShareEntry> standings;
  final List<MatchShareEntry> winners;
  final Map<String, String?> avatars;
  final int topScore;
  final int? margin;

  /// True when a tie at the top was settled by a random draw.
  final bool randomWinner;

  const MatchShareData({
    required this.gameTitle,
    this.gameId,
    this.gameImagePath,
    this.catalogSlug,
    required this.playedAt,
    required this.roundCount,
    required this.standings,
    required this.winners,
    required this.avatars,
    required this.topScore,
    this.margin,
    this.randomWinner = false,
  });

  factory MatchShareData.fromDetail(
    ScoreSessionDetail detail, {
    Map<String, String?> avatarsById = const {},
    Game? game,
  }) {
    final avatars = <String, String?>{
      for (final player in detail.players)
        player.playerId: avatarsById[player.playerId],
    };
    final entries = <MatchShareEntry>[];
    if (ScoreEngine.usesGroups(detail)) {
      final placements = ScoreEngine.groupPlacements(detail);
      for (final group in ScoreEngine.groupStandings(detail)) {
        if (!group.active) continue;
        final ids = [for (final player in group.players) player.playerId];
        entries.add(
          MatchShareEntry(
            key: group.key,
            playerIds: ids,
            name: group.players.map((player) => player.playerName).join(' & '),
            score: group.total,
            placement: placements[group.key] ?? 1,
            isWinner: placements[group.key] == 1,
            avatar: ids.isEmpty ? null : avatars[ids.first],
          ),
        );
      }
    } else {
      final standings = ScoreEngine.standings(detail);
      final placements = ScoreEngine.placements(detail);
      final totals = ScoreEngine.totals(detail);
      for (var i = 0; i < standings.length; i++) {
        final player = standings[i];
        if (ScoreEngine.isWithdrawn(player)) continue;
        final placement = placements[player.playerId] ?? i + 1;
        entries.add(
          MatchShareEntry(
            key: player.playerId,
            playerIds: [player.playerId],
            name: player.playerName,
            score: totals[player.playerId] ?? player.finalTotal ?? 0,
            placement: placement,
            isWinner: placement == 1,
            avatar: avatars[player.playerId],
          ),
        );
      }
    }
    final winners = entries.where((entry) => entry.isWinner).toList();
    final topScore = entries.isEmpty ? 0 : entries.first.score;
    int? margin;
    if (entries.length >= 2 && entries[0].score != entries[1].score) {
      margin = (entries[0].score - entries[1].score).abs();
    }
    final linkedGame = game;
    return MatchShareData(
      gameTitle: detail.session.gameTitle.trim().isEmpty
          ? 'Board game'
          : detail.session.gameTitle.trim(),
      gameId: detail.session.gameId,
      gameImagePath: linkedGame?.imagePath,
      catalogSlug: linkedGame?.catalogSlug,
      playedAt: detail.session.finishedAt ?? detail.session.startedAt,
      roundCount: detail.rounds.length,
      standings: List.unmodifiable(entries),
      winners: List.unmodifiable(winners),
      avatars: Map.unmodifiable(avatars),
      topScore: topScore,
      margin: margin,
      randomWinner: detail.session.tieBreak == 'random',
    );
  }

  String get winnerName => winners.map((entry) => entry.name).join(', ');
  bool get isTie => winners.length > 1;

  String shareText(AppLocalizations l10n) {
    if (randomWinner && !isTie) {
      return l10n.scoreShareCaptionRandom(winnerName, gameTitle, topScore);
    }
    if (isTie) {
      return l10n.scoreShareCaptionTie(winnerName, gameTitle, topScore);
    }
    return l10n.scoreShareCaption(winnerName, gameTitle, topScore);
  }
}

/// Decoded media (avatars + game cover) painted into the share surfaces.
class MatchMedia {
  final Map<String, Uint8List> avatarBytes;
  final Uint8List? coverBytes;

  const MatchMedia({this.avatarBytes = const {}, this.coverBytes});

  Uint8List? avatarFor(MatchShareEntry entry) =>
      avatarBytes[entry.firstPlayerId];
}

/// True for a short emoji avatar value (no path/URL characters).
bool isEmojiAvatarValue(String? value) {
  final trimmed = value?.trim() ?? '';
  if (trimmed.isEmpty) return false;
  if (trimmed.contains(RegExp(r'[/.:]'))) return false;
  return trimmed.runes.length <= 2;
}

/// Loads the winner photo, player avatars and game cover into bytes so
/// RepaintBoundary capture works on every platform (including web).
abstract class MatchMediaSource {
  Future<MatchMedia> load(MatchShareData data, {Game? game});
}

class MatchMediaLoader implements MatchMediaSource {
  MatchMediaLoader({
    http.Client? client,
    this.resolveExternal,
    this.documentStorage,
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final Future<String?> Function(String slug, String title)? resolveExternal;
  final CoverStorageService? documentStorage;
  bool _closed = false;

  void close() {
    _closed = true;
    _client.close();
  }

  @override
  Future<MatchMedia> load(MatchShareData data, {Game? game}) async {
    final avatarBytes = <String, Uint8List>{};
    final loadedValues = <String, Uint8List?>{};
    for (final entry in data.standings) {
      for (final playerId in entry.playerIds) {
        final value = data.avatars[playerId]?.trim();
        if (value == null || value.isEmpty || isEmojiAvatarValue(value)) {
          continue;
        }
        Uint8List? bytes;
        if (loadedValues.containsKey(value)) {
          bytes = loadedValues[value];
        } else {
          bytes = await _loadBytes(value);
          loadedValues[value] = bytes;
        }
        if (bytes != null && bytes.isNotEmpty) avatarBytes[playerId] = bytes;
      }
    }

    final cover = await _loadCover(data, game);
    return MatchMedia(avatarBytes: avatarBytes, coverBytes: cover);
  }

  Future<Uint8List?> _loadCover(MatchShareData data, Game? game) async {
    final imagePath = (game?.imagePath ?? data.gameImagePath)?.trim();
    final stored = (imagePath == null || imagePath.isEmpty) ? null : imagePath;
    final storedInline =
        stored != null &&
        (stored.startsWith('data:') ||
            !(stored.startsWith('http://') || stored.startsWith('https://')));
    final candidates = <String>[];
    void add(String? value) {
      final trimmed = value?.trim();
      if (trimmed == null || trimmed.isEmpty) return;
      if (!candidates.contains(trimmed)) candidates.add(trimmed);
    }

    // Inline/local covers need no network and win immediately.
    if (storedInline) add(stored);

    // On web the catalog CDN has no CORS headers, so the CORS-enabled
    // external cover comes first for remote URLs (same policy as
    // ShareCoverLoader). Native still benefits from the larger art.
    if (!storedInline && (game != null || data.catalogSlug != null)) {
      final title = game?.title ?? data.gameTitle;
      final slugValue = (game?.catalogSlug ?? data.catalogSlug)?.trim();
      final slug = (slugValue == null || slugValue.isEmpty)
          ? ExternalCoverService.slugify(title)
          : slugValue;
      if (slug.isNotEmpty) {
        try {
          final url =
              await (resolveExternal ?? ExternalCoverService.instance.resolve)(
                slug,
                title,
              ).timeout(const Duration(seconds: 8));
          add(url);
        } catch (_) {
          // No external cover: fall through to the stored URL.
        }
      }
    }

    if (!storedInline) {
      if (stored != null) {
        add(
          stored.startsWith('http://')
              ? 'https://${stored.substring(7)}'
              : stored,
        );
      }
    } else if (game != null || data.catalogSlug != null) {
      // Inline source failed/unreadable: try the external cover.
      final title = game?.title ?? data.gameTitle;
      final slugValue = (game?.catalogSlug ?? data.catalogSlug)?.trim();
      final slug = (slugValue == null || slugValue.isEmpty)
          ? ExternalCoverService.slugify(title)
          : slugValue;
      if (slug.isNotEmpty) {
        try {
          final url =
              await (resolveExternal ?? ExternalCoverService.instance.resolve)(
                slug,
                title,
              ).timeout(const Duration(seconds: 8));
          add(url);
        } catch (_) {}
      }
    }

    // Browser fallback for hosts without CORS headers (e.g. catalog GCS
    // thumbnails): a public image proxy returns bytes with CORS `*`.
    if (kIsWeb) {
      for (final candidate in List<String>.from(candidates)) {
        if (candidate.startsWith('http://') ||
            candidate.startsWith('https://')) {
          add(
            'https://images.weserv.nl/?url=${Uri.encodeComponent(candidate)}',
          );
        }
      }
    }

    for (final candidate in candidates) {
      final bytes = await _loadBytes(candidate);
      if (bytes != null && bytes.isNotEmpty) return bytes;
    }
    return null;
  }

  Future<Uint8List?> _loadBytes(String value) async {
    try {
      if (value.startsWith('data:')) {
        final comma = value.indexOf(',');
        if (comma < 0) return null;
        final bytes = base64Decode(value.substring(comma + 1));
        return bytes.isEmpty ? null : bytes;
      }
      if (value.startsWith('http://') || value.startsWith('https://')) {
        if (_closed) return null;
        final response = await _client
            .get(Uri.parse(value))
            .timeout(const Duration(seconds: 8));
        if (response.statusCode != 200 || response.bodyBytes.isEmpty) {
          return null;
        }
        return response.bodyBytes;
      }
      if (CoverStorageService.isRelativeImagePath(value)) {
        if (kIsWeb) return null;
        final resolved = await (documentStorage ?? CoverStorageService())
            .resolveRelativeImage(value);
        if (resolved == null) return null;
        final bytes = await readBytesFile(resolved);
        return bytes == null || bytes.isEmpty
            ? null
            : Uint8List.fromList(bytes);
      }
      if (kIsWeb) return null;
      final bytes = await readBytesFile(value);
      return bytes == null || bytes.isEmpty ? null : Uint8List.fromList(bytes);
    } catch (_) {
      return null;
    }
  }
}

/// Seam over share_plus + clipboard for the match share sheet.
abstract class MatchShareGateway {
  Future<void> shareFile({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
    required String text,
    required String subject,
  });

  Future<void> copyText(String text);
}

class SharePlusMatchGateway implements MatchShareGateway {
  const SharePlusMatchGateway();

  @override
  Future<void> shareFile({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
    required String text,
    required String subject,
  }) async {
    final result = await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(bytes, name: fileName, mimeType: mimeType)],
        // XFile.fromData ignores `name` outside the web unless the
        // override is passed; without it Android/iOS receive an
        // unnamed temp file and Instagram/TikTok may not accept it.
        fileNameOverrides: [fileName],
        text: text,
        title: subject,
        subject: subject,
      ),
    );
    // The web implementation returns `unavailable` both after a
    // successful navigator.share() and after its download fallback,
    // so only native platforms should treat it as a hard failure.
    if (result.status == ShareResultStatus.unavailable && !kIsWeb) {
      throw StateError('File sharing unavailable on this platform');
    }
  }

  @override
  Future<void> copyText(String text) =>
      Clipboard.setData(ClipboardData(text: text));
}
