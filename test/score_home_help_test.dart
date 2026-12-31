import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:boardpocket/data/database/database_helper.dart';
import 'package:boardpocket/data/database/web_database.dart';
import 'package:boardpocket/data/models/player.dart';
import 'package:boardpocket/data/models/score_session.dart';
import 'package:boardpocket/data/repositories/score_repository.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/player_provider.dart';
import 'package:boardpocket/presentation/providers/score_provider.dart';
import 'package:boardpocket/presentation/screens/score_screen.dart';

import 'helpers/fake_repositories.dart';
import 'helpers/test_app.dart';

Future<({ScoreProvider score, PlayerProvider players, GameProvider games})>
_providers({required bool withMatch}) async {
  SharedPreferences.setMockInitialValues({});
  final helper = DatabaseHelper.withInterface(WebDatabase());
  final score = ScoreProvider(
    repository: ScoreRepository(databaseHelper: helper),
  );
  final players = PlayerProvider(repository: MockPlayerRepository());
  await players.loadPlayers();
  final games = GameProvider(repository: MockGameRepository());
  await games.loadGames();
  if (withMatch) {
    final ana = Player(id: 'a', name: 'Ana', createdAt: DateTime(2026));
    final beto = Player(id: 'b', name: 'Beto', createdAt: DateTime(2026));
    await score.create(
      title: 'Catan',
      players: [ana, beto],
      mode: ScoreMode.free,
    );
    await score.addRound({'a': 10, 'b': 5});
    await score.finish();
    score.clearDetail();
  }
  await score.loadActive();
  return (score: score, players: players, games: games);
}

Widget Function(Widget) _wrap(
  ({ScoreProvider score, PlayerProvider players, GameProvider games}) seeded,
) =>
    (app) => MultiProvider(
      providers: [
        ChangeNotifierProvider<ScoreProvider>.value(value: seeded.score),
        ChangeNotifierProvider<PlayerProvider>.value(value: seeded.players),
        ChangeNotifierProvider<GameProvider>.value(value: seeded.games),
      ],
      child: app,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('empty score home shows tutorial and help dialog', (
    tester,
  ) async {
    final seeded = await _providers(withMatch: false);
    await pumpTestApp(
      tester,
      const ScoreScreen(asTab: true),
      locale: const Locale('en'),
      providers: _wrap(seeded),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('score-empty-state')), findsOneWidget);
    expect(find.text('Your table starts here'), findsOneWidget);
    expect(find.byKey(const ValueKey('score-help-button')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('score-help-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('score-help-dialog')), findsOneWidget);
    expect(find.text('How it works'), findsWidgets);
    expect(find.text('Pick the game and who is playing'), findsWidgets);
  });

  testWidgets('tutorial leaves the home once matches exist; help keeps it', (
    tester,
  ) async {
    final seeded = await _providers(withMatch: true);
    await pumpTestApp(
      tester,
      const ScoreScreen(asTab: true),
      locale: const Locale('en'),
      providers: _wrap(seeded),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('score-empty-state')), findsNothing);
    expect(find.text('Your table starts here'), findsNothing);
    expect(find.text('Catan'), findsWidgets);
    expect(find.byKey(const ValueKey('score-help-button')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('score-help-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('score-help-dialog')), findsOneWidget);
    expect(find.text('Your table starts here'), findsWidgets);
    expect(
      find.text('Crown the winner and save it to history'),
      findsOneWidget,
    );
  });
}
