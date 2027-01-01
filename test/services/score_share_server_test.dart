import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:boardpocket/data/models/score_rule.dart';
import 'package:boardpocket/data/models/score_session.dart';
import 'package:boardpocket/data/services/score_share_server.dart';
import 'package:boardpocket/data/services/score_share_server_types.dart';
import 'package:boardpocket/data/services/score_share_snapshot.dart';
import 'package:flutter_test/flutter_test.dart';

ScoreSessionDetail _detail({
  String status = 'active',
  List<ScoreRound> rounds = const [],
}) => ScoreSessionDetail(
  session: ScoreSession(
    id: 's1',
    gameTitle: 'Catan',
    targetScore: 10,
    scoringRule: ScoreRule.standard,
    status: status,
    startedAt: DateTime(2026),
  ),
  players: const [
    ScoreSessionPlayer(
      sessionId: 's1',
      playerId: 'a',
      playerName: 'Ana',
      seatOrder: 0,
    ),
    ScoreSessionPlayer(
      sessionId: 's1',
      playerId: 'b',
      playerName: 'Beto',
      seatOrder: 1,
    ),
  ],
  rounds: rounds,
);

ScoreRound _round(int number, Map<String, int> entries) => ScoreRound(
  id: 'r$number',
  sessionId: 's1',
  roundNumber: number,
  createdAt: DateTime(2026),
  entries: entries,
);

Future<String> _getText(HttpClient client, Uri uri) async {
  final request = await client.getUrl(uri);
  final response = await request.close();
  final body = await response.transform(utf8.decoder).join();
  expect(response.statusCode, HttpStatus.ok, reason: body);
  return body;
}

