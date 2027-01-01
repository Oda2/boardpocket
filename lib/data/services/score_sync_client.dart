import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/score_rule.dart';
import '../models/score_session.dart';
import 'score_share_server_types.dart';

class ScoreSyncException implements Exception {
  final String error;
  final int? statusCode;
  const ScoreSyncException(this.error, [this.statusCode]);
  @override
  String toString() => 'ScoreSyncException($error, $statusCode)';
}

/// Guest-side client for a match shared by another device on the
/// local network. The host stays the source of truth: this client
/// follows state, suggests points, and — only if the host promoted
/// it to editor — launches rounds the host validates/applies. It
/// deliberately has no finish/abandon/undo: only the host decides
/// the end of the match.
class ScoreSyncClient {
  final Uri baseUrl;
  final http.Client _http;
  String? guestToken;
  ScoreGuest? guest;

  ScoreSyncClient({required String shareUrl, http.Client? client})
    : baseUrl = _normalize(shareUrl),
      _http = client ?? http.Client();

  static Uri _normalize(String url) {
    final uri = Uri.parse(url.trim());
    if (!uri.hasScheme || uri.host.isEmpty) {
      throw const ScoreSyncException('invalid_link');
    }
    var path = uri.path;
    if (path.endsWith('/')) path = path.substring(0, path.length - 1);
    // Accept the page link (.../s/<token>) as shared by QR/copy.
    return uri.replace(path: path, query: null, fragment: null);
  }

  Uri _route(String suffix) => baseUrl.replace(path: '${baseUrl.path}/$suffix');

  Map<String, String> get _headers => {
    'content-type': 'application/json',
    'x-guest-token': ?guestToken,
  };

