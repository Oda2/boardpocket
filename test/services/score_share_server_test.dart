import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:boardpocket/data/models/score_rule.dart';
import 'package:boardpocket/data/models/score_session.dart';
import 'package:boardpocket/data/services/score_share_server.dart';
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

    test('starting again reuses the running endpoint', () async {
      final first = (await server.start(detail: _detail(), labels: {}))!;
      final second = (await server.start(detail: _detail(), labels: {}))!;
      expect(second.url, first.url);
      expect(second.token, first.token);
    });
  });
}
