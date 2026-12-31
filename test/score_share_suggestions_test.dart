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
  final Map<String, ScoreShareSuggestion> _queue = {};
  Map<String, ScoreShareAvatar> lastAvatars = const {};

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
    lastAvatars = avatars;
    this.onSuggestionsChanged = onSuggestionsChanged;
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
}
