import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

import 'tutorial_search.dart';

/// One YouTube tutorial video returned by the public search page.
class TutorialVideo {
  final String id;
  final String title;
  final String channel;
  final String duration;

  const TutorialVideo({
    required this.id,
    required this.title,
    required this.channel,
    this.duration = '',
  });

  /// Medium 16:9 thumbnail served by YouTube's image CDN.
  String get thumbnailUrl => 'https://i.ytimg.com/vi/$id/mqdefault.jpg';

  Uri get watchUri => TutorialSearch.watch(id);

  @override
  bool operator ==(Object other) =>
      other is TutorialVideo &&
      other.id == id &&
      other.title == title &&
      other.channel == channel &&
      other.duration == duration;

  @override
  int get hashCode => Object.hash(id, title, channel, duration);
}

/// Raised when the YouTube search page cannot be fetched or understood.
class TutorialVideoException implements Exception {
  final String reason;

  const TutorialVideoException(this.reason);

  @override
  String toString() => 'TutorialVideoException($reason)';
}

/// Searches for tutorial videos without an API key.
///
/// YouTube's official Data API needs a key and has a tiny shared quota.
/// On native platforms this service reads the same public HTML results
/// page a browser requests and extracts the video cards
/// (`videoRenderer` / `videoWithContextRenderer`).
///
/// In a web browser that request is dead on arrival: youtube.com sends
/// no CORS headers, so the fetch always fails even with a working
/// connection (the "no internet" card Renato saw on the web build).
/// The web build therefore queries public Invidious instances instead
/// — their `/api/v1/search` JSON API answers with
/// `Access-Control-Allow-Origin: *`. Instances are tried in order
/// until one answers with videos.
///
/// It is best-effort either way: callers must keep a working "search
/// on YouTube" fallback for offline use, page changes, or every
/// instance being down.
class TutorialVideoService {
  TutorialVideoService({
    http.Client? client,
    this.timeout = const Duration(seconds: 10),
    bool? isWeb,
    List<String>? invidiousInstances,
  }) : _client = client ?? http.Client(),
       _isWeb = isWeb ?? kIsWeb,
       _invidiousInstances = invidiousInstances ?? defaultInvidiousInstances;

