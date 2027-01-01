import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:boardpocket/data/database/database_helper.dart';
import 'package:boardpocket/data/database/web_database.dart';
import 'package:boardpocket/data/models/player.dart';
import 'package:boardpocket/data/models/score_session.dart';
import 'package:boardpocket/data/repositories/interfaces/player_repository_interface.dart';
import 'package:boardpocket/data/repositories/score_repository.dart';
import 'package:boardpocket/data/services/score_share_server.dart';
import 'package:boardpocket/data/services/score_share_server_types.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/player_provider.dart';
import 'package:boardpocket/presentation/providers/score_provider.dart';
import 'package:boardpocket/presentation/screens/score_screen.dart';

import 'helpers/fake_repositories.dart';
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

/// In-memory share server: the real HTTP queue is covered by
/// score_share_server_test; here the guest arrival is simulated by
/// pushing into the same queue the server would notify.
class _FakeShareServer extends ScoreShareServer {
  ScoreShareSession? _session;
  void Function(List<ScoreShareSuggestion>)? onSuggestionsChanged;
  void Function(List<ScoreGuest>)? onGuestsChanged;
  Future<ScoreGuestRoundResult> Function(ScoreGuestRound)? onGuestRound;
  final Map<String, ScoreShareSuggestion> _queue = {};
  Map<String, ScoreShareAvatar> lastAvatars = const {};
  final roleChanges = <(String, ScoreGuestRole)>[];
  final revoked = <String>[];
  bool failStart = false;

  @override
  bool get isRunning => _session != null;

  @override
  ScoreShareSession? get session => _session;

  @override
  List<ScoreShareSuggestion> get suggestions =>
      List.unmodifiable(_queue.values);

  @override
  Future<ScoreShareSession?> start({
    required ScoreSessionDetail detail,
    required Map<String, String> labels,
    Map<String, ScoreShareAvatar> avatars = const {},
    void Function(List<ScoreShareSuggestion>)? onSuggestionsChanged,
    void Function(List<ScoreGuest>)? onGuestsChanged,
    Future<ScoreGuestRoundResult> Function(ScoreGuestRound)? onGuestRound,
  }) async {
    if (failStart) throw StateError('server unavailable');
    lastAvatars = avatars;
    this.onSuggestionsChanged = onSuggestionsChanged;
    this.onGuestsChanged = onGuestsChanged;
    this.onGuestRound = onGuestRound;
    _session = const ScoreShareSession(
      url: 'http://192.168.0.10:8765/s/test-token',
      token: 'test-token',
    );
    return _session;
  }

  @override
  void update(
    ScoreSessionDetail detail, {
    Map<String, ScoreShareAvatar>? avatars,
  }) {}

  @override
  void removeSuggestion(String playerId) {
    if (_queue.remove(playerId) != null) {
      onSuggestionsChanged?.call(suggestions);
    }
  }

  @override
  void clearSuggestions() {
    if (_queue.isEmpty) return;
    _queue.clear();
    onSuggestionsChanged?.call(suggestions);
  }

  @override
  Future<void> stop() async {
    _session = null;
    _queue.clear();
  }

  void guestSuggests(ScoreShareSuggestion suggestion) {
    _queue[suggestion.playerId] = suggestion;
    onSuggestionsChanged?.call(suggestions);
  }

  void guestJoins(List<ScoreGuest> guests) {
    onGuestsChanged?.call(guests);
  }

  Future<ScoreGuestRoundResult> runGuestRound(ScoreGuestRound round) async {
    final callback = onGuestRound;
    if (callback == null) {
      return const ScoreGuestRoundResult.rejected('host_unavailable');
    }
    return callback(round);
  }

  @override
  void setGuestRole(String guestId, ScoreGuestRole role) {
    roleChanges.add((guestId, role));
  }

