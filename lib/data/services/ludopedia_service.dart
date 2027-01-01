import 'dart:convert';

import 'package:http/http.dart' as http;

/// One game as reported by the Ludopedia API (summary or detail).
///
/// The search endpoint documents only id/name/original/thumb/link;
/// the detail payload is not fully documented in the screenshots we
/// have, so every extra field is parsed tolerantly from several
/// plausible key spellings and stays null when absent.
class LudopediaGame {
  final int id;
  final String name;
  final String? originalName;
  final String? thumbUrl;
  final String? link;
  final String? description;
  final int? minPlayers;
  final int? maxPlayers;
  final int? playTimeMinutes;
  final int? year;
  final int? minAge;
  final String? designer;
  final String? publisher;
  final String? category;

  const LudopediaGame({
    required this.id,
    required this.name,
    this.originalName,
    this.thumbUrl,
    this.link,
    this.description,
    this.minPlayers,
    this.maxPlayers,
    this.playTimeMinutes,
    this.year,
    this.minAge,
    this.designer,
    this.publisher,
    this.category,
  });

  LudopediaGame mergedWith(LudopediaGame detail) => LudopediaGame(
    id: id,
    name: detail.name.isNotEmpty ? detail.name : name,
    originalName: detail.originalName ?? originalName,
    thumbUrl: detail.thumbUrl ?? thumbUrl,
    link: detail.link ?? link,
    description: detail.description ?? description,
    minPlayers: detail.minPlayers ?? minPlayers,
    maxPlayers: detail.maxPlayers ?? maxPlayers,
    playTimeMinutes: detail.playTimeMinutes ?? playTimeMinutes,
    year: detail.year ?? year,
    minAge: detail.minAge ?? minAge,
    designer: detail.designer ?? designer,
    publisher: detail.publisher ?? publisher,
    category: detail.category ?? category,
  );
}

enum LudopediaStatus {
  ok,

  /// 401: token missing/invalid/expired.
  unauthorized,

  /// 403: token valid but without permission for this resource.
  forbidden,

  /// Offline, timeout, DNS, 5xx or any other transport failure.
  networkError,

  /// Answered, but the body was not the documented JSON shape.
  badResponse,
}

class LudopediaSearchResult {
  final LudopediaStatus status;
  final List<LudopediaGame> games;
  final int total;

  const LudopediaSearchResult(
    this.status, {
    this.games = const [],
    this.total = 0,
  });

  bool get isOk => status == LudopediaStatus.ok;
}

class LudopediaDetailResult {
  final LudopediaStatus status;
  final LudopediaGame? game;

  const LudopediaDetailResult(this.status, {this.game});

  bool get isOk => status == LudopediaStatus.ok && game != null;
}

/// Client for the Ludopedia API (https://ludopedia.com.br/api/v1/).
///
/// Auth is OAuth 2.0: the user registers an app at
/// ludopedia.com.br/aplicativos and pastes its access_token in
/// Settings. The token is never embedded in the app and never sent
/// anywhere except ludopedia.com.br. Without a token this service
/// is simply not called and the offline catalog behaves as before.
///
/// Never throws: every failure collapses to a [LudopediaStatus] so
/// the UI can say honestly what happened (bad token vs offline).
class LudopediaService {
  static const String baseUrl = 'https://ludopedia.com.br/api/v1';
  static const Duration _timeout = Duration(seconds: 10);

  final http.Client _client;
  final String _baseUrl;

  LudopediaService({http.Client? client, this._baseUrl = baseUrl})
    : _client = client ?? http.Client();

  Map<String, String> _headers(String token) => {
    'Authorization': 'Bearer ${token.trim()}',
    'Accept': 'application/json',
  };

  static LudopediaStatus _statusFor(int code) => switch (code) {
    200 => LudopediaStatus.ok,
    401 => LudopediaStatus.unauthorized,
    403 => LudopediaStatus.forbidden,
    _ => LudopediaStatus.networkError,
  };

  /// GET /jogos?search=&tp_jogo=b|e&id_jogo_base=&page=
  Future<LudopediaSearchResult> search(
    String token,
    String query, {
    String? type,
    int? baseGameId,
    int page = 1,
  }) async {
    if (token.trim().isEmpty) {
      return const LudopediaSearchResult(LudopediaStatus.unauthorized);
    }
    final uri = Uri.parse('$_baseUrl/jogos').replace(
      queryParameters: {
        'search': query.trim(),
        if (type != null && type.isNotEmpty) 'tp_jogo': type,
        if (baseGameId != null) 'id_jogo_base': '$baseGameId',
        'page': '$page',
      },
    );
    try {
      final response = await _client
          .get(uri, headers: _headers(token))
          .timeout(_timeout);
      final status = _statusFor(response.statusCode);
      if (status != LudopediaStatus.ok) {
        return LudopediaSearchResult(status);
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map) {
        return const LudopediaSearchResult(LudopediaStatus.badResponse);
      }
      final rawList = decoded['jogos'] ?? decoded['data'] ?? decoded['items'];
      if (rawList is! List) {
        return const LudopediaSearchResult(LudopediaStatus.badResponse);
      }
      final games = <LudopediaGame>[];
      for (final raw in rawList) {
        final game = parseGame(raw);
        if (game != null) games.add(game);
      }
      final total = _asInt(decoded['total']) ?? games.length;
      return LudopediaSearchResult(
        LudopediaStatus.ok,
        games: games,
        total: total,
      );
    } on FormatException {
      return const LudopediaSearchResult(LudopediaStatus.badResponse);
    } catch (_) {
      return const LudopediaSearchResult(LudopediaStatus.networkError);
    }
  }

