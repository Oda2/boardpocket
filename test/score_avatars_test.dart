import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:boardpocket/core/components/person_avatar.dart';
import 'package:boardpocket/data/database/database_helper.dart';
import 'package:boardpocket/data/database/web_database.dart';
import 'package:boardpocket/data/models/player.dart';
import 'package:boardpocket/data/models/score_session.dart';
import 'package:boardpocket/data/repositories/interfaces/player_repository_interface.dart';
import 'package:boardpocket/data/repositories/score_repository.dart';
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

ScoreSessionDetail _detail({bool finished = false}) {
  return ScoreSessionDetail(
    session: ScoreSession(
      id: 's1',
      gameTitle: 'Flip 7',
      mode: ScoreMode.target,
      targetScore: 200,
      status: finished ? 'finished' : 'active',
      startedAt: DateTime(2026),
      finishedAt: finished ? DateTime(2026, 1, 1, 1) : null,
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
        id: 'r0',
        sessionId: 's1',
        roundNumber: 1,
        createdAt: DateTime(2026),
        entries: const {'a': 210, 'b': 100},
      ),
    ],
  );
}

Future<void> _pump(WidgetTester tester, {required bool finished}) async {
  SharedPreferences.setMockInitialValues({});
  final players = [
    Player(id: 'a', name: 'Ana', createdAt: DateTime(2026), avatar: '🦊'),
    Player(
      id: 'b',
      name: 'Beto',
      createdAt: DateTime(2026),
      avatar: 'avatars/beto.png',
    ),
  ];
  final scoreProvider = ScoreProvider(
    repository: ScoreRepository(
      databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
    ),
  )..detail = _detail(finished: finished);
  await pumpTestApp(
    tester,
    const ScoreScreen(),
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
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('board shows each player avatar with placement badge', (
    tester,
  ) async {
    await _pump(tester, finished: false);

    // One avatar per standing card, emoji rendered as text.
    expect(find.byType(PersonAvatar), findsNWidgets(2));
    expect(find.text('🦊'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);

    // Round entry sheet: avatar next to every name being scored.
    await tester.tap(find.text('Add round'));
    await tester.pumpAndSettle();
    expect(find.byType(PersonAvatar), findsNWidgets(4));
    expect(find.text('🦊'), findsNWidgets(2));
  });

  testWidgets('finished board shows winner avatar in the banner', (
    tester,
  ) async {
    await _pump(tester, finished: true);

    expect(find.textContaining('Winner: Ana'), findsOneWidget);
    // Two standings + the winner banner avatar.
    expect(find.byType(PersonAvatar), findsNWidgets(3));
    expect(find.text('🦊'), findsNWidgets(2));
  });
}