  @override
  void revokeGuest(String guestId) {
    revoked.add(guestId);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'guest suggestion is reviewed by host and pre-fills round entry',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final server = _FakeShareServer();
      final players = [
        Player(id: 'a', name: 'Ana', createdAt: DateTime(2026), avatar: '🦊'),
        Player(id: 'b', name: 'Beto', createdAt: DateTime(2026)),
      ];
      final scoreProvider =
          ScoreProvider(
              repository: ScoreRepository(
                databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
              ),
            )
            ..detail = ScoreSessionDetail(
              session: ScoreSession(
                id: 's1',
                gameTitle: 'Catan',
                mode: ScoreMode.target,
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
              rounds: [
                ScoreRound(
                  id: 'r1',
                  sessionId: 's1',
                  roundNumber: 1,
                  createdAt: DateTime(2026),
                  entries: const {'a': 10, 'b': 5},
                ),
              ],
            );
      await pumpTestApp(
        tester,
        ScoreScreen(shareServer: server),
        providers: (app) => MultiProvider(
          providers: [
            ChangeNotifierProvider(
              create: (_) => PlayerProvider(repository: _FakePlayers(players)),
            ),
            ChangeNotifierProvider(
              create: (_) => GameProvider(repository: MockGameRepository()),
            ),
            ChangeNotifierProvider<ScoreProvider>.value(value: scoreProvider),
          ],
          child: app,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('score-share-live-button')),
        findsOneWidget,
      );
      // Start sharing and close the QR dialog (server keeps running).
      await tester.tap(find.byKey(const ValueKey('score-share-live')));
      await tester.pumpAndSettle();
      expect(server.isRunning, isTrue);
      // Ana's emoji avatar travels to the shared page.
      expect(server.lastAvatars['a']?.emoji, '🦊');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // A guest suggests Ana's points for round 2.
      server.guestSuggests(
        ScoreShareSuggestion(
          playerId: 'a',
          playerName: 'Ana',
          points: 12,
          roundNumber: 2,
          receivedAt: DateTime(2026),
        ),
      );
      await tester.pumpAndSettle();

      // The suggestion waits in the host review card; nothing applied.
      expect(
        find.byKey(const ValueKey('score-suggestions-card')),
        findsOneWidget,
      );
      expect(find.text('Ana · +12'), findsOneWidget);
      expect(scoreProvider.detail!.rounds, hasLength(1));

      // Approve: card clears and the round entry is pre-filled.
      await tester.tap(
        find.byKey(const ValueKey('score-suggestion-approve-a')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('score-suggestions-card')),
        findsNothing,
      );

      await tester.tap(find.text('Add round'));
      await tester.pumpAndSettle();
      expect(find.text('Suggested: +12'), findsOneWidget);
      final fields = tester.widgetList<TextField>(find.byType(TextField));
      expect(fields.map((field) => field.controller?.text), contains('12'));
    },
  );

