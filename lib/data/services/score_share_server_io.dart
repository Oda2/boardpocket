import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../models/score_session.dart';
import 'score_share_server_types.dart';
import 'score_share_snapshot.dart';

/// Hosts a tiny HTTP page on the local network so guests on the
/// same Wi-Fi/hotspot can follow the score in a browser without
/// installing the app or using the internet: standings with
/// avatars, the cumulative evolution chart (inline SVG, no external
/// assets) and round history, all updated live.
///
/// Routes are scoped by a random token:
///   GET  `/s/<token>`              score page
///   GET  `/s/<token>/events`       Server-Sent Events (live updates)
///   GET  `/s/<token>/state.json`   current snapshot (polling fallback)
///   GET  `/s/<token>/avatar/<id>`  player photo/icon held by the host
///   POST `/s/<token>/suggest`      suggest points for the current
///                                  round; queued for the host to
///                                  approve/edit/reject in the app,
///                                  never applied directly
///   POST `/s/<token>/join`         app guest joins, picks who they
///                                  are, gets a per-guest token+role
///   GET  `/s/<token>/me`           guest role (header X-Guest-Token)
///   POST `/s/<token>/round`        editor guest launches a round;
///                                  the host validates/applies and
///                                  redistributes — host is truth
///   POST `/s/<token>/finish` etc.  always 403: only the host
///                                  decides the end of the match
class ScoreShareServer {
  /// Optional overrides used by tests; production binds all IPv4
  /// interfaces on an ephemeral port and advertises the best LAN IP.
  final InternetAddress? bindAddress;
  final String? publicHost;
  final int port;

  ScoreShareServer({this.bindAddress, this.publicHost, this.port = 0});

  static bool get isSupported => true;

  HttpServer? _server;
  StreamSubscription<HttpRequest>? _requests;
  Timer? _heartbeat;
  ScoreShareSession? _session;
  String? _token;
  ScoreSessionDetail? _detail;
  Map<String, Object?> _state = const {};
  Map<String, String> _labels = const {};
  Map<String, ScoreShareAvatar> _avatars = const {};
  void Function(List<ScoreShareSuggestion>)? _onSuggestionsChanged;
  void Function(List<ScoreGuest>)? _onGuestsChanged;
  Future<ScoreGuestRoundResult> Function(ScoreGuestRound)? _onGuestRound;
  int _revision = 0;

  /// App guests by secret token; the host manages them by id.
  final Map<String, ScoreGuest> _guestsByToken = {};
  Future<void> _roundLock = Future.value();

  /// Pending guest suggestions for the current round, one per
  /// player (a resend replaces the previous value).
  final Map<String, ScoreShareSuggestion> _suggestions = {};

  /// Recent suggestion timestamps per guest address (rate limit).
  final Map<String, List<DateTime>> _suggestionHits = {};
  final Set<HttpResponse> _clients = {};

  /// Sane bound for a suggested round score; anything outside is a
  /// typo or abuse, never a real board-game round.
  static const int maxSuggestedPoints = 10000;
  static const int _maxSuggestionBodyBytes = 1024;
  static const int _maxSuggestionsPerMinute = 12;

  List<ScoreShareSuggestion> get suggestions =>
      List.unmodifiable(_suggestions.values);

  List<ScoreGuest> get guests =>
      List.unmodifiable(_guestsByToken.values.where((g) => !g.revoked));

  bool get isRunning => _server != null && _session != null;

  ScoreShareSession? get session => _session;

  Future<ScoreShareSession?> start({
    required ScoreSessionDetail detail,
    required Map<String, String> labels,
    Map<String, ScoreShareAvatar> avatars = const {},
    void Function(List<ScoreShareSuggestion>)? onSuggestionsChanged,
    void Function(List<ScoreGuest>)? onGuestsChanged,
    Future<ScoreGuestRoundResult> Function(ScoreGuestRound)? onGuestRound,
  }) async {
    if (isRunning) {
      _labels = Map.unmodifiable(labels);
      _avatars = Map.unmodifiable(avatars);
      if (onSuggestionsChanged != null) {
        _onSuggestionsChanged = onSuggestionsChanged;
      }
      if (onGuestsChanged != null) _onGuestsChanged = onGuestsChanged;
      if (onGuestRound != null) _onGuestRound = onGuestRound;
      update(detail);
      return _session;
    }
    final host = await _resolveHost();
    if (host == null) {
      throw const ScoreShareException(
        'No local network address available for live sharing',
      );
    }
    _labels = Map.unmodifiable(labels);
    _avatars = Map.unmodifiable(avatars);
    _onSuggestionsChanged = onSuggestionsChanged;
    _onGuestsChanged = onGuestsChanged;
    _onGuestRound = onGuestRound;
    _detail = detail;
    _revision = 0;
    _state = buildScoreShareState(
      detail,
      _labels,
      avatars: _avatars,
      revision: _revision,
    );
    final random = Random.secure();
    final tokenBytes = List<int>.generate(16, (_) => random.nextInt(256));
    _token = base64UrlEncode(tokenBytes).replaceAll('=', '');
    final server = await HttpServer.bind(
      bindAddress ?? InternetAddress.anyIPv4,
      port,
      shared: false,
    );
    _server = server;
    _session = ScoreShareSession(
      url: 'http://$host:${server.port}/s/$_token',
      token: _token!,
    );
    _requests = server.listen(
      _handleRequest,
      onError: (_) {},
      cancelOnError: false,
    );
    _heartbeat = Timer.periodic(const Duration(seconds: 15), (_) {
      _broadcast(':\n\n');
    });
    return _session;
  }

  /// Replaces the live snapshot (called when a round is added, undone
  /// or the match finishes) and pushes it to every connected guest.
  /// Moving to another round/session drops pending suggestions:
  /// they were made for the round that just closed.
  void update(
    ScoreSessionDetail detail, {
    Map<String, ScoreShareAvatar>? avatars,
  }) {
    if (_server == null) return;
    if (avatars != null) _avatars = Map.unmodifiable(avatars);
    final previous = _detail;
    _detail = detail;
    if (previous != null &&
        (previous.session.id != detail.session.id ||
            previous.rounds.length != detail.rounds.length)) {
      _clearSuggestions();
    }
    _revision++;
    _state = buildScoreShareState(
      detail,
      _labels,
      avatars: _avatars,
      revision: _revision,
    );
    _broadcast('data: ${jsonEncode(_state)}\n\n');
  }

