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

  /// Community complexity average, 1 (light) to 5 (heavy), when the
  /// detail endpoint has the `comunidade.vl_complexidade` poll.
  final double? complexity;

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
    this.complexity,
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
    complexity: detail.complexity ?? complexity,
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

/// Account returned by `GET /me`.
class LudopediaUser {
  final int? id;
  final String name;
  final String? thumbUrl;

  const LudopediaUser({this.id, required this.name, this.thumbUrl});
}

class LudopediaMeResult {
  final LudopediaStatus status;
  final LudopediaUser? user;

  const LudopediaMeResult(this.status, {this.user});

  bool get isOk => status == LudopediaStatus.ok && user != null;
}

/// Outcome of `POST /partidas`.
class LudopediaPlayResult {
  final LudopediaStatus status;

  /// `id_partida` returned by Ludopedia when present.
  final int? id;

  const LudopediaPlayResult(this.status, {this.id});

  bool get isOk => status == LudopediaStatus.ok;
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
    200 || 201 => LudopediaStatus.ok,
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

  /// GET /me: the account that owns [token]. Used when saving the
  /// token to validate it and fill an empty app user name.
  Future<LudopediaMeResult> me(String token) async {
    if (token.trim().isEmpty) {
      return const LudopediaMeResult(LudopediaStatus.unauthorized);
    }
    final uri = Uri.parse('$_baseUrl/me');
    try {
      final response = await _client
          .get(uri, headers: _headers(token))
          .timeout(_timeout);
      final status = _statusFor(response.statusCode);
      if (status != LudopediaStatus.ok) {
        return LudopediaMeResult(status);
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map) {
        return const LudopediaMeResult(LudopediaStatus.badResponse);
      }
      var map = decoded;
      final inner = map['usuario'] ?? map['user'] ?? map['data'];
      if (inner is Map) map = inner;
      final name = _asText(
        map['usuario'] ??
            map['nome'] ??
            map['name'] ??
            map['login'] ??
            map['username'],
      );
      if (name == null) {
        return const LudopediaMeResult(LudopediaStatus.badResponse);
      }
      return LudopediaMeResult(
        LudopediaStatus.ok,
        user: LudopediaUser(
          id: _asInt(map['id_usuario'] ?? map['id']),
          name: name,
          thumbUrl: _asText(map['thumb'] ?? map['imagem'] ?? map['image']),
        ),
      );
    } on FormatException {
      return const LudopediaMeResult(LudopediaStatus.badResponse);
    } catch (_) {
      return const LudopediaMeResult(LudopediaStatus.networkError);
    }
  }

  /// POST /partidas: registers a new play. The payload must include
  /// `id_partida: 0` and the logged user in `jogadores`; callers are
  /// responsible for building it (see `LudopediaPlaySyncService`).
  Future<LudopediaPlayResult> createPlay(
    String token,
    Map<String, dynamic> play,
  ) async {
    if (token.trim().isEmpty) {
      return const LudopediaPlayResult(LudopediaStatus.unauthorized);
    }
    final uri = Uri.parse('$_baseUrl/partidas');
    try {
      final response = await _client
          .post(
            uri,
            headers: {..._headers(token), 'Content-Type': 'application/json'},
            body: jsonEncode(play),
          )
          .timeout(_timeout);
      final status = _statusFor(response.statusCode);
      if (status != LudopediaStatus.ok) {
        return LudopediaPlayResult(status);
      }
      final body = response.body.trim();
      if (body.isEmpty) {
        return const LudopediaPlayResult(LudopediaStatus.ok);
      }
      final decoded = jsonDecode(body);
      if (decoded is Map) {
        final inner = decoded['partida'];
        final map = inner is Map ? inner : decoded;
        return LudopediaPlayResult(
          LudopediaStatus.ok,
          id: _asInt(map['id_partida'] ?? map['id']),
        );
      }
      return const LudopediaPlayResult(LudopediaStatus.badResponse);
    } on FormatException {
      return const LudopediaPlayResult(LudopediaStatus.badResponse);
    } catch (_) {
      return const LudopediaPlayResult(LudopediaStatus.networkError);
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
        map['nm_original'] ??
            map['nome_original'] ??
            map['nome_original_jogo'] ??
            map['original_name'],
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
        map['vl_tempo_jogo'] ??
            map['tempo_jogo'] ??
            map['tempo'] ??
            map['duracao'] ??
            map['play_time'],
      ),
      year: _asInt(
        map['ano_publicacao'] ??
            map['ano_nacional'] ??
            map['ano_lancamento'] ??
            map['ano'] ??
            map['year'],
      ),
      minAge: _asInt(
        map['idade_minima'] ??
            map['idade_min'] ??
            map['idade'] ??
            map['min_age'],
      ),
      designer: _asText(
        map['designers'] ?? map['designer'] ?? map['autor'] ?? map['criador'],
      ),
      publisher: _asText(map['editora'] ?? map['publisher']),
      category: _asText(
        map['categorias'] ?? map['categoria'] ?? map['category'],
      ),
      complexity:
          _asDouble(
            map['comunidade'] is Map
                ? (map['comunidade'] as Map)['vl_complexidade']
                : null,
          ) ??
          _asDouble(map['vl_complexidade'] ?? map['complexidade']),
    );
  }

  static double? _asDouble(Object? value) {
    if (value is num) return value.toDouble();
    if (value is String) {
      final text = value.trim().replaceAll(',', '.');
      if (text.isEmpty) return null;
      return double.tryParse(text);
    }
    return null;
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
      return _asText(
        value['nome'] ??
            value['nm'] ??
            value['name'] ??
            value['nm_categoria'] ??
            value['nm_mecanica'] ??
            value['nm_tema'] ??
            value['nm_profissional'],
      );
    }
    return null;
  }
}
