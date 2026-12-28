import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:boardpocket/data/database/database_helper.dart';
import 'package:boardpocket/data/database/web_database.dart';
import 'package:boardpocket/data/models/player.dart';
import 'package:boardpocket/data/repositories/interfaces/player_repository_interface.dart';
import 'package:boardpocket/data/repositories/score_repository.dart';
import 'package:boardpocket/data/services/score_share_server_types.dart';
import 'package:boardpocket/data/services/score_sync_client.dart';
import 'package:boardpocket/presentation/providers/player_provider.dart';
import 'package:boardpocket/presentation/providers/score_provider.dart';
import 'package:boardpocket/presentation/screens/score_guest_screen.dart';

import 'helpers/test_app.dart';

class _FakePlayers implements IPlayerRepository {
  final List<Player> items;
  _FakePlayers(this.items);
  @override
  Future<Player> create(Player player) async {
    items.add(player);
    return player;
  }

  @override
  Future<List<Player>> getAll() async => items;
  @override
  Future<void> delete(String id) async => items.removeWhere((p) => p.id == id);
}

class _FakeClient extends ScoreSyncClient {
  _FakeClient() : super(shareUrl: 'http://192.168.0.2:1234/s/tok/');

  ScoreGuestRole role = ScoreGuestRole.suggester;
  String status = 'active';
  bool failConnect = false;
  bool failJoin = false;
  bool revoked = false;
  String? suggestError;
  String? launchError;
  final List<Map<String, int>> launched = [];
  final List<int> suggested = [];
  int rounds = 1;

  Map<String, Object?> get _state => {
    'title': 'Flip 7',
    'session': {
      'id': 's1',
      'gameTitle': 'Flip 7',
      'mode': 'target',
      'targetScore': 200,
      'status': status,
      'startedAt': DateTime(2026).millisecondsSinceEpoch,
      'finishedAt': status == 'finished'
          ? DateTime(2026, 1, 2).millisecondsSinceEpoch
          : null,
    },
    'roster': [
      {'id': 'a', 'name': 'Ana', 'seatOrder': 0, 'avatarEmoji': '🦊'},
      {'id': 'b', 'name': 'Beto', 'seatOrder': 1},
    ],
    'rounds': [
      for (var i = 1; i <= rounds; i++)
        {
          'round': i,
          'entries': [
            {'id': 'a', 'points': 10},
            {'id': 'b', 'points': 7},
          ],
        },
    ],
  };

  ScoreGuest _guest() => ScoreGuest(
    id: 'g1',
    playerId: 'b',
    playerName: 'Beto',
    role: role,
    joinedAt: DateTime(2026),
    lastSeenAt: DateTime(2026),
  );

  @override
  Future<Map<String, Object?>> fetchState() async {
    if (failConnect) throw const ScoreSyncException('unreachable');
    return _state;
  }

  @override
  Future<ScoreGuest> join({String? playerId, String? displayName}) async {
    if (failJoin) throw const ScoreSyncException('join_failed');
    guest = _guest();
    return guest!;
  }

  @override
  Future<ScoreGuest> refreshMe() async {
    if (revoked) throw const ScoreSyncException('guest_revoked', 403);
    guest = _guest();
    return guest!;
  }

  @override
  Future<void> suggest({
    required String playerId,
    required int points,
    required int round,
  }) async {
    if (suggestError != null) throw ScoreSyncException(suggestError!);
    suggested.add(points);
  }

  @override
  Future<void> launchRound({
    required int round,
    required Map<String, int> entries,
  }) async {
    if (launchError != null) throw ScoreSyncException(launchError!);
    launched.add(entries);
    rounds++;
  }

  @override
  void close() {}
}