  /// Drops one pending suggestion (host approved or rejected it).
  void removeSuggestion(String playerId) {
    if (_suggestions.remove(playerId) != null) _notifySuggestions();
  }

  /// Drops every pending suggestion (round launched, sharing over).
  void clearSuggestions() => _clearSuggestions();

  void _clearSuggestions() {
    if (_suggestions.isEmpty) return;
    _suggestions.clear();
    _notifySuggestions();
  }

  void _notifySuggestions() => _onSuggestionsChanged?.call(suggestions);

  void _notifyGuests() => _onGuestsChanged?.call(guests);

  /// Host promotes/demotes a guest (viewer/suggester/editor).
  void setGuestRole(String guestId, ScoreGuestRole role) {
    for (final entry in _guestsByToken.entries) {
      if (entry.value.id == guestId && !entry.value.revoked) {
        _guestsByToken[entry.key] = entry.value.copyWith(role: role);
        _notifyGuests();
        return;
      }
    }
  }

  /// Host revokes a guest: their token stops working immediately.
  void revokeGuest(String guestId) {
    for (final entry in _guestsByToken.entries) {
      if (entry.value.id == guestId && !entry.value.revoked) {
        _guestsByToken[entry.key] = entry.value.copyWith(revoked: true);
        _notifyGuests();
        return;
      }
    }
  }

  Future<void> stop() async {
    _heartbeat?.cancel();
    _heartbeat = null;
    final clients = _clients.toList();
    _clients.clear();
    for (final response in clients) {
      try {
        await response.close();
      } catch (_) {
        // Guest already disconnected.
      }
    }
    await _requests?.cancel();
    _requests = null;
    final server = _server;
    _server = null;
    _session = null;
    _token = null;
    _detail = null;
    _avatars = const {};
    _suggestionHits.clear();
    _guestsByToken.clear();
    _clearSuggestions();
    _onSuggestionsChanged = null;
    _onGuestsChanged = null;
    _onGuestRound = null;
    if (server != null) {
      try {
        await server.close(force: true);
      } catch (_) {
        // Already closed.
      }
    }
  }