  static const String _userAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) '
      'AppleWebKit/537.36 (KHTML, like Gecko) '
      'Chrome/131.0.0.0 Safari/537.36';

  /// Public Invidious instances with CORS enabled on the API, tried in
  /// order on web. Kept short on purpose: each dead instance costs one
  /// [timeout] before the fallback card shows.
  static const List<String> defaultInvidiousInstances = [
    'https://inv.nadeko.net',
    'https://invidious.flokinet.to',
    'https://invidious.nerdvpn.de',
  ];

  final http.Client _client;
  final Duration timeout;
  final bool _isWeb;
  final List<String> _invidiousInstances;

  /// Fetches up to [limit] tutorial videos for [title] in [languageCode].
  Future<List<TutorialVideo>> searchVideos(
    String title,
    String languageCode, {
    int limit = 8,
  }) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return const [];
    if (_isWeb) {
      return _searchViaInvidious(trimmed, languageCode, limit: limit);
    }
    final uri = TutorialSearch.youtube(trimmed, languageCode);

    http.Response response;
    try {
      response = await _client
          .get(
            uri,
            headers: {
              'User-Agent': _userAgent,
              'Accept-Language': TutorialSearch.acceptLanguage(languageCode),
              'Cookie': 'CONSENT=YES+cb; SOCS=CAI',
            },
          )
          .timeout(timeout);
    } on TimeoutException {
      throw const TutorialVideoException('timeout');
    } catch (error) {
      throw TutorialVideoException('network: $error');
    }

    if (response.statusCode != 200) {
      throw TutorialVideoException('HTTP ${response.statusCode}');
    }

    final html = utf8.decode(response.bodyBytes, allowMalformed: true);
    final videos = parseVideos(html, limit: limit);
    if (videos.isEmpty) {
      throw const TutorialVideoException('no videos found');
    }
    return videos;
  }

  /// Web path: query public Invidious instances (CORS-enabled JSON
  /// API) in order until one returns videos.
  Future<List<TutorialVideo>> _searchViaInvidious(
    String title,
    String languageCode, {
    required int limit,
  }) async {
    final query = TutorialSearch.searchQuery(title, languageCode);
    Object? lastError;
    for (final instance in _invidiousInstances) {
      final uri = Uri.parse('$instance/api/v1/search').replace(
        queryParameters: {
          'q': query,
          'type': 'video',
          'hl': TutorialSearch.interfaceLanguage(languageCode),
        },
      );
      try {
        final response = await _client.get(uri).timeout(timeout);
        if (response.statusCode != 200) {
          lastError = 'HTTP ${response.statusCode} from $instance';
          continue;
        }
        final videos = parseInvidiousVideos(
          utf8.decode(response.bodyBytes, allowMalformed: true),
          limit: limit,
        );
        if (videos.isNotEmpty) return videos;
        lastError = 'no videos found at $instance';
      } on TimeoutException {
        lastError = 'timeout at $instance';
      } catch (error) {
        lastError = 'network: $error';
      }
    }
    throw TutorialVideoException('$lastError');
  }

  /// Extracts videos from an Invidious `/api/v1/search` JSON response.
  static List<TutorialVideo> parseInvidiousVideos(
    String body, {
    int limit = 8,
  }) {
    if (limit <= 0) return const [];
    final data = _tryJsonDecode(body);
    if (data is! List) return const [];

    final videos = <TutorialVideo>[];
    final seenIds = <String>{};
    for (final item in data) {
      if (videos.length >= limit) break;
      if (item is! Map) continue;
      if (item['type'] != 'video') continue;
      final id = _stringValue(item['videoId']);
      final title = _stringValue(item['title']);
      if (id == null || title == null || !seenIds.add(id)) continue;
      videos.add(
        TutorialVideo(
          id: id,
          title: _decodeEntities(title),
          channel: _decodeEntities(_stringValue(item['author']) ?? ''),
          duration: _formatDuration(item['lengthSeconds']),
        ),
      );
    }
    return videos;
  }

  static String _formatDuration(Object? lengthSeconds) {
    if (lengthSeconds is! num || lengthSeconds <= 0) return '';
    final total = lengthSeconds.toInt();
    final hours = total ~/ 3600;
    final minutes = (total % 3600) ~/ 60;
    final seconds = (total % 60).toString().padLeft(2, '0');
    if (hours > 0) {
      return '$hours:${minutes.toString().padLeft(2, '0')}:$seconds';
    }
    return '$minutes:$seconds';
  }

  /// Extracts video cards from a YouTube results HTML page.
  static List<TutorialVideo> parseVideos(String html, {int limit = 8}) {
    if (limit <= 0) return const [];
    final data = _extractInitialData(html);
    if (data == null) return const [];

    final videos = <TutorialVideo>[];
    final seenIds = <String>{};

    bool visit(Object? node) {
      if (videos.length >= limit) return true;
      if (node is List) {
        for (final item in node) {
          if (visit(item)) return true;
        }
        return false;
      }
      if (node is Map) {
        for (final entry in node.entries) {
          if (videos.length >= limit) return true;
          final key = entry.key;
          final value = entry.value;
          if (key == 'videoRenderer' || key == 'videoWithContextRenderer') {
            final video = _videoFromRenderer(value);
            if (video != null && seenIds.add(video.id)) {
              videos.add(video);
              if (videos.length >= limit) return true;
            }
            continue;
          }
          if (visit(value)) return true;
        }
      }
      return false;
    }

    visit(data);
    return videos;
  }

  static Object? _extractInitialData(String html) {
    final marker = RegExp(
      r'''(?:var\s+ytInitialData|window(?:\[["']ytInitialData["']\]|\.ytInitialData))\s*=\s*''',
    );
    final match = marker.firstMatch(html);
    if (match == null) return null;

    var index = match.end;
    if (html.startsWith('JSON.parse(', index)) {
      index += 'JSON.parse('.length;
    }
    if (index >= html.length) return null;

    final first = html[index];
    if (first == '{') {
      final end = _matchingBrace(html, index);
      if (end == null) return null;
      return _tryJsonDecode(html.substring(index, end + 1));
    }
    if (first == "'" || first == '"') {
      final end = _closingQuote(html, index);
      if (end == null) return null;
      final decoded = _decodeJsString(html.substring(index + 1, end));
      return _tryJsonDecode(decoded);
    }
    return null;
  }

  static Object? _tryJsonDecode(String source) {
    try {
      return jsonDecode(source);
    } catch (_) {
      return null;
    }
  }

  static int? _matchingBrace(String source, int start) {
    var depth = 0;
    var inString = false;
    var escaped = false;
    for (var i = start; i < source.length; i++) {
      final char = source[i];
      if (inString) {
        if (escaped) {
          escaped = false;
        } else if (char == r'\') {
          escaped = true;
        } else if (char == '"') {
          inString = false;
        }
        continue;
      }
      if (char == '"') {
        inString = true;
      } else if (char == '{') {
        depth++;
      } else if (char == '}') {
        depth--;
        if (depth == 0) return i;
      }
    }
    return null;
  }

  static int? _closingQuote(String source, int start) {
    final quote = source[start];
    var escaped = false;
    for (var i = start + 1; i < source.length; i++) {
      final char = source[i];
      if (escaped) {
        escaped = false;
        continue;
      }
      if (char == r'\') {
        escaped = true;
        continue;
      }
      if (char == quote) return i;
    }
    return null;
  }

  static String _decodeJsString(String raw) {
    final buffer = StringBuffer();
    for (var i = 0; i < raw.length; i++) {
      final code = raw.codeUnitAt(i);
      if (code != 0x5C || i + 1 >= raw.length) {
        buffer.writeCharCode(code);
        continue;
      }
      final next = raw[i + 1];
      if (next == 'x' && i + 3 < raw.length) {
        final value = int.tryParse(raw.substring(i + 2, i + 4), radix: 16);
        if (value != null) {
          buffer.writeCharCode(value);
          i += 3;
          continue;
        }
      } else if (next == 'u') {
        if (i + 2 < raw.length && raw[i + 2] == '{') {
          final close = raw.indexOf('}', i + 3);
          if (close != -1) {
            final value = int.tryParse(raw.substring(i + 3, close), radix: 16);
            if (value != null) {
              buffer.write(String.fromCharCodes([value]));
              i = close;
              continue;
            }
          }
        } else if (i + 5 < raw.length) {
          final value = int.tryParse(raw.substring(i + 2, i + 6), radix: 16);
          if (value != null) {
            buffer.writeCharCode(value);
            i += 5;
            continue;
          }
        }
      } else if (next == 'n') {
        buffer.write('\n');
        i += 1;
        continue;
      } else if (next == 'r') {
        buffer.write('\r');
        i += 1;
        continue;
      } else if (next == 't') {
        buffer.write('\t');
        i += 1;
        continue;
      } else if (next == 'b') {
        buffer.write('\b');
        i += 1;
        continue;
      } else if (next == 'f') {
        buffer.write('\f');
        i += 1;
        continue;
      } else if (next == r'\' || next == "'" || next == '"' || next == '/') {
        buffer.write(next);
        i += 1;
        continue;
      } else if (next == '\n') {
        i += 1;
        continue;
      } else if (next == '\r') {
        i += 1;
        if (i + 1 < raw.length && raw[i + 1] == '\n') i += 1;
        continue;
      }
      buffer.write(next);
      i += 1;
    }
    return buffer.toString();
  }

  static TutorialVideo? _videoFromRenderer(Object? raw) {
    if (raw is! Map) return null;
    final renderer = raw.cast<String, Object?>();

    var id = _stringValue(renderer['videoId']);
    if (id == null || id.isEmpty) {
      final navigation = renderer['navigationEndpoint'];
      if (navigation is Map) {
        final watch = navigation['watchEndpoint'];
        if (watch is Map) id = _stringValue(watch['videoId']);
      }
    }
    if (id == null || id.isEmpty) return null;

    final title = _textValue(renderer['title'] ?? renderer['headline']);
    if (title == null || title.isEmpty) return null;

    final channel =
        _textValue(
          renderer['ownerText'] ??
              renderer['longBylineText'] ??
              renderer['shortBylineText'],
        ) ??
        '';
    final duration = _textValue(renderer['lengthText']) ?? '';

    return TutorialVideo(
      id: id,
      title: _decodeEntities(title),
      channel: _decodeEntities(channel),
      duration: _decodeEntities(duration),
    );
  }

  static String? _stringValue(Object? value) {
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static String? _textValue(Object? value) {
    if (value is String) return _stringValue(value);
    if (value is Map) {
      final simple = _stringValue(value['simpleText']);
      if (simple != null) return simple;
      final content = _stringValue(value['content']);
      if (content != null) return content;
      final runs = value['runs'];
      if (runs is List) {
        final text = runs
            .whereType<Map>()
            .map((run) => run['text'])
            .whereType<String>()
            .join();
        if (text.isNotEmpty) return text;
      }
    }
    return null;
  }

  static String _decodeEntities(String input) {
    if (!input.contains('&')) return input;
    const named = {
      'amp': '&',
      'quot': '"',
      'apos': "'",
      'lt': '<',
      'gt': '>',
      'nbsp': ' ',
    };
    return input.replaceAllMapped(
      RegExp(r'&(#x[0-9a-fA-F]+|#\d+|[a-zA-Z]+);'),
      (match) {
        final entity = match[1]!;
        if (entity.startsWith('#x') || entity.startsWith('#X')) {
          final value = int.tryParse(entity.substring(2), radix: 16);
          return value == null ? match[0]! : String.fromCharCodes([value]);
        }
        if (entity.startsWith('#')) {
          final value = int.tryParse(entity.substring(1));
          return value == null ? match[0]! : String.fromCharCodes([value]);
        }
        return named[entity] ?? match[0]!;
      },
    );
  }
}