void main() {
  group('score share snapshot', () {
    test('sorts standings, rounds and winner flag', () {
      final state = buildScoreShareState(
        _detail(
          status: 'finished',
          rounds: [
            _round(1, {'a': 3, 'b': 7}),
            _round(2, {'a': 5, 'b': 1}),
          ],
        ),
        {'live': 'Live'},
      );
      expect(state['title'], 'Catan');
      expect(state['finished'], true);
      expect(state['roundNumber'], 2);
      final players = state['players'] as List;
      expect((players.first as Map)['name'], 'Ana');
      expect((players.first as Map)['total'], 8);
      expect((players.first as Map)['winner'], true);
      expect((players.last as Map)['lastRound'], 1);
      final rounds = state['rounds'] as List;
      expect((rounds.last as Map)['round'], 2);
    });

    test('chart series, colors and avatars without exposing paths', () {
      final state = buildScoreShareState(
        _detail(
          rounds: [
            _round(1, {'a': 4, 'b': 2}),
            _round(2, {'a': -1, 'b': 5}),
          ],
        ),
        {'live': 'Live'},
        avatars: const {
          'a': ScoreShareAvatar(emoji: '🦊'),
          'b': ScoreShareAvatar(
            imageBytes: [1, 2, 3],
            imageContentType: 'image/png',
          ),
        },
      );
      expect(state['suggestionsEnabled'], isTrue);
      final series = (state['chart'] as Map)['series'] as List;
      expect(series, hasLength(2));
      final ana = series.firstWhere((e) => (e as Map)['id'] == 'a') as Map;
      expect(ana['points'], [4, 3]);
      expect(ana['color'], scoreShareColor(0));
      expect(ana['avatarEmoji'], '🦊');
      expect(ana['avatarImage'], isFalse);
      final beto = series.firstWhere((e) => (e as Map)['id'] == 'b') as Map;
      expect(beto['points'], [2, 7]);
      expect(beto['color'], scoreShareColor(1));
      expect(beto['avatarImage'], isTrue);
      expect(beto['avatarUrl'], isNull);
      final players = state['players'] as List;
      final anaCard = players.firstWhere((e) => (e as Map)['id'] == 'a') as Map;
      expect(anaCard['avatarEmoji'], '🦊');
      expect(anaCard['avatarImage'], isFalse);
      final betoCard =
          players.firstWhere((e) => (e as Map)['id'] == 'b') as Map;
      expect(betoCard['avatarImage'], isTrue);
      expect(betoCard['avatarUrl'], isNull);
      // Photo bytes and filesystem paths never reach the snapshot.
      final encoded = jsonEncode(state);
      expect(encoded, isNot(contains('avatars/')));
      expect(encoded, isNot(contains('[1,2,3]')));
      final entries =
          ((state['rounds'] as List).first as Map)['entries'] as List;
      expect((entries.first as Map)['id'], 'a');
      expect((entries.first as Map)['avatarEmoji'], '🦊');
    });

    test('finished matches disable suggestions', () {
      final state = buildScoreShareState(_detail(status: 'finished'), {});
      expect(state['suggestionsEnabled'], isFalse);
    });

    test('free or finished matches expose no target progress', () {
      final state = buildScoreShareState(_detail(status: 'finished'), {});
      expect(state['target'], isNull);
      expect(state['rounds'], isEmpty);
    });
  });

  group('ScoreShareServer', () {
    late ScoreShareServer server;
    late HttpClient client;

    setUp(() {
      server = ScoreShareServer(
        bindAddress: InternetAddress.loopbackIPv4,
        publicHost: '127.0.0.1',
      );
      client = HttpClient();
    });

    tearDown(() async {
      client.close(force: true);
      await server.stop();
    });

    test('serves HTML page, state JSON and scopes routes by token', () async {
      expect(server.session, isNull);
      // Updating while stopped is a safe no-op.
      server.update(_detail());
      final session = (await server.start(
        detail: _detail(
          rounds: [
            _round(1, {'a': 4, 'b': 2}),
          ],
        ),
        labels: {'live': 'Live'},
      ))!;
      expect(server.isRunning, isTrue);
      expect(server.session, session);
      expect(session.url, startsWith('http://127.0.0.1:'));

      final html = await _getText(client, Uri.parse(session.url));
      expect(html, contains('EventSource'));
      expect(html, contains('/s/${session.token}/events'));
      expect(html, contains('/s/${session.token}/state.json'));
      expect(html, isNot(contains('fetch("/write')));

      final stateBody = await _getText(
        client,
        Uri.parse('${session.url}/state.json'),
      );
      final state = jsonDecode(stateBody) as Map<String, dynamic>;
      expect(state['title'], 'Catan');
      expect((state['players'] as List).first['total'], 4);

      final wrong = await client.getUrl(
        Uri.parse(session.url.replaceFirst(session.token, 'wrong-token')),
      );
      final wrongRes = await wrong.close();
      await wrongRes.drain<void>();
      expect(wrongRes.statusCode, HttpStatus.notFound);

      final post = await client.postUrl(Uri.parse(session.url));
      final postRes = await post.close();
      await postRes.drain<void>();
      expect(postRes.statusCode, HttpStatus.methodNotAllowed);

      final origin = Uri.parse(session.url);
      final favicon = await client.getUrl(origin.replace(path: '/favicon.ico'));
      final faviconRes = await favicon.close();
      await faviconRes.drain<void>();
      expect(faviconRes.statusCode, HttpStatus.noContent);

      final head = await client.headUrl(Uri.parse(session.url));
      final headRes = await head.close();
      expect(headRes.statusCode, HttpStatus.ok);
      expect(headRes.contentLength, greaterThan(0));
      await headRes.drain<void>();
    });

    test('empty public host falls back to the bind address', () async {
      final local = ScoreShareServer(
        bindAddress: InternetAddress.loopbackIPv4,
        publicHost: '  ',
      );
      try {
        final session = await local.start(detail: _detail(), labels: {});
        expect(session!.url, startsWith('http://127.0.0.1:'));
      } finally {
        await local.stop();
      }
    });

    test('pushes live updates over SSE and stops cleanly', () async {
      final session = (await server.start(
        detail: _detail(),
        labels: {'live': 'Live'},
      ))!;
      final request = await client.getUrl(Uri.parse('${session.url}/events'));
      final response = await request.close();
      expect(response.statusCode, HttpStatus.ok);
      expect(response.headers.contentType?.mimeType, 'text/event-stream');

      final lines = StreamIterator<String>(
        response.transform(utf8.decoder).transform(const LineSplitter()),
      );
      Future<Map<String, dynamic>> nextState() async {
        for (var i = 0; i < 10; i++) {
          final moved = await lines.moveNext().timeout(
            const Duration(seconds: 5),
          );
          if (!moved) fail('SSE stream closed before data arrived');
          final line = lines.current;
          if (line.startsWith('data: ')) {
            return jsonDecode(line.substring(6)) as Map<String, dynamic>;
          }
        }
        fail('No state event received');
      }

      final initial = await nextState();
      expect((initial['players'] as List).first['total'], 0);

      server.update(
        _detail(
          rounds: [
            _round(1, {'a': 6, 'b': 4}),
          ],
        ),
      );
      final updated = await nextState();
      expect((updated['players'] as List).first['total'], 6);
      expect((updated['players'] as List).last['total'], 4);

      await lines.cancel();
      await server.stop();
      expect(server.isRunning, isFalse);
    });

    Future<(int, Map<String, dynamic>)> suggest(
      String url,
      Object? body, {
      String contentType = 'application/json',
    }) async {
      final request = await client.postUrl(Uri.parse('$url/suggest'));
      request.headers.set(HttpHeaders.contentTypeHeader, contentType);
      request.write(body is String ? body : jsonEncode(body));
      final response = await request.close();
      final text = await response.transform(utf8.decoder).join();
      Map<String, dynamic> decoded = {};
      try {
        decoded = jsonDecode(text) as Map<String, dynamic>;
      } catch (_) {}
      return (response.statusCode, decoded);
    }

    test('page carries chart, avatar and suggestion hooks', () async {
      final session = (await server.start(
        detail: _detail(
          rounds: [
            _round(1, {'a': 4, 'b': 2}),
          ],
        ),
        labels: {'live': 'Live'},
        avatars: const {
          'a': ScoreShareAvatar(emoji: '🦊'),
          'b': ScoreShareAvatar(
            imageBytes: [137, 80, 78, 71],
            imageContentType: 'image/png',
          ),
        },
      ))!;
      final html = await _getText(client, Uri.parse(session.url));
      expect(html, contains('id="chart-section"'));
      expect(html, contains('renderChart'));
      expect(html, contains('id="replay-bar"'));
      expect(html, contains('id="replay-restart"'));
      expect(html, contains('id="replay-toggle"'));
      expect(html, contains('id="chart-avatars"'));
      expect(html, contains('startReplay'));
      expect(html, contains('sessionStorage'));
      expect(html, contains('id="suggest-section"'));
      expect(html, contains('/s/${session.token}/suggest'));
      expect(html, contains('/s/${session.token}/avatar/'));

      // Photo bytes come from the token-scoped route only.
      final avatarRequest = await client.getUrl(
        Uri.parse('${session.url}/avatar/b'),
      );
      final avatarResponse = await avatarRequest.close();
      final avatarBytes = await avatarResponse.fold<List<int>>(
        [],
        (all, chunk) => all..addAll(chunk),
      );
      expect(avatarResponse.statusCode, HttpStatus.ok);
      expect(avatarResponse.headers.contentType?.mimeType, 'image/png');
      expect(avatarBytes, [137, 80, 78, 71]);

      final emojiRequest = await client.getUrl(
        Uri.parse('${session.url}/avatar/a'),
      );
      final emojiResponse = await emojiRequest.close();
      await emojiResponse.drain<void>();
      expect(emojiResponse.statusCode, HttpStatus.notFound);

      final wrongToken = await client.getUrl(
        Uri.parse(
          '${session.url.replaceFirst(session.token, 'wrong-token')}/avatar/b',
        ),
      );
      final wrongResponse = await wrongToken.close();
      await wrongResponse.drain<void>();
      expect(wrongResponse.statusCode, HttpStatus.notFound);
    });

    test('suggestions queue for host review, resend replaces', () async {
      final queue = <List<ScoreShareSuggestion>>[];
      final session = (await server.start(
        detail: _detail(
          rounds: [
            _round(1, {'a': 4, 'b': 2}),
          ],
        ),
        labels: {},
        onSuggestionsChanged: queue.add,
      ))!;

      final (status, body) = await suggest(session.url, {
        'playerId': 'a',
        'points': 12,
        'round': 2,
      });
      expect(status, HttpStatus.accepted);
      expect(body['ok'], isTrue);
      expect(server.suggestions, hasLength(1));
      expect(server.suggestions.single.points, 12);
      expect(server.suggestions.single.roundNumber, 2);
      expect(queue.last.single.playerName, 'Ana');

      // Same player resending replaces instead of stacking.
      await suggest(session.url, {'playerId': 'a', 'points': 9, 'round': 2});
      expect(server.suggestions, hasLength(1));
      expect(server.suggestions.single.points, 9);

      await suggest(session.url, {'playerId': 'b', 'points': -3, 'round': 2});
      expect(server.suggestions, hasLength(2));

      // Host approves/rejects by removing from the queue.
      server.removeSuggestion('a');
      expect(server.suggestions.single.playerId, 'b');

      // Launching the round (round count moves) clears the queue.
      server.update(
        _detail(
          rounds: [
            _round(1, {'a': 4, 'b': 2}),
            _round(2, {'a': 9, 'b': -3}),
          ],
        ),
      );
      expect(server.suggestions, isEmpty);
      expect(queue.last, isEmpty);
    });

    test('suggestion validation rejects abuse and stale rounds', () async {
      final session = (await server.start(detail: _detail(), labels: {}))!;
      expect(
        (await suggest(session.url, {'playerId': 'zz', 'points': 1})).$1,
        HttpStatus.badRequest,
      );
      expect(
        (await suggest(session.url, {'playerId': 'a', 'points': 1.5})).$1,
        HttpStatus.badRequest,
      );
      expect(
        (await suggest(session.url, {'playerId': 'a', 'points': '7'})).$1,
        HttpStatus.badRequest,
      );
      expect(
        (await suggest(session.url, {'playerId': 'a', 'points': 99999})).$1,
        HttpStatus.badRequest,
      );
      expect(
        (await suggest(session.url, {
          'playerId': 'a',
          'points': 1,
          'round': 7,
        })).$1,
        HttpStatus.conflict,
      );
      expect(
        (await suggest(session.url, 'not json')).$1,
        HttpStatus.badRequest,
      );
      expect(
        (await suggest(session.url, {
          'playerId': 'a',
          'points': 1,
        }, contentType: 'text/plain')).$1,
        HttpStatus.unsupportedMediaType,
      );
      expect(server.suggestions, isEmpty);

      // Finished match: no more suggestions.
      server.update(_detail(status: 'finished'));
      expect(
        (await suggest(session.url, {'playerId': 'a', 'points': 1})).$1,
        HttpStatus.conflict,
      );
    });

    test('suggestion rate limit stops flooding', () async {
      final session = (await server.start(detail: _detail(), labels: {}))!;
      var lastStatus = 0;
      for (var i = 0; i < 20; i++) {
        lastStatus = (await suggest(session.url, {
          'playerId': 'a',
          'points': i,
          'round': 1,
        })).$1;
        if (lastStatus == HttpStatus.tooManyRequests) break;
      }
      expect(lastStatus, HttpStatus.tooManyRequests);
      // The queue still holds a single (replaced) suggestion.
      expect(server.suggestions, hasLength(1));
    });

    test('starting again reuses the running endpoint', () async {
      final first = (await server.start(detail: _detail(), labels: {}))!;
      final second = (await server.start(detail: _detail(), labels: {}))!;
      expect(second.url, first.url);
      expect(second.token, first.token);
    });

    test('host-only routes, method guards and SSE HEAD', () async {
      final session = (await server.start(detail: _detail(), labels: {}))!;
      for (final route in ['finish', 'abandon', 'undo']) {
        final request = await client.postUrl(
          Uri.parse('${session.url}/$route'),
        );
        final response = await request.close();
        final body = await response.transform(utf8.decoder).join();
        expect(response.statusCode, HttpStatus.forbidden, reason: route);
        expect(jsonDecode(body)['error'], 'host_only');
      }
      for (final route in ['suggest', 'join', 'round']) {
        final request = await client.getUrl(Uri.parse('${session.url}/$route'));
        final response = await request.close();
        await response.drain<void>();
        expect(response.statusCode, HttpStatus.methodNotAllowed, reason: route);
        expect(response.headers.value(HttpHeaders.allowHeader), 'POST');
      }
      final head = await client.headUrl(Uri.parse('${session.url}/events'));
      final headRes = await head.close();
      await headRes.drain<void>();
      expect(headRes.statusCode, HttpStatus.ok);
    });

    test('guest join, auth, suggestion and round validations', () async {
      final guestEvents = <List<ScoreGuest>>[];
      final session = (await server.start(
        detail: _detail(),
        labels: {},
        onGuestsChanged: guestEvents.add,
      ))!;

      Future<(int, Map<String, dynamic>)> postRaw(
        String path,
        Object? body, {
        String? guestToken,
        String contentType = 'application/json',
        int? declaredLength,
      }) async {
        final request = await client.postUrl(Uri.parse('${session.url}/$path'));
        request.headers.set(HttpHeaders.contentTypeHeader, contentType);
        if (guestToken != null) {
          request.headers.set('x-guest-token', guestToken);
        }
        if (body is String) {
          request.write(body);
        } else {
          request.write(jsonEncode(body));
        }
        final response = await request.close();
        final text = await response.transform(utf8.decoder).join();
        Map<String, dynamic> decoded = {};
        try {
          decoded = jsonDecode(text) as Map<String, dynamic>;
        } catch (_) {}
        expect(response.statusCode, isNot(0));
        return (response.statusCode, decoded);
      }

      // Join body validation.
      expect(
        (await postRaw('join', {}, contentType: 'text/plain')).$1,
        HttpStatus.unsupportedMediaType,
      );
      expect((await postRaw('join', 'not json')).$1, HttpStatus.badRequest);
      expect((await postRaw('join', '[]')).$1, HttpStatus.badRequest);
      expect(
        (await postRaw('join', 'x' * 5000)).$1,
        HttpStatus.requestEntityTooLarge,
      );
      expect(
        (await postRaw('join', {'playerId': 'nobody'})).$1,
        HttpStatus.badRequest,
      );

      final joinRequest = await client.postUrl(
        Uri.parse('${session.url}/join'),
      );
      joinRequest.headers.set(
        HttpHeaders.contentTypeHeader,
        'application/json',
      );
      joinRequest.write(jsonEncode({'playerId': 'a', 'displayName': 'x' * 80}));
      final joinResponse = await joinRequest.close();
      final joined = jsonDecode(
        await joinResponse.transform(utf8.decoder).join(),
      ) as Map<String, dynamic>;
      expect(joinResponse.statusCode, HttpStatus.ok);
      final guestToken = joined['guestToken'] as String;
      final guest = joined['guest'] as Map<String, dynamic>;
      expect((guest['displayName'] as String).length, 60);
      expect(guestEvents, isNotEmpty);
      final guestId = guest['id'] as String;

      // /me without and with a guest token.
      final meAnon = await client.getUrl(Uri.parse('${session.url}/me'));
      final meAnonRes = await meAnon.close();
      await meAnonRes.drain<void>();
      expect(meAnonRes.statusCode, HttpStatus.forbidden);

      final meRequest = await client.getUrl(Uri.parse('${session.url}/me'));
      meRequest.headers.set('x-guest-token', guestToken);
      final meRes = await meRequest.close();
      final meBody = jsonDecode(
        await meRes.transform(utf8.decoder).join(),
      ) as Map<String, dynamic>;
      expect(meRes.statusCode, HttpStatus.ok);
      expect(meBody['guest']['id'], guestId);

      // Suggestion parser branches: unknown token, oversized and non-map.
      expect(
        (await postRaw('suggest', {
          'playerId': 'a',
          'points': 1,
        }, guestToken: 'bad-token')).$1,
        HttpStatus.forbidden,
      );
      expect(
        (await postRaw('suggest', 'x' * 1500, guestToken: guestToken)).$1,
        HttpStatus.requestEntityTooLarge,
      );
      expect(
        (await postRaw('suggest', '[]', guestToken: guestToken)).$1,
        HttpStatus.badRequest,
      );

      // Guest round validation paths.
      server.setGuestRole(guestId, ScoreGuestRole.editor);
      expect(
        (await postRaw('round', 'x' * 9000, guestToken: guestToken)).$1,
        HttpStatus.requestEntityTooLarge,
      );
      expect(
        (await postRaw('round', 'not json', guestToken: guestToken)).$1,
        HttpStatus.badRequest,
      );
      expect(
        (await postRaw('round', {'round': 1}, guestToken: guestToken)).$1,
        HttpStatus.badRequest,
      );
      expect(
        (await postRaw('round', {
          'round': 1,
          'entries': {'zz': 1},
        }, guestToken: guestToken)).$1,
        HttpStatus.badRequest,
      );
      expect(
        (await postRaw('round', {
          'round': 1,
          'entries': {'a': 1.5},
        }, guestToken: guestToken)).$1,
        HttpStatus.badRequest,
      );
      // No host callback yet.
      expect(
        (await postRaw('round', {
          'round': 1,
          'entries': {'a': 3, 'b': 2},
        }, guestToken: guestToken)).$1,
        HttpStatus.conflict,
      );
      expect(
        (await postRaw(
          'round',
          {},
          contentType: 'text/plain',
          guestToken: guestToken,
        )).$1,
        HttpStatus.unsupportedMediaType,
      );

      // Restart while running updates callbacks and reports host rejection.
      var suggestionsCallback = false;
      var guestsCallback = false;
      await server.start(
        detail: _detail(),
        labels: {},
        onSuggestionsChanged: (_) => suggestionsCallback = true,
        onGuestsChanged: (_) => guestsCallback = true,
        onGuestRound: (_) async =>
            const ScoreGuestRoundResult.rejected('rejected_by_host'),
      );
      server.setGuestRole(guestId, ScoreGuestRole.editor);
      expect(guestsCallback, isTrue);
      final newSuggestion = await postRaw('suggest', {
        'playerId': 'a',
        'points': 2,
        'round': 1,
      }, guestToken: guestToken);
      expect(newSuggestion.$1, HttpStatus.accepted);
      expect(suggestionsCallback, isTrue);
      final rejected = await postRaw('round', {
        'round': 1,
        'entries': {'a': 4, 'b': 2},
      }, guestToken: guestToken);
      expect(rejected.$1, HttpStatus.conflict);
      expect(rejected.$2['error'], 'rejected_by_host');

      // Callback applying the round succeeds.
      await server.start(
        detail: _detail(),
        labels: {},
        onGuestRound: (_) async => const ScoreGuestRoundResult.applied(),
      );
      final applied = await postRaw('round', {
        'round': 1,
        'entries': {'a': 4, 'b': 2},
      }, guestToken: guestToken);
      expect(applied.$1, HttpStatus.ok);
      expect(applied.$2['ok'], isTrue);

      // Revoked token loses /me and suggestions.
      server.revokeGuest(guestId);
      final revoked = await client.getUrl(Uri.parse('${session.url}/me'));
      revoked.headers.set('x-guest-token', guestToken);
      final revokedRes = await revoked.close();
      await revokedRes.drain<void>();
      expect(revokedRes.statusCode, HttpStatus.forbidden);
      expect(
        (await postRaw('suggest', {
          'playerId': 'a',
          'points': 1,
        }, guestToken: guestToken)).$1,
        HttpStatus.forbidden,
      );
    });
  });
}