  Future<String?> _resolveHost() async {
    if (publicHost != null && publicHost!.trim().isNotEmpty) {
      return publicHost!.trim();
    }
    if (bindAddress != null) return bindAddress!.address;
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      final candidates = <({String name, String address, int score})>[];
      for (final interface in interfaces) {
        for (final address in interface.addresses) {
          if (address.isLoopback || address.isLinkLocal) continue;
          candidates.add((
            name: interface.name,
            address: address.address,
            score: _addressScore(interface.name, address.address),
          ));
        }
      }
      if (candidates.isEmpty) return null;
      candidates.sort((a, b) => b.score.compareTo(a.score));
      return candidates.first.address;
    } catch (_) {
      return null;
    }
  }

  static int _addressScore(String name, String address) {
    var score = 0;
    if (address.startsWith('192.168.')) {
      score += 50;
    } else if (address.startsWith('10.')) {
      score += 40;
    } else if (address.startsWith('172.')) {
      final second = int.tryParse(address.split('.').elementAt(1)) ?? 0;
      if (second >= 16 && second <= 31) score += 40;
    }
    final lower = name.toLowerCase();
    if (lower.contains('wlan') ||
        lower.contains('wifi') ||
        lower.contains('swlan') ||
        lower.contains('ap') ||
        lower.contains('hotspot') ||
        lower == 'en0' ||
        lower == 'en1') {
      score += 10;
    }
    if (lower.contains('rmnet') ||
        lower.contains('ccmni') ||
        lower.contains('tun') ||
        lower.contains('docker') ||
        lower.contains('veth') ||
        lower.contains('br-')) {
      score -= 30;
    }
    return score;
  }

  Future<void> _handleRequest(HttpRequest request) async {
    final response = request.response;
    try {
      final path = request.uri.path;
      if (path == '/favicon.ico') {
        response.statusCode = HttpStatus.noContent;
        await response.close();
        return;
      }
      final base = '/s/$_token';
      // Write routes: suggestion (HTML or app guest), app join and
      // editor round. Ending the match is never a guest route.
      if (path == '$base/finish' ||
          path == '$base/abandon' ||
          path == '$base/undo') {
        response.statusCode = HttpStatus.forbidden;
        response.headers.contentType = ContentType.json;
        response.write(jsonEncode({'ok': false, 'error': 'host_only'}));
        await response.close();
        return;
      }
      if (path == '$base/suggest' ||
          path == '$base/join' ||
          path == '$base/round') {
        if (request.method != 'POST') {
          response.statusCode = HttpStatus.methodNotAllowed;
          response.headers.set(HttpHeaders.allowHeader, 'POST');
          await response.close();
          return;
        }
        if (path == '$base/suggest') {
          await _handleSuggest(request, response);
        } else if (path == '$base/join') {
          await _handleJoin(request, response);
        } else {
          await _handleGuestRound(request, response);
        }
        return;
      }
      if (path == '$base/me') {
        await _handleMe(request, response);
        return;
      }
      if (request.method != 'GET' && request.method != 'HEAD') {
        response.statusCode = HttpStatus.methodNotAllowed;
        response.headers.set(HttpHeaders.allowHeader, 'GET, HEAD');
        await response.close();
        return;
      }
      if (path == base || path == '$base/') {
        if (request.method == 'HEAD') {
          response.headers.contentType = ContentType.html;
          response.headers.contentLength = _htmlPage().length;
          await response.close();
          return;
        }
        response.headers.contentType = ContentType.html;
        response.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
        response.headers.set('X-Content-Type-Options', 'nosniff');
        response.headers.set(
          'Content-Security-Policy',
          "default-src 'none'; style-src 'unsafe-inline'; "
              "script-src 'unsafe-inline'; connect-src 'self'; "
              "img-src 'self' data: https:",
        );
        response.write(_htmlPage());
        await response.close();
        return;
      }
      if (path == '$base/state.json') {
        response.headers.contentType = ContentType.json;
        response.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
        response.write(jsonEncode(_state));
        await response.close();
        return;
      }
      if (path == '$base/events') {
        await _serveEvents(request, response);
        return;
      }
      if (path.startsWith('$base/avatar/')) {
        await _serveAvatar(request, response, path.substring(base.length + 8));
        return;
      }
      response.statusCode = HttpStatus.notFound;
      response.headers.contentType = ContentType.text;
      response.write('Not found');
      await response.close();
    } catch (_) {
      try {
        await response.close();
      } catch (_) {
        // Connection gone.
      }
    }
  }

  /// Serves one player's photo/icon bytes held by the host. The id
  /// is only a lookup key into the in-memory avatar map: no
  /// filesystem path is ever derived from the request.
  Future<void> _serveAvatar(
    HttpRequest request,
    HttpResponse response,
    String rawId,
  ) async {
    String playerId;
    try {
      playerId = Uri.decodeComponent(rawId);
    } catch (_) {
      playerId = rawId;
    }
    final avatar = _avatars[playerId];
    if (avatar == null || !avatar.hasImage) {
      response.statusCode = HttpStatus.notFound;
      await response.close();
      return;
    }
    final bytes = avatar.imageBytes!;
    response.headers.set(
      HttpHeaders.contentTypeHeader,
      avatar.imageContentType ?? 'image/jpeg',
    );
    response.headers.set(
      HttpHeaders.cacheControlHeader,
      'private, max-age=300',
    );
    response.headers.set('X-Content-Type-Options', 'nosniff');
    response.headers.contentLength = bytes.length;
    if (request.method != 'HEAD') response.add(bytes);
    await response.close();
  }

  /// Validates and queues one guest suggestion. It never touches
  /// the score: the host reviews the queue in the app and approved
  /// values only pre-fill the round entry.
  Future<void> _handleSuggest(
    HttpRequest request,
    HttpResponse response,
  ) async {
    Future<void> fail(int status, String error) async {
      response.statusCode = status;
      response.headers.contentType = ContentType.json;
      response.write(jsonEncode({'ok': false, 'error': error}));
      await response.close();
    }

    final detail = _detail;
    if (detail == null || detail.session.status != 'active') {
      await fail(HttpStatus.conflict, 'match_not_active');
      return;
    }
    // App guests identify with their token: revoked/viewer guests
    // cannot suggest, and a guest who claimed a player suggests
    // only for themselves. Anonymous HTML suggestions keep working.
    final guestToken = request.headers.value('x-guest-token');
    ScoreGuest? guest;
    if (guestToken != null) {
      guest = _guestForToken(guestToken);
      if (guest == null) {
        await fail(HttpStatus.forbidden, 'guest_revoked');
        return;
      }
      if (guest.role == ScoreGuestRole.viewer) {
        await fail(HttpStatus.forbidden, 'viewer_cannot_suggest');
        return;
      }
    }
    if (!_allowSuggestion(request)) {
      await fail(HttpStatus.tooManyRequests, 'rate_limited');
      return;
    }
    final contentType = request.headers.contentType;
    if (contentType == null || contentType.mimeType != 'application/json') {
      await fail(HttpStatus.unsupportedMediaType, 'expected_json');
      return;
    }
    final chunks = <int>[];
    await for (final chunk in request) {
      chunks.addAll(chunk);
      if (chunks.length > _maxSuggestionBodyBytes) {
        await fail(HttpStatus.requestEntityTooLarge, 'body_too_large');
        return;
      }
    }
    Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(chunks));
    } catch (_) {
      await fail(HttpStatus.badRequest, 'invalid_json');
      return;
    }
    if (decoded is! Map) {
      await fail(HttpStatus.badRequest, 'invalid_body');
      return;
    }
    final playerId = decoded['playerId'];
    final rawPoints = decoded['points'];
    final rawRound = decoded['round'];
    final currentRound = detail.rounds.length + 1;
    if (rawRound != null && rawRound != currentRound) {
      await fail(HttpStatus.conflict, 'stale_round');
      return;
    }
    ScoreSessionPlayer? player;
    for (final candidate in detail.players) {
      if (candidate.playerId == playerId) player = candidate;
    }
    if (player == null) {
      await fail(HttpStatus.badRequest, 'unknown_player');
      return;
    }
    if (guest?.playerId != null && guest!.playerId != player.playerId) {
      await fail(HttpStatus.forbidden, 'suggest_only_for_yourself');
      return;
    }
    // Whole points only: a fractional or textual value is a typo.
    if (rawPoints is! num || rawPoints != rawPoints.roundToDouble()) {
      await fail(HttpStatus.badRequest, 'invalid_points');
      return;
    }
    final points = rawPoints.toInt();
    if (points.abs() > maxSuggestedPoints ||
        (!detail.session.allowNegative && points < 0)) {
      await fail(HttpStatus.badRequest, 'points_out_of_range');
      return;
    }
    _suggestions[player.playerId] = ScoreShareSuggestion(
      playerId: player.playerId,
      playerName: player.playerName,
      points: points,
      roundNumber: currentRound,
      receivedAt: DateTime.now(),
    );
    _notifySuggestions();
    response.statusCode = HttpStatus.accepted;
    response.headers.contentType = ContentType.json;
    response.write(
      jsonEncode({
        'ok': true,
        'playerId': player.playerId,
        'points': points,
        'round': currentRound,
      }),
    );
    await response.close();
  }

  ScoreGuest? _guestForToken(String token) {
    final guest = _guestsByToken[token];
    if (guest == null || guest.revoked) return null;
    final touched = guest.copyWith(lastSeenAt: DateTime.now());
    _guestsByToken[token] = touched;
    return touched;
  }

  String _newSecret() {
    final random = Random.secure();
    return base64UrlEncode(List<int>.generate(18, (_) => random.nextInt(256)))
        .replaceAll('=', '');
  }

  Future<Map<String, Object?>?> _readJsonBody(
    HttpRequest request,
    HttpResponse response, {
    int maxBytes = 4096,
  }) async {
    Future<Map<String, Object?>?> fail(int status, String error) async {
      response.statusCode = status;
      response.headers.contentType = ContentType.json;
      response.write(jsonEncode({'ok': false, 'error': error}));
      await response.close();
      return null;
    }

    final contentType = request.headers.contentType;
    if (contentType == null || contentType.mimeType != 'application/json') {
      return fail(HttpStatus.unsupportedMediaType, 'expected_json');
    }
    final chunks = <int>[];
    await for (final chunk in request) {
      chunks.addAll(chunk);
      if (chunks.length > maxBytes) {
        return fail(HttpStatus.requestEntityTooLarge, 'body_too_large');
      }
    }
    try {
      final decoded = jsonDecode(utf8.decode(chunks));
      if (decoded is Map) return Map<String, Object?>.from(decoded);
    } catch (_) {}
    return fail(HttpStatus.badRequest, 'invalid_json');
  }

  Future<void> _json(
    HttpResponse response,
    int status,
    Map<String, Object?> body,
  ) async {
    response.statusCode = status;
    response.headers.contentType = ContentType.json;
    response.write(jsonEncode(body));
    await response.close();
  }

  /// App guest joins: picks who they are in the roster and receives
  /// a per-guest token. Everyone starts as suggester; only the host
  /// promotes to editor (or demotes to viewer / revokes).
  Future<void> _handleJoin(HttpRequest request, HttpResponse response) async {
    final detail = _detail;
    if (detail == null) {
      await _json(response, HttpStatus.conflict, {
        'ok': false,
        'error': 'match_not_active',
      });
      return;
    }
    final body = await _readJsonBody(request, response);
    if (body == null) return;
    ScoreSessionPlayer? claimed;
    final playerId = body['playerId'];
    if (playerId != null) {
      for (final player in detail.players) {
        if (player.playerId == playerId) claimed = player;
      }
      if (claimed == null) {
        await _json(response, HttpStatus.badRequest, {
          'ok': false,
          'error': 'unknown_player',
        });
        return;
      }
    }
    final name = body['displayName']?.toString().trim();
    final now = DateTime.now();
    final guest = ScoreGuest(
      id: 'guest-${_newSecret().substring(0, 8)}',
      displayName: (name == null || name.isEmpty)
          ? claimed?.playerName
          : name.substring(0, name.length > 60 ? 60 : name.length),
      playerId: claimed?.playerId,
      playerName: claimed?.playerName,
      joinedAt: now,
      lastSeenAt: now,
    );
    final guestToken = _newSecret();
    _guestsByToken[guestToken] = guest;
    _notifyGuests();
    await _json(response, HttpStatus.ok, {
      'ok': true,
      'guestToken': guestToken,
      'guest': guest.toJson(),
      'state': _state,
    });
  }

  Future<void> _handleMe(HttpRequest request, HttpResponse response) async {
    final token = request.headers.value('x-guest-token');
    final guest = token == null ? null : _guestForToken(token);
    if (guest == null) {
      await _json(response, HttpStatus.forbidden, {
        'ok': false,
        'error': 'guest_revoked',
      });
      return;
    }
    await _json(response, HttpStatus.ok, {'ok': true, 'guest': guest.toJson()});
  }

  /// Editor guest launches a full round. Serialized so two editors
  /// (or editor + host racing) cannot both land the same round:
  /// the second sees a stale round and the host state wins.
  Future<void> _handleGuestRound(
    HttpRequest request,
    HttpResponse response,
  ) async {
    final previous = _roundLock;
    final done = Completer<void>();
    _roundLock = done.future;
    await previous;
    try {
      await _handleGuestRoundLocked(request, response);
    } finally {
      done.complete();
    }
  }

  Future<void> _handleGuestRoundLocked(
    HttpRequest request,
    HttpResponse response,
  ) async {
    final detail = _detail;
    if (detail == null || detail.session.status != 'active') {
      await _json(response, HttpStatus.conflict, {
        'ok': false,
        'error': 'match_not_active',
      });
      return;
    }
    final token = request.headers.value('x-guest-token');
    final guest = token == null ? null : _guestForToken(token);
    if (guest == null) {
      await _json(response, HttpStatus.forbidden, {
        'ok': false,
        'error': 'guest_revoked',
      });
      return;
    }
    if (guest.role != ScoreGuestRole.editor) {
      await _json(response, HttpStatus.forbidden, {
        'ok': false,
        'error': 'editor_only',
      });
      return;
    }
    final body = await _readJsonBody(request, response, maxBytes: 8192);
    if (body == null) return;
    final currentRound = detail.rounds.length + 1;
    if (body['round'] != currentRound) {
      await _json(response, HttpStatus.conflict, {
        'ok': false,
        'error': 'stale_round',
        'round': currentRound,
      });
      return;
    }
    final rawEntries = body['entries'];
    if (rawEntries is! Map || rawEntries.isEmpty) {
      await _json(response, HttpStatus.badRequest, {
        'ok': false,
        'error': 'invalid_entries',
      });
      return;
    }
    final roster = {for (final p in detail.players) p.playerId};
    final entries = <String, int>{};
    for (final entry in rawEntries.entries) {
      final playerId = '${entry.key}';
      final value = entry.value;
      if (!roster.contains(playerId) ||
          value is! num ||
          value != value.roundToDouble() ||
          value.abs() > maxSuggestedPoints ||
          (!detail.session.allowNegative && value < 0)) {
        await _json(response, HttpStatus.badRequest, {
          'ok': false,
          'error': 'invalid_entries',
        });
        return;
      }
      entries[playerId] = value.toInt();
    }
    // Missing players count as zero, same as a host launch.
    for (final player in detail.players) {
      entries.putIfAbsent(player.playerId, () => 0);
    }
    final apply = _onGuestRound;
    if (apply == null) {
      await _json(response, HttpStatus.conflict, {
        'ok': false,
        'error': 'host_unavailable',
      });
      return;
    }
    final result = await apply(
      ScoreGuestRound(
        guest: guest,
        roundNumber: currentRound,
        entries: entries,
      ),
    );
    if (!result.applied) {
      await _json(response, HttpStatus.conflict, {
        'ok': false,
        'error': result.error ?? 'rejected_by_host',
      });
      return;
    }
    await _json(response, HttpStatus.ok, {
      'ok': true,
      'round': currentRound,
      'revision': _revision,
    });
  }

  /// Sliding-window rate limit per guest address, so a stuck or
  /// malicious client cannot flood the host's review queue.
  bool _allowSuggestion(HttpRequest request) {
    final address = request.connectionInfo?.remoteAddress.address ?? 'unknown';
    final now = DateTime.now();
    final hits = _suggestionHits.putIfAbsent(address, () => []);
    hits.removeWhere((hit) => now.difference(hit).inMinutes >= 1);
    if (hits.length >= _maxSuggestionsPerMinute) return false;
    hits.add(now);
    return true;
  }

  Future<void> _serveEvents(HttpRequest request, HttpResponse response) async {
    response.statusCode = HttpStatus.ok;
    response.headers.set(
      HttpHeaders.contentTypeHeader,
      'text/event-stream; charset=utf-8',
    );
    response.headers.set(HttpHeaders.cacheControlHeader, 'no-cache, no-store');
    response.headers.set(HttpHeaders.connectionHeader, 'keep-alive');
    response.headers.set('X-Accel-Buffering', 'no');
    response.bufferOutput = false;
    response.write('retry: 1500\n\n');
    response.write('data: ${jsonEncode(_state)}\n\n');
    await response.flush();
    if (request.method == 'HEAD') {
      await response.close();
      return;
    }
    _clients.add(response);
    unawaited(
      response.done
          .whenComplete(() {
            _clients.remove(response);
          })
          .catchError((_) {}),
    );
  }

  void _broadcast(String payload) {
    if (_clients.isEmpty) return;
    for (final response in _clients.toList()) {
      try {
        response.write(payload);
        unawaited(
          response.flush().catchError((_) {
            _clients.remove(response);
          }),
        );
      } catch (_) {
        _clients.remove(response);
      }
    }
  }

  String _htmlPage() {
    final eventPath = jsonEncode('/s/$_token/events');
    final statePath = jsonEncode('/s/$_token/state.json');
    final suggestPath = jsonEncode('/s/$_token/suggest');
    final avatarBase = jsonEncode('/s/$_token/avatar/');
    return '''<!doctype html>
<html lang="pt-BR">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="theme-color" content="#1f2937">
<title>BoardPocket - Placar ao vivo</title>
<style>
:root { color-scheme: light dark; --bg:#f6f4ef; --card:#ffffff; --ink:#1f2937; --muted:#6b7280; --line:#e5e0d8; --accent:#2f6f5e; --accent-bg:#e6f2ee; --warn:#9a6700; --warn-bg:#fff4d6; }
@media (prefers-color-scheme: dark) { :root { --bg:#111827; --card:#1f2937; --ink:#f3f4f6; --muted:#9ca3af; --line:#374151; --accent:#67c2a5; --accent-bg:#173a31; --warn:#f5d76e; --warn-bg:#3b3215; } }
* { box-sizing: border-box; }
body { margin:0; background:var(--bg); color:var(--ink); font-family: system-ui, -apple-system, "Segoe UI", Roboto, sans-serif; }
main { max-width: 720px; margin: 0 auto; padding: 20px 16px 48px; }
header { margin-bottom: 18px; }
h1 { font-size: 1.55rem; line-height:1.2; margin:0 0 8px; overflow-wrap:anywhere; }
.chips { display:flex; flex-wrap:wrap; gap:8px; align-items:center; }
.chip { display:inline-flex; align-items:center; gap:6px; border-radius:999px; padding:4px 10px; font-size:.8rem; font-weight:700; background:var(--accent-bg); color:var(--accent); }
.chip.plain { background:transparent; color:var(--muted); font-weight:600; padding-left:0; }
.chip.warn { background:var(--warn-bg); color:var(--warn); }
.live-dot { width:8px; height:8px; border-radius:50%; background:currentColor; animation:pulse 1.6s infinite; }
@keyframes pulse { 0%,100% { opacity:1; } 50% { opacity:.35; } }
.players { display:flex; flex-direction:column; gap:10px; }
.player { background:var(--card); border:1px solid var(--line); border-radius:16px; padding:14px; display:grid; grid-template-columns:auto auto 1fr auto; gap:12px; align-items:center; }
.rank { width:32px; height:32px; border-radius:999px; background:var(--accent-bg); color:var(--accent); display:flex; align-items:center; justify-content:center; font-weight:800; }
.rank.gold { background:#f6e2a1; color:#3b2b00; box-shadow:inset 0 0 0 2px #d4a017; }
.rank.silver { background:#e5e7eb; color:#1f2937; box-shadow:inset 0 0 0 2px #9aa5b1; }
.rank.bronze { background:#f0c7a8; color:#3a1d0c; box-shadow:inset 0 0 0 2px #b87333; }
.avatar { width:44px; height:44px; border-radius:50%; display:flex; align-items:center; justify-content:center; font-weight:800; font-size:1.05rem; color:#fff; overflow:hidden; flex:none; position:relative; }
.avatar img { position:absolute; inset:0; width:100%; height:100%; object-fit:cover; }
.avatar.small { width:26px; height:26px; font-size:.72rem; }
.members { display:flex; gap:4px; }
.members .avatar { margin-left:-8px; border:2px solid var(--card); }
.members .avatar:first-child { margin-left:0; }
.name { font-weight:700; overflow-wrap:anywhere; }
.meta { color:var(--muted); font-size:.8rem; margin-top:2px; display:flex; gap:8px; flex-wrap:wrap; align-items:center; }
.winner { color:var(--accent); font-weight:700; }
.total { font-size:1.65rem; font-weight:800; font-variant-numeric:tabular-nums; text-align:right; }
.bar { grid-column:1 / -1; height:7px; border-radius:999px; background:var(--line); overflow:hidden; }
.bar > span { display:block; height:100%; background:var(--accent); border-radius:999px; }
section.block { margin-top:26px; }
section.block h2 { font-size:1rem; margin:0 0 8px; }
.chart-card { background:var(--card); border:1px solid var(--line); border-radius:16px; padding:14px 10px 8px; }
.chart-card svg { width:100%; height:auto; display:block; }
.legend { display:flex; flex-wrap:wrap; gap:8px 16px; margin-top:10px; padding:0 4px 6px; }
.legend-item { display:inline-flex; align-items:center; gap:6px; font-size:.85rem; }
.legend-dot { width:10px; height:10px; border-radius:50%; flex:none; }
.legend-total { color:var(--muted); font-variant-numeric:tabular-nums; }
.suggest-card { background:var(--card); border:1px solid var(--line); border-radius:16px; padding:16px; }
.suggest-hint { color:var(--muted); font-size:.82rem; margin:0 0 12px; }
.suggest-row { display:flex; gap:10px; flex-wrap:wrap; }
.suggest-field { display:flex; flex-direction:column; gap:4px; flex:1 1 160px; }
.suggest-field label { font-size:.78rem; font-weight:700; color:var(--muted); }
.suggest-field select, .suggest-field input { font:inherit; padding:10px 12px; border-radius:12px; border:1px solid var(--line); background:var(--bg); color:var(--ink); width:100%; }
.suggest-send { margin-top:12px; width:100%; font:inherit; font-weight:800; padding:12px; border:0; border-radius:999px; background:var(--accent); color:#fff; cursor:pointer; }
.suggest-send:disabled { opacity:.55; cursor:default; }
.suggest-status { margin-top:10px; font-size:.85rem; min-height:1.2em; }
.suggest-status.ok { color:var(--accent); font-weight:700; }
.suggest-status.error { color:#b3261e; font-weight:700; }
.round { background:var(--card); border:1px solid var(--line); border-radius:12px; padding:10px 12px; margin-bottom:8px; font-size:.9rem; }
.round-title { color:var(--muted); font-size:.78rem; font-weight:700; margin-bottom:4px; }
.round-entries { display:flex; flex-wrap:wrap; gap:6px 14px; }
.round-entry { display:inline-flex; align-items:center; gap:6px; }
.empty { color:var(--muted); text-align:center; padding:28px 12px; }
footer { margin-top:28px; color:var(--muted); font-size:.75rem; text-align:center; }
</style>
</head>
<body>
<main>
<header>
  <h1 id="title">BoardPocket</h1>
  <div class="chips">
    <span id="status" class="chip"><span class="live-dot"></span><span id="status-text"></span></span>
    <span id="round" class="chip plain"></span>
    <span id="target" class="chip warn" hidden></span>
  </div>
</header>
<section id="players" class="players"></section>
<section id="chart-section" class="block" hidden>
  <h2 id="chart-title"></h2>
  <div class="chart-card">
    <div id="chart"></div>
    <div id="legend" class="legend"></div>
  </div>
</section>
<section id="suggest-section" class="block" hidden>
  <h2 id="suggest-title"></h2>
  <div class="suggest-card">
    <p id="suggest-hint" class="suggest-hint"></p>
    <div class="suggest-row">
      <div class="suggest-field">
        <label id="suggest-who-label" for="suggest-who"></label>
        <select id="suggest-who"></select>
      </div>
      <div class="suggest-field">
        <label id="suggest-points-label" for="suggest-points"></label>
        <input id="suggest-points" type="number" inputmode="numeric" step="1">
      </div>
    </div>
    <button id="suggest-send" class="suggest-send" type="button"></button>
    <div id="suggest-status" class="suggest-status" role="status"></div>
  </div>
</section>
<section id="history" class="block" hidden>
  <h2 id="history-title"></h2>
  <div id="rounds"></div>
</section>
<footer>BoardPocket · <span id="updated"></span></footer>
</main>
<script>
const EVENT_URL = $eventPath;
const STATE_URL = $statePath;
const SUGGEST_URL = $suggestPath;
const AVATAR_BASE = $avatarBase;
let state = null;
let suggestSignature = '';
function el(tag, className, text) {
  const node = document.createElement(tag);
  if (className) node.className = className;
  if (text !== undefined && text !== null) node.textContent = String(text);
  return node;
}
function formatPoints(value) {
  const n = Number(value || 0);
  return n > 0 ? '+' + n : String(n);
}
function avatarNode(person, small) {
  const name = (person && person.name) || '';
  const node = el('div', 'avatar' + (small ? ' small' : ''));
  node.style.background = (person && person.color) || '#2f6f5e';
  node.title = name;
  const emoji = person && person.avatarEmoji;
  node.textContent = emoji || (name.trim() ? name.trim().charAt(0).toUpperCase() : '?');
  let src = null;
  if (person && person.avatarImage && person.id) {
    src = AVATAR_BASE + encodeURIComponent(person.id);
  } else if (person && person.avatarUrl) {
    src = person.avatarUrl;
  }
  if (src) {
    const img = document.createElement('img');
    img.alt = '';
    img.loading = 'lazy';
    img.onerror = function () { img.remove(); };
    img.src = src;
    node.appendChild(img);
  }
  return node;
}
function niceInterval(span) {
  if (!(span > 0)) return 10;
  const raw = span / 4;
  const magnitude = Math.pow(10, Math.floor(Math.log10(raw)));
  const normalized = raw / magnitude;
  const step = normalized <= 1 ? 1 : normalized <= 2 ? 2 : normalized <= 5 ? 5 : 10;
  return step * magnitude;
}
function compact(value) {
  const n = Math.round(value);
  if (Math.abs(n) >= 10000) return (n / 1000).toFixed(n % 1000 === 0 ? 0 : 1) + 'k';
  return String(n);
}
function renderChart(labels) {
  const section = document.getElementById('chart-section');
  const series = ((state.chart || {}).series || []).filter(function (s) {
    return (s.points || []).length > 0;
  });
  if (series.length === 0) { section.hidden = true; return; }
  section.hidden = false;
  document.getElementById('chart-title').textContent = labels.evolution || 'Evolution';
  const rounds = Math.max.apply(null, series.map(function (s) { return s.points.length; }));
  let lowest = 0;
  let highest = 0;
  for (const s of series) {
    for (const v of s.points) {
      if (v < lowest) lowest = v;
      if (v > highest) highest = v;
    }
  }
  const span = Math.abs(highest - lowest);
  const minY = lowest < 0 ? lowest - (span === 0 ? 10 : span * 0.1) : 0;
  const maxY = highest + (span === 0 ? 10 : span * 0.15);
  const width = 680;
  const height = 260;
  const padL = 46;
  const padR = 18;
  const padT = 16;
  const padB = 30;
  const plotW = width - padL - padR;
  const plotH = height - padT - padB;
  function x(round) {
    if (rounds <= 1) return padL + plotW / 2;
    return padL + ((round - 1) / (rounds - 1)) * plotW;
  }
  function y(value) {
    return padT + (1 - (value - minY) / (maxY - minY)) * plotH;
  }
  const ns = 'http://www.w3.org/2000/svg';
  function svgEl(tag, attrs) {
    const node = document.createElementNS(ns, tag);
    for (const key in attrs) node.setAttribute(key, attrs[key]);
    return node;
  }
  const svg = svgEl('svg', {viewBox: '0 0 ' + width + ' ' + height, role: 'img'});
  const interval = niceInterval(maxY - minY);
  const firstGrid = Math.ceil(minY / interval) * interval;
  for (let v = firstGrid; v <= maxY; v += interval) {
    svg.appendChild(svgEl('line', {
      x1: padL, x2: width - padR, y1: y(v), y2: y(v),
      stroke: 'currentColor', 'stroke-opacity': '0.14', 'stroke-width': '1'
    }));
    const label = svgEl('text', {
      x: padL - 8, y: y(v) + 4, 'text-anchor': 'end',
      'font-size': '12', fill: 'currentColor', 'fill-opacity': '0.6'
    });
    label.textContent = compact(v);
    svg.appendChild(label);
  }
  if (state.target && state.target >= minY && state.target <= maxY) {
    svg.appendChild(svgEl('line', {
      x1: padL, x2: width - padR, y1: y(state.target), y2: y(state.target),
      stroke: '#b8860b', 'stroke-width': '1.5', 'stroke-dasharray': '6 4'
    }));
    const targetLabel = svgEl('text', {
      x: width - padR, y: y(state.target) - 6, 'text-anchor': 'end',
      'font-size': '12', 'font-weight': '700', fill: '#b8860b'
    });
    targetLabel.textContent = (labels.target || 'Target: {target}')
      .replace('{target}', String(state.target));
    svg.appendChild(targetLabel);
  }
  svg.appendChild(svgEl('line', {
    x1: padL, x2: padL, y1: padT, y2: height - padB,
    stroke: 'currentColor', 'stroke-opacity': '0.35'
  }));
  svg.appendChild(svgEl('line', {
    x1: padL, x2: width - padR, y1: height - padB, y2: height - padB,
    stroke: 'currentColor', 'stroke-opacity': '0.35'
  }));
  const labelStep = Math.max(1, Math.ceil(rounds / 6));
  for (let r = 1; r <= rounds; r++) {
    if ((r - 1) % labelStep !== 0 && r !== rounds) continue;
    const label = svgEl('text', {
      x: x(r), y: height - padB + 20, 'text-anchor': 'middle',
      'font-size': '12', fill: 'currentColor', 'fill-opacity': '0.6'
    });
    label.textContent = String(r);
    svg.appendChild(label);
  }
  for (const s of series) {
    const color = s.color || '#2f6f5e';
    if (s.points.length > 1) {
      const points = s.points.map(function (v, i) {
        return x(i + 1).toFixed(1) + ',' + y(v).toFixed(1);
      }).join(' ');
      svg.appendChild(svgEl('polyline', {
        points: points, fill: 'none', stroke: color,
        'stroke-width': '3', 'stroke-linejoin': 'round', 'stroke-linecap': 'round'
      }));
    }
    s.points.forEach(function (v, i) {
      const dot = svgEl('circle', {
        cx: x(i + 1), cy: y(v),
        r: i === s.points.length - 1 ? 4.5 : 3,
        fill: color, stroke: 'var(--card)', 'stroke-width': '1.5'
      });
      const title = svgEl('title', {});
      title.textContent = (s.name || '') + ' · ' +
        (labels.round || 'Round {round}').replace('{round}', String(i + 1)) +
        ': ' + v;
      dot.appendChild(title);
      svg.appendChild(dot);
    });
  }
  const chart = document.getElementById('chart');
  chart.textContent = '';
  chart.appendChild(svg);
  const legend = document.getElementById('legend');
  legend.textContent = '';
  const totalsById = {};
  for (const p of (state.players || [])) totalsById[p.id] = p.total;
  for (const s of series) {
    const item = el('span', 'legend-item');
    const dot = el('span', 'legend-dot');
    dot.style.background = s.color || '#2f6f5e';
    item.appendChild(dot);
    item.appendChild(el('span', '', s.name || ''));
    const total = totalsById[s.id];
    if (total !== undefined && total !== null) {
      item.appendChild(el('span', 'legend-total', total));
    }
    legend.appendChild(item);
  }
}
function suggestPeople() {
  const people = [];
  for (const p of (state.players || [])) {
    const members = p.members && p.members.length ? p.members : [p];
    for (const member of members) {
      if (member.id && !people.some(function (q) { return q.id === member.id; })) {
        people.push(member);
      }
    }
  }
  return people;
}
function renderSuggest(labels) {
  const section = document.getElementById('suggest-section');
  const people = suggestPeople();
  if (!state.suggestionsEnabled || people.length === 0) {
    section.hidden = true;
    return;
  }
  section.hidden = false;
  document.getElementById('suggest-title').textContent =
    labels.suggestTitle || 'Suggest my points';
  document.getElementById('suggest-hint').textContent =
    labels.suggestHint || '';
  document.getElementById('suggest-who-label').textContent =
    labels.suggestWho || 'Who are you?';
  document.getElementById('suggest-points-label').textContent =
    ((labels.suggestPoints || 'Points this round') + ' · ' +
      (labels.round || 'Round {round}')
        .replace('{round}', String(state.roundNumber || 1)));
  document.getElementById('suggest-send').textContent =
    labels.suggestSend || 'Send suggestion';
  const signature = people.map(function (p) { return p.id; }).join('|');
  if (signature !== suggestSignature) {
    suggestSignature = signature;
    const select = document.getElementById('suggest-who');
    const previous = select.value ||
      (window.localStorage ? localStorage.getItem('bp-share-player') : '');
    select.textContent = '';
    for (const person of people) {
      const option = document.createElement('option');
      option.value = person.id;
      option.textContent = person.name || '';
      select.appendChild(option);
    }
    if (previous && people.some(function (p) { return p.id === previous; })) {
      select.value = previous;
    }
  }
}
function sendSuggestion() {
  const labels = (state && state.labels) || {};
  const select = document.getElementById('suggest-who');
  const input = document.getElementById('suggest-points');
  const button = document.getElementById('suggest-send');
  const status = document.getElementById('suggest-status');
  const points = Number(input.value);
  status.className = 'suggest-status';
  status.textContent = '';
  if (!select.value || input.value.trim() === '' ||
      !Number.isInteger(points) || Math.abs(points) > 10000) {
    status.className = 'suggest-status error';
    status.textContent = labels.suggestError || 'Could not send.';
    return;
  }
  button.disabled = true;
  fetch(SUGGEST_URL, {
    method: 'POST',
    headers: {'Content-Type': 'application/json'},
    body: JSON.stringify({
      playerId: select.value,
      points: points,
      round: state ? state.roundNumber : null
    })
  }).then(function (r) {
    if (!r.ok) throw new Error('suggest failed');
    return r.json();
  }).then(function () {
    if (window.localStorage) {
      localStorage.setItem('bp-share-player', select.value);
    }
    status.className = 'suggest-status ok';
    status.textContent = labels.suggestSent || 'Suggestion sent!';
  }).catch(function () {
    status.className = 'suggest-status error';
    status.textContent = labels.suggestError || 'Could not send.';
  }).finally(function () {
    button.disabled = false;
  });
}
document.getElementById('suggest-send').addEventListener('click', sendSuggestion);
function render(next) {
  state = next || {};
  const labels = state.labels || {};
  const finished = !!state.finished;
  document.getElementById('title').textContent = state.title || 'BoardPocket';
  const status = document.getElementById('status');
  status.className = finished ? 'chip' : 'chip';
  const dot = status.querySelector('.live-dot');
  if (dot) dot.style.display = finished ? 'none' : '';
  document.getElementById('status-text').textContent = finished ? (labels.finished || 'Finished') : (labels.live || 'Live');
  let roundText = (labels.round || 'Round {round}').replace('{round}', String(state.roundNumber || 1));
  if (!finished && (state.roundsPlayed || 0) === 0) {
    roundText += ' · ' + (labels.waiting || 'Waiting for the first round');
  }
  document.getElementById('round').textContent = roundText;
  const target = document.getElementById('target');
  if (state.target) {
    target.hidden = false;
    target.textContent = (labels.target || 'Target: {target}').replace('{target}', String(state.target));
  } else if (state.targetReached) {
    target.hidden = false;
    target.textContent = labels.targetReached || 'Target reached';
  } else {
    target.hidden = true;
  }
  const players = document.getElementById('players');
  players.textContent = '';
  const list = state.players || [];
  if (list.length === 0) {
    players.appendChild(el('div', 'empty', labels.waiting || 'Waiting for the first round'));
  }
  const hasScores = (state.roundsPlayed || 0) > 0 && list.some(function (p) { return Number(p.total || 0) !== 0; });
  for (const player of list) {
    const card = el('div', 'player');
    const showMedal = (finished || hasScores) && player.placement >= 1 && player.placement <= 3;
    const medalClass = showMedal ? ['', ' gold', ' silver', ' bronze'][player.placement] : '';
    const rank = el('div', 'rank' + medalClass, '#' + (player.placement || ''));
    const members = player.members && player.members.length ? player.members : [player];
    let avatar;
    if (members.length > 1) {
      avatar = el('div', 'members');
      for (const member of members) avatar.appendChild(avatarNode(member, false));
    } else {
      avatar = avatarNode(members[0], false);
    }
    const info = el('div');
    const name = el('div', 'name', player.name || '');
    info.appendChild(name);
    const meta = el('div', 'meta');
    if (player.winner) meta.appendChild(el('span', 'winner', labels.winner || 'Winner'));
    if ((state.roundsPlayed || 0) > 0 && player.lastRound !== null && player.lastRound !== undefined) {
      meta.appendChild(el('span', '', (labels.lastRound || 'Last round') + ': ' + formatPoints(player.lastRound)));
    }
    if (meta.childNodes.length) info.appendChild(meta);
    const total = el('div', 'total', player.total);
    card.appendChild(rank);
    card.appendChild(avatar);
    card.appendChild(info);
    card.appendChild(total);
    if (state.target && state.target > 0) {
      const pct = Math.max(0, Math.min(100, Math.round((Number(player.total || 0) / state.target) * 100)));
      const bar = el('div', 'bar');
      const fill = el('span');
      fill.style.width = pct + '%';
      bar.appendChild(fill);
      card.appendChild(bar);
    }
    players.appendChild(card);
  }
  renderChart(labels);
  renderSuggest(labels);
  const history = document.getElementById('history');
  const rounds = state.rounds || [];
  if (rounds.length > 0) {
    history.hidden = false;
    document.getElementById('history-title').textContent = labels.history || 'Round history';
    const container = document.getElementById('rounds');
    container.textContent = '';
    for (let i = rounds.length - 1; i >= 0; i--) {
      const round = rounds[i];
      const box = el('div', 'round');
      const title = (labels.round || 'Round {round}').replace('{round}', String(round.round || (i + 1)));
      box.appendChild(el('div', 'round-title', title));
      const entries = el('div', 'round-entries');
      for (const entry of (round.entries || [])) {
        const item = el('span', 'round-entry');
        item.appendChild(avatarNode(entry, true));
        item.appendChild(el('span', '', (entry.name || '') + ' ' + formatPoints(entry.points)));
        entries.appendChild(item);
      }
      box.appendChild(entries);
      container.appendChild(box);
    }
  } else {
    history.hidden = true;
  }
  document.getElementById('updated').textContent = new Date().toLocaleTimeString();
}
function load() {
  fetch(STATE_URL, {cache: 'no-store'}).then(function (r) { return r.json(); }).then(render).catch(function () {});
}
render({labels:{},players:[],rounds:[]});
let source = null;
function connect() {
  if (typeof EventSource === 'undefined') {
    load();
    setInterval(load, 2000);
    return;
  }
  if (source) source.close();
  source = new EventSource(EVENT_URL);
  source.onmessage = function (event) {
    try { render(JSON.parse(event.data)); } catch (_) {}
  };
  source.onerror = function () {
    if (source) source.close();
    setTimeout(connect, 1500);
  };
}
connect();
</script>
</body>
</html>
''';
  }
}