  /// GET /jogos/{id_jogo}
  Future<LudopediaDetailResult> detail(String token, int id) async {
    if (token.trim().isEmpty) {
      return const LudopediaDetailResult(LudopediaStatus.unauthorized);
    }
    final uri = Uri.parse('$_baseUrl/jogos/$id');
    try {
      final response = await _client
          .get(uri, headers: _headers(token))
          .timeout(_timeout);
      final status = _statusFor(response.statusCode);
      if (status != LudopediaStatus.ok) {
        return LudopediaDetailResult(status);
      }
      final decoded = jsonDecode(response.body);
      final game = parseGame(decoded, fallbackId: id);
      if (game == null) {
        return const LudopediaDetailResult(LudopediaStatus.badResponse);
      }
      return LudopediaDetailResult(LudopediaStatus.ok, game: game);
    } on FormatException {
      return const LudopediaDetailResult(LudopediaStatus.badResponse);
    } catch (_) {
      return const LudopediaDetailResult(LudopediaStatus.networkError);
    }
  }

  /// Tolerant parser for summary and detail payloads. Detail may be
  /// the game map itself or wrapped in `jogo`/`data`.
  static LudopediaGame? parseGame(Object? raw, {int? fallbackId}) {
    if (raw is! Map) return null;
    var map = raw;
    for (final key in const ['jogo', 'data', 'item']) {
      final inner = map[key];
      if (inner is Map &&
          (inner.containsKey('id_jogo') ||
              inner.containsKey('nm_jogo') ||
              inner.containsKey('nome'))) {
        map = inner;
        break;
      }
    }
    final id = _asInt(map['id_jogo'] ?? map['id']) ?? fallbackId;
    final name = _asText(
      map['nm_jogo'] ?? map['nome'] ?? map['name'] ?? map['title'],
    );
    if (id == null || name == null) return null;
    return LudopediaGame(
      id: id,
      name: name,
      originalName: _asText(
        map['nm_original'] ?? map['nome_original'] ?? map['original_name'],
      ),
      thumbUrl: _asText(
        map['thumb'] ?? map['imagem'] ?? map['capa'] ?? map['image'],
      ),
      link: _asText(map['link'] ?? map['url']),
      description: _asText(
        map['descricao'] ??
            map['descrição'] ??
            map['sinopse'] ??
            map['description'],
      ),
      minPlayers: _asInt(
        map['qt_jogadores_min'] ??
            map['min_jogadores'] ??
            map['jogadores_min'] ??
            map['min_players'],
      ),
      maxPlayers: _asInt(
        map['qt_jogadores_max'] ??
            map['max_jogadores'] ??
            map['jogadores_max'] ??
            map['max_players'],
      ),
      playTimeMinutes: _asMinutes(
        map['tempo_jogo'] ?? map['tempo'] ?? map['duracao'] ?? map['play_time'],
      ),
      year: _asInt(map['ano_lancamento'] ?? map['ano'] ?? map['year']),
      minAge: _asInt(map['idade_min'] ?? map['idade'] ?? map['min_age']),
      designer: _asText(map['designer'] ?? map['autor'] ?? map['criador']),
      publisher: _asText(map['editora'] ?? map['publisher']),
      category: _asText(map['categoria'] ?? map['category']),
    );
  }

  static int? _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) {
      final match = RegExp(r'-?\d+').firstMatch(value);
      if (match != null) return int.tryParse(match.group(0)!);
    }
    return null;
  }

  /// Play time may arrive as minutes (int), "90", "90 min" or a
  /// range "60-90"; the upper end is the useful planning number.
  static int? _asMinutes(Object? value) {
    if (value is num) return value.toInt();
    if (value is String) {
      final numbers = RegExp(r'\d+')
          .allMatches(value)
          .map((m) => int.parse(m.group(0)!))
          .toList();
      if (numbers.isEmpty) return null;
      var minutes = numbers.last;
      if (value.toLowerCase().contains('h') && minutes <= 12) {
        minutes *= 60;
      }
      return minutes;
    }
    return null;
  }

  static String? _asText(Object? value) {
    if (value is String) {
      final text = value.trim();
      return text.isEmpty ? null : text;
    }
    if (value is List) {
      final parts = value
          .map(_asText)
          .whereType<String>()
          .toList(growable: false);
      return parts.isEmpty ? null : parts.join(', ');
    }
    if (value is Map) {
      return _asText(value['nome'] ?? value['nm'] ?? value['name']);
    }
    return null;
  }
}