  testWidgets('host edits and rejects guest suggestions', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final server = _FakeShareServer();
    final players = [
      Player(id: 'a', name: 'Ana', createdAt: DateTime(2026)),
      Player(id: 'b', name: 'Beto', createdAt: DateTime(2026)),
    ];
    final scoreProvider =
        ScoreProvider(
            repository: ScoreRepository(
              databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
            ),
          )
          ..detail = ScoreSessionDetail(
            session: ScoreSession(
              id: 's1',
              gameTitle: 'Catan',
              mode: ScoreMode.target,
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
            rounds: const [],
          );
    await pumpTestApp(
      tester,
      ScoreScreen(shareServer: server),
      providers: (app) => MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) => PlayerProvider(repository: _FakePlayers(players)),
          ),
          ChangeNotifierProvider(
            create: (_) => GameProvider(repository: MockGameRepository()),
          ),
          ChangeNotifierProvider<ScoreProvider>.value(value: scoreProvider),
        ],
        child: app,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('score-share-live')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    // Unknown guest player falls back to a snapshot avatar and is rejected.
    server.guestSuggests(
      ScoreShareSuggestion(
        playerId: 'ghost',
        playerName: 'Ghost',
        points: 7,
        roundNumber: 1,
        receivedAt: DateTime(2026),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ghost · +7'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey('score-suggestion-reject-ghost')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('score-suggestions-card')), findsNothing);

    // Editing a suggestion approves the corrected value.
    server.guestSuggests(
      ScoreShareSuggestion(
        playerId: 'a',
        playerName: 'Ana',
        points: 12,
        roundNumber: 1,
        receivedAt: DateTime(2026),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('score-suggestion-edit-a')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Edit suggestion'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('score-suggestion-edit-field')),
      '25',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Approve'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('score-suggestions-card')), findsNothing);

    await tester.tap(find.text('Add round'));
    await tester.pumpAndSettle();
    final fields = tester.widgetList<TextField>(find.byType(TextField));
    expect(fields.map((field) => field.controller?.text), contains('25'));
  });

  testWidgets('live share forwards remote, inline and emoji avatar variants', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final server = _FakeShareServer();
    final players = [
      Player(
        id: 'a',
        name: 'Ana',
        createdAt: DateTime(2026),
        avatar: 'https://example.com/ana.png',
      ),
      Player(
        id: 'b',
        name: 'Beto',
        createdAt: DateTime(2026),
        avatar: 'data:image/png;base64,${base64Encode([1, 2, 3])}',
      ),
      Player(
        id: 'c',
        name: 'Caio',
        createdAt: DateTime(2026),
        avatar: 'data:image/png;base64,@@@',
      ),
      Player(
        id: 'd',
        name: 'Duda',
        createdAt: DateTime(2026),
        avatar: 'data:image/png;base64',
      ),
      Player(id: 'e', name: 'Eva', createdAt: DateTime(2026), avatar: '🦊'),
    ];
    final sessionPlayers = [
      for (var i = 0; i < players.length; i++)
        ScoreSessionPlayer(
          sessionId: 's1',
          playerId: players[i].id,
          playerName: players[i].name,
          seatOrder: i,
        ),
    ];
    final scoreProvider =
        ScoreProvider(
            repository: ScoreRepository(
              databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
            ),
          )
          ..detail = ScoreSessionDetail(
            session: ScoreSession(
              id: 's1',
              gameTitle: 'Catan',
              mode: ScoreMode.target,
              targetScore: 200,
              startedAt: DateTime(2026),
            ),
            players: sessionPlayers,
            rounds: const [],
          );
    await pumpTestApp(
      tester,
      ScoreScreen(shareServer: server),
      providers: (app) => MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) => PlayerProvider(repository: _FakePlayers(players)),
          ),
          ChangeNotifierProvider(
            create: (_) => GameProvider(repository: MockGameRepository()),
          ),
          ChangeNotifierProvider<ScoreProvider>.value(value: scoreProvider),
        ],
        child: app,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('score-share-live')));
    await tester.pumpAndSettle();

    final avatars = server.lastAvatars;
    expect(avatars['a']?.remoteUrl, 'https://example.com/ana.png');
    expect(avatars['b']?.imageBytes, [1, 2, 3]);
    expect(avatars['b']?.imageContentType, 'image/png');
    expect(avatars.containsKey('c'), isFalse);
    expect(avatars.containsKey('d'), isFalse);
    expect(avatars['e']?.emoji, '🦊');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
  });

  testWidgets('live share dialog handles guests, roles and guest rounds', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final server = _FakeShareServer();
    final players = [
      Player(id: 'a', name: 'Ana', createdAt: DateTime(2026)),
      Player(id: 'b', name: 'Beto', createdAt: DateTime(2026)),
    ];
    final scoreProvider = ScoreProvider(
      repository: ScoreRepository(
        databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
      ),
    );
    await scoreProvider.create(
      title: 'Catan',
      players: players,
      mode: ScoreMode.target,
      target: 200,
    );
    await pumpTestApp(
      tester,
      ScoreScreen(shareServer: server),
      providers: (app) => MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) => PlayerProvider(repository: _FakePlayers(players)),
          ),
          ChangeNotifierProvider(
            create: (_) => GameProvider(repository: MockGameRepository()),
          ),
          ChangeNotifierProvider<ScoreProvider>.value(value: scoreProvider),
        ],
        child: app,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('score-share-live')));
    await tester.pumpAndSettle();

    final guest = ScoreGuest(
      id: 'g1',
      displayName: 'Guest Ana',
      playerId: 'a',
      playerName: 'Ana',
      joinedAt: DateTime(2026),
      lastSeenAt: DateTime(2026),
      role: ScoreGuestRole.editor,
    );
    server.guestJoins([guest]);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('score-guest-g1')), findsOneWidget);
    expect(find.text('Guest Ana · Ana'), findsOneWidget);

    await tester.ensureVisible(find.text('Co-editor').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Co-editor').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Spectator').last);
    await tester.pumpAndSettle();
    expect(server.roleChanges, [('g1', ScoreGuestRole.viewer)]);

    final revoke = find.descendant(
      of: find.byKey(const ValueKey('score-guest-g1')),
      matching: find.byIcon(Icons.block),
    );
    await tester.ensureVisible(revoke);
    await tester.pumpAndSettle();
    await tester.tap(revoke);
    await tester.pumpAndSettle();
    expect(server.revoked, ['g1']);

    final applied = await server.runGuestRound(
      ScoreGuestRound(guest: guest, roundNumber: 1, entries: {'a': 5, 'b': 2}),
    );
    expect(applied.applied, isTrue);
    expect(scoreProvider.detail!.rounds, hasLength(1));
    final stale = await server.runGuestRound(
      ScoreGuestRound(guest: guest, roundNumber: 1, entries: {'a': 5, 'b': 2}),
    );
    expect(stale.applied, isFalse);
    expect(stale.error, 'stale_round');

    await tester.tap(find.byKey(const ValueKey('score-share-stop')));
    await tester.pumpAndSettle();
    expect(server.isRunning, isFalse);
    final inactive = await server.runGuestRound(
      ScoreGuestRound(guest: guest, roundNumber: 2, entries: {'a': 1, 'b': 1}),
    );
    expect(inactive.error, 'match_not_active');
  });

  testWidgets('live share start failure resets the button and shows an error', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final server = _FakeShareServer()..failStart = true;
    final players = [
      Player(id: 'a', name: 'Ana', createdAt: DateTime(2026)),
      Player(id: 'b', name: 'Beto', createdAt: DateTime(2026)),
    ];
    final scoreProvider =
        ScoreProvider(
            repository: ScoreRepository(
              databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
            ),
          )
          ..detail = ScoreSessionDetail(
            session: ScoreSession(
              id: 's1',
              gameTitle: 'Catan',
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
            rounds: const [],
          );
    await pumpTestApp(
      tester,
      ScoreScreen(shareServer: server),
      providers: (app) => MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) => PlayerProvider(repository: _FakePlayers(players)),
          ),
          ChangeNotifierProvider(
            create: (_) => GameProvider(repository: MockGameRepository()),
          ),
          ChangeNotifierProvider<ScoreProvider>.value(value: scoreProvider),
        ],
        child: app,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('score-share-live')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not start live sharing'), findsOneWidget);
    expect(find.byKey(const ValueKey('score-share-live-dialog')), findsNothing);
  });
}