Future<void> _pump(
  WidgetTester tester,
  _FakeClient client, {
  List<Player>? people,
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(900, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await pumpTestApp(
    tester,
    ScoreGuestScreen(
      initialLink: 'http://192.168.0.2:1234/s/tok',
      clientFactory: (_) => client,
    ),
    providers: (app) => MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => PlayerProvider(repository: _FakePlayers(people ?? [])),
        ),
        ChangeNotifierProvider(
          create: (_) => ScoreProvider(
            repository: ScoreRepository(
              databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
            ),
          ),
        ),
      ],
      child: app,
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _connectAndJoin(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('score-join-connect')));
  await tester.pumpAndSettle();
  expect(find.text('Ana'), findsWidgets);
  await tester.tap(find.text('Beto').last);
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('score-join-enter')));
  await tester.pumpAndSettle();
}

Future<void> _dispose(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump();
}

void main() {
  testWidgets('connect failure shows error; join failure too', (tester) async {
    final client = _FakeClient()..failConnect = true;
    await _pump(tester, client);
    await tester.tap(find.byKey(const ValueKey('score-join-connect')));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);

    client.failConnect = false;
    client.failJoin = true;
    await tester.pump(const Duration(seconds: 5));
    await _connectAndJoin(tester);
    expect(find.byType(SnackBar), findsOneWidget);
    await _dispose(tester);
  });

  testWidgets('suggester suggests, host promotes, editor launches', (
    tester,
  ) async {
    final client = _FakeClient();
    await _pump(tester, client);
    await _connectAndJoin(tester);
    expect(find.byKey(const ValueKey('score-guest-suggest')), findsOneWidget);
    // No host-only actions for the guest.
    expect(find.textContaining('Finish'), findsNothing);

    // Invalid points.
    await tester.enterText(
      find.byKey(const ValueKey('score-guest-suggest')),
      'abc',
    );
    await tester.tap(find.byKey(const ValueKey('score-guest-suggest-send')));
    await tester.pumpAndSettle();
    expect(client.suggested, isEmpty);
    await tester.pump(const Duration(seconds: 5));

    // Valid suggestion.
    await tester.enterText(
      find.byKey(const ValueKey('score-guest-suggest')),
      '12',
    );
    await tester.tap(find.byKey(const ValueKey('score-guest-suggest-send')));
    await tester.pumpAndSettle();
    expect(client.suggested, [12]);
    await tester.pump(const Duration(seconds: 5));

    // Stale suggestion error.
    client.suggestError = 'stale_round';
    await tester.enterText(
      find.byKey(const ValueKey('score-guest-suggest')),
      '3',
    );
    await tester.tap(find.byKey(const ValueKey('score-guest-suggest-send')));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    client.suggestError = null;

    // Host promotes: polling picks up editor role.
    client.role = ScoreGuestRole.editor;
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('score-guest-launch')), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('score-guest-round-a')),
      '20',
    );
    await tester.enterText(
      find.byKey(const ValueKey('score-guest-round-b')),
      '5',
    );
    await tester.tap(find.byKey(const ValueKey('score-guest-launch')));
    await tester.pumpAndSettle();
    expect(client.launched, [
      {'a': 20, 'b': 5},
    ]);
    await tester.pump(const Duration(seconds: 5));

    // Stale launch error.
    client.launchError = 'stale_round';
    await tester.tap(find.byKey(const ValueKey('score-guest-launch')));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);
    await _dispose(tester);
  });

  testWidgets('viewer sees standings only; revocation is shown', (
    tester,
  ) async {
    final client = _FakeClient()..role = ScoreGuestRole.viewer;
    await _pump(tester, client);
    await _connectAndJoin(tester);
    expect(find.byKey(const ValueKey('score-guest-suggest')), findsNothing);
    expect(find.byKey(const ValueKey('score-guest-launch')), findsNothing);
    expect(find.byKey(const ValueKey('score-guest-leave')), findsOneWidget);

    client.revoked = true;
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pumpAndSettle();
    // Revoked banner appears (error-colored text present).
    expect(find.byKey(const ValueKey('score-guest-leave')), findsOneWidget);
    await _dispose(tester);
  });

  testWidgets('finished match: save copy with people mapping', (tester) async {
    final client = _FakeClient()..status = 'finished';
    final people = [
      Player(id: 'p-ana', name: 'Ana', createdAt: DateTime(2026)),
    ];
    await _pump(tester, client, people: people);
    await _connectAndJoin(tester);
    expect(find.byKey(const ValueKey('score-guest-save-copy')), findsOneWidget);
    expect(find.byKey(const ValueKey('score-guest-suggest')), findsNothing);

    // Cancel first.
    await tester.tap(find.byKey(const ValueKey('score-guest-save-copy')));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(people, hasLength(1));

    // Confirm: Ana maps to existing, Beto imported as new.
    await tester.tap(find.byKey(const ValueKey('score-guest-save-copy')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('score-guest-save-copy-confirm')),
    );
    await tester.pumpAndSettle();
    expect(people.map((p) => p.name), containsAll(['Ana', 'Beto']));
    expect(find.byKey(const ValueKey('score-guest-save-copy')), findsNothing);
    await _dispose(tester);
  });

  group('ScoreSyncClient units', () {
    test('invalid link and exception text', () {
      expect(
        () => ScoreSyncClient(shareUrl: 'not a url'),
        throwsA(isA<ScoreSyncException>()),
      );
      expect(const ScoreSyncException('x', 403).toString(), contains('403'));
    });

    test('join sends displayName, errors decode, non-json body', () async {
      final requests = <http.Request>[];
      final mock = MockClient((request) async {
        requests.add(request);
        if (request.url.path.endsWith('/join')) {
          return http.Response(
            jsonEncode({
              'guestToken': 'gt',
              'guest': {
                'id': 'g1',
                'playerId': 'b',
                'playerName': 'Beto',
                'role': 'editor',
              },
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/me')) {
          return http.Response(jsonEncode({'error': 'guest_revoked'}), 403);
        }
        return http.Response('oops', 500);
      });
      final client = ScoreSyncClient(
        shareUrl: 'http://h/s/tok?x=1#frag',
        client: mock,
      );
      final guest = await client.join(playerId: 'b', displayName: ' Beto ');
      expect(guest.role, ScoreGuestRole.editor);
      expect(client.guestToken, 'gt');
      expect(requests.single.body, contains('Beto'));
      await expectLater(
        client.refreshMe(),
        throwsA(
          isA<ScoreSyncException>().having(
            (e) => e.error,
            'e',
            'guest_revoked',
          ),
        ),
      );
      await expectLater(
        client.fetchState(),
        throwsA(
          isA<ScoreSyncException>().having((e) => e.error, 'e', 'http_error'),
        ),
      );
      client.close();
    });

    test('detailFromState defaults, categories and sorting', () {
      final detail = ScoreSyncClient.detailFromState({
        'title': 'Catan',
        'session': {
          'id': 's9',
          'customCategories': [
            {'name': 'Cities', 'points': 2},
            'junk',
          ],
        },
        'roster': [
          {'id': 'b', 'name': 'Beto', 'seatOrder': 1, 'groupIndex': 2},
          {'id': 'a', 'name': 'Ana', 'seatOrder': 0},
          'junk',
        ],
        'rounds': [
          {
            'round': 2,
            'entries': [
              {'id': 'a', 'points': 3},
            ],
          },
          {'round': 1, 'entries': 'junk'},
        ],
      });
      expect(detail.session.gameTitle, 'Catan');
      expect(detail.players.map((p) => p.playerName), ['Ana', 'Beto']);
      expect(detail.rounds.map((r) => r.roundNumber), [1, 2]);
      expect(detail.session.customCategories, hasLength(1));

      final empty = ScoreSyncClient.detailFromState(const {});
      expect(empty.players, isEmpty);
      expect(empty.session.status, 'active');
    });
  });
}
