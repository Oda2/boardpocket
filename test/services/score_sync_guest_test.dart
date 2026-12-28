import 'dart:convert';
import 'dart:io';

import 'package:boardpocket/data/models/score_session.dart';
import 'package:boardpocket/data/services/score_share_server.dart';
import 'package:boardpocket/data/services/score_share_server_types.dart';
import 'package:boardpocket/data/services/score_sync_client.dart';
import 'package:flutter_test/flutter_test.dart';

ScoreSessionDetail _detail({List<ScoreRound> rounds = const []}) =>
    ScoreSessionDetail(
      session: ScoreSession(
        id: 's1',
        gameTitle: 'Flip 7',
        targetScore: 200,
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

void main() {
  group('score sync guest (app to app)', () {
    late ScoreShareServer server;
    late ScoreSessionDetail hostDetail;
    late String url;

    setUp(() async {
      hostDetail = _detail();
      server = ScoreShareServer(
        bindAddress: InternetAddress.loopbackIPv4,
        publicHost: '127.0.0.1',
      );
      final session = await server.start(
        detail: hostDetail,
        labels: const {'live': 'Live'},
        onGuestRound: (round) async {
          if (round.roundNumber != hostDetail.rounds.length + 1) {
            return const ScoreGuestRoundResult.rejected('stale_round');
          }
          hostDetail = _detail(
            rounds: [
              ...hostDetail.rounds,
              ScoreRound(
                id: 'r${round.roundNumber}',
                sessionId: 's1',
                roundNumber: round.roundNumber,
                createdAt: DateTime(2026),
                entries: round.entries,
              ),
            ],
          );
          server.update(hostDetail);
          return const ScoreGuestRoundResult.applied();
        },
      );
      url = session!.url;
    });

    tearDown(() async => server.stop());

    test('join claims player, suggester cannot launch, editor can, '
        'host redistributes', () async {
      final client = ScoreSyncClient(shareUrl: url);
      final guest = await client.join(playerId: 'b');
      expect(guest.role, ScoreGuestRole.suggester);
      expect(guest.playerName, 'Beto');
      expect(server.guests, hasLength(1));

      // Suggester launching a round is refused.
      await expectLater(
        client.launchRound(round: 1, entries: {'a': 1, 'b': 2}),
        throwsA(
          isA<ScoreSyncException>().having(
            (e) => e.error,
            'error',
            'editor_only',
          ),
        ),
      );

      // Suggesting for someone else is refused; own suggestion queues.
      await expectLater(
        client.suggest(playerId: 'a', points: 5, round: 1),
        throwsA(
          isA<ScoreSyncException>().having(
            (e) => e.error,
            'error',
            'suggest_only_for_yourself',
          ),
        ),
      );
      await client.suggest(playerId: 'b', points: 7, round: 1);
      expect(server.suggestions.single.points, 7);

      // Host promotes to co-editor; guest sees it via /me.
      server.setGuestRole(guest.id, ScoreGuestRole.editor);
      expect((await client.refreshMe()).role, ScoreGuestRole.editor);

      await client.launchRound(round: 1, entries: {'a': 10, 'b': 7});
      final detail = await client.fetchDetail();
      expect(detail.rounds, hasLength(1));
      expect(detail.rounds.single.entries, {'a': 10, 'b': 7});
      expect(detail.players.map((p) => p.playerName), ['Ana', 'Beto']);

      // Same round again: stale, host state wins.
      await expectLater(
        client.launchRound(round: 1, entries: {'a': 1, 'b': 1}),
        throwsA(
          isA<ScoreSyncException>().having(
            (e) => e.error,
            'error',
            'stale_round',
          ),
        ),
      );
      client.close();
    });

    test('guest can never finish/abandon/undo; viewer cannot suggest; '
        'revoked token dies', () async {
      final client = ScoreSyncClient(shareUrl: url);
      final guest = await client.join(playerId: 'a');
      server.setGuestRole(guest.id, ScoreGuestRole.editor);

      final http = HttpClient();
      for (final route in ['finish', 'abandon', 'undo']) {
        final request = await http.postUrl(Uri.parse('$url/$route'));
        request.headers.set('x-guest-token', client.guestToken!);
        final response = await request.close();
        final body =
            jsonDecode(await response.transform(utf8.decoder).join()) as Map;
        expect(response.statusCode, HttpStatus.forbidden, reason: route);
        expect(body['error'], 'host_only', reason: route);
      }
      http.close();

      server.setGuestRole(guest.id, ScoreGuestRole.viewer);
      await client.refreshMe();
      await expectLater(
        client.suggest(playerId: 'a', points: 3, round: 1),
        throwsA(
          isA<ScoreSyncException>().having(
            (e) => e.error,
            'error',
            'viewer_cannot_suggest',
          ),
        ),
      );

      server.revokeGuest(guest.id);
      expect(server.guests, isEmpty);
      await expectLater(
        client.refreshMe(),
        throwsA(
          isA<ScoreSyncException>().having(
            (e) => e.error,
            'error',
            'guest_revoked',
          ),
        ),
      );
      client.close();
    });

    test('state carries session+roster for native rebuild', () async {
      final client = ScoreSyncClient(shareUrl: url);
      final state = await client.fetchState();
      expect((state['session'] as Map)['gameTitle'], 'Flip 7');
      expect((state['roster'] as List), hasLength(2));
      final detail = ScoreSyncClient.detailFromState(state);
      expect(detail.session.targetScore, 200);
      expect(detail.players.first.playerName, 'Ana');
      client.close();
    });
  });
}