  Future<Map<String, Object?>> _decode(http.Response response) async {
    Map<String, Object?> body = const {};
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map) body = Map<String, Object?>.from(decoded);
    } catch (_) {}
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ScoreSyncException(
        '${body['error'] ?? 'http_error'}',
        response.statusCode,
      );
    }
    return body;
  }

  /// Current shared state (standings, roster, rounds, session).
  Future<Map<String, Object?>> fetchState() async {
    final response = await _http
        .get(_route('state.json'))
        .timeout(const Duration(seconds: 8));
    return _decode(response);
  }

  Future<ScoreSessionDetail> fetchDetail() async =>
      detailFromState(await fetchState());

  /// Joins claiming [playerId] from the roster ("eu sou eu").
  /// Starts as suggester; the host may promote/demote/revoke.
  Future<ScoreGuest> join({String? playerId, String? displayName}) async {
    final response = await _http
        .post(
          _route('join'),
          headers: _headers,
          body: jsonEncode({
            'playerId': ?playerId,
            if (displayName != null && displayName.trim().isNotEmpty)
              'displayName': displayName.trim(),
          }),
        )
        .timeout(const Duration(seconds: 8));
    final body = await _decode(response);
    guestToken = body['guestToken']?.toString();
    guest = _guestFromJson(body['guest']);
    return guest!;
  }

  /// Refreshes my role (host may have promoted/demoted/revoked).
  Future<ScoreGuest> refreshMe() async {
    final response = await _http
        .get(_route('me'), headers: _headers)
        .timeout(const Duration(seconds: 8));
    final body = await _decode(response);
    guest = _guestFromJson(body['guest']);
    return guest!;
  }

  Future<void> suggest({
    required String playerId,
    required int points,
    required int round,
  }) async {
    final response = await _http
        .post(
          _route('suggest'),
          headers: _headers,
          body: jsonEncode({
            'playerId': playerId,
            'points': points,
            'round': round,
          }),
        )
        .timeout(const Duration(seconds: 8));
    await _decode(response);
  }

  /// Editor only: launches a full round. The host validates and
  /// applies; a stale round (host/someone launched first) throws
  /// [ScoreSyncException] with `stale_round`.
  Future<void> launchRound({
    required int round,
    required Map<String, int> entries,
  }) async {
    final response = await _http
        .post(
          _route('round'),
          headers: _headers,
          body: jsonEncode({'round': round, 'entries': entries}),
        )
        .timeout(const Duration(seconds: 8));
    await _decode(response);
  }

  void close() => _http.close();

  ScoreGuest _guestFromJson(Object? raw) {
    final map = raw is Map ? Map<String, Object?>.from(raw) : const {};
    final now = DateTime.now();
    return ScoreGuest(
      id: '${map['id'] ?? ''}',
      displayName: map['displayName']?.toString(),
      playerId: map['playerId']?.toString(),
      playerName: map['playerName']?.toString(),
      role: ScoreGuestRoleX.parse(map['role']),
      joinedAt: now,
      lastSeenAt: now,
      revoked: map['revoked'] == true,
    );
  }

  /// Rebuilds the native match detail from the shared snapshot so
  /// the guest app renders the same standings/chart/analysis.
  static ScoreSessionDetail detailFromState(Map<String, Object?> state) {
    final sessionRaw = state['session'];
    final sessionMap = sessionRaw is Map
        ? Map<String, Object?>.from(sessionRaw)
        : const <String, Object?>{};
    final categoriesRaw = sessionMap['customCategories'];
    final session = ScoreSession(
      id: '${sessionMap['id'] ?? 'shared'}',
      gameTitle: '${sessionMap['gameTitle'] ?? state['title'] ?? ''}',
      mode: ScoreModeX.parse(sessionMap['mode']),
      targetScore: (sessionMap['targetScore'] as num?)?.toInt(),
      totalRounds: (sessionMap['totalRounds'] as num?)?.toInt(),
      tieBreak: '${sessionMap['tieBreak'] ?? 'shared'}',
      allowNegative: sessionMap['allowNegative'] != false,
      scoringRule: ScoreRuleX.parse(sessionMap['scoringRule']),
      judgeName: sessionMap['judgeName']?.toString(),
      trackTime: sessionMap['timeTracking'] != false,
      customCategories: [
        if (categoriesRaw is List)
          for (final c in categoriesRaw)
            if (c is Map) ScoreCategory.fromMap(Map<String, dynamic>.from(c)),
      ],
      cardInputMode: CardInputModeX.parse(sessionMap['cardInputMode']),
      status: '${sessionMap['status'] ?? 'active'}',
      startedAt: DateTime.fromMillisecondsSinceEpoch(
        (sessionMap['startedAt'] as num?)?.toInt() ?? 0,
      ),
      finishedAt: (sessionMap['finishedAt'] as num?) == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(
              (sessionMap['finishedAt'] as num).toInt(),
            ),
    );
    final rosterRaw = state['roster'];
    final players = <ScoreSessionPlayer>[
      if (rosterRaw is List)
        for (final raw in rosterRaw)
          if (raw is Map)
            ScoreSessionPlayer(
              sessionId: session.id,
              playerId: '${raw['id'] ?? ''}',
              playerName: '${raw['name'] ?? ''}',
              seatOrder: (raw['seatOrder'] as num?)?.toInt() ?? 0,
              groupIndex: (raw['groupIndex'] as num?)?.toInt(),
              withdrawnRound: (raw['withdrawnRound'] as num?)?.toInt(),
            ),
    ]..sort((a, b) => a.seatOrder.compareTo(b.seatOrder));
    final roundsRaw = state['rounds'];
    final rounds = <ScoreRound>[
      if (roundsRaw is List)
        for (final raw in roundsRaw)
          if (raw is Map)
            ScoreRound(
              id: '${session.id}_round_${raw['round']}',
              sessionId: session.id,
              roundNumber: (raw['round'] as num?)?.toInt() ?? 0,
              createdAt: session.startedAt,
              entries: {
                if (raw['entries'] is List)
                  for (final e in raw['entries'] as List)
                    if (e is Map)
                      '${e['id']}': (e['points'] as num?)?.toInt() ?? 0,
              },
            ),
    ]..sort((a, b) => a.roundNumber.compareTo(b.roundNumber));
    return ScoreSessionDetail(
      session: session,
      players: players,
      rounds: rounds,
    );
  }
}
