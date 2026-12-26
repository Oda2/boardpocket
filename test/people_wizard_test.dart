import 'package:boardpocket/data/database/database_helper.dart';
import 'package:boardpocket/data/database/web_database.dart';
import 'package:boardpocket/data/models/player.dart';
import 'package:boardpocket/data/models/score_session.dart';
import 'package:boardpocket/data/repositories/player_repository.dart';
import 'package:boardpocket/data/repositories/score_repository.dart';
import 'package:boardpocket/data/services/player_stats.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/player_provider.dart';
import 'package:boardpocket/presentation/providers/score_provider.dart';
import 'package:boardpocket/presentation/screens/people_screen.dart';
import 'package:boardpocket/presentation/screens/score_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_repositories.dart';
import 'helpers/test_app.dart';

class _Seed {
  final DatabaseHelper helper;
  final PlayerRepository players;
  final ScoreRepository scores;
  final PlayerProvider playerProvider;
  final ScoreProvider scoreProvider;

  _Seed(this.helper)
    : players = PlayerRepository(databaseHelper: helper),
      scores = ScoreRepository(databaseHelper: helper),
      playerProvider = PlayerProvider(
        repository: PlayerRepository(databaseHelper: helper),
      ),
      scoreProvider = ScoreProvider(
        repository: ScoreRepository(databaseHelper: helper),
      );

  Widget Function(Widget) get providers =>
      (app) => MultiProvider(
        providers: [
          ChangeNotifierProvider<PlayerProvider>.value(value: playerProvider),
          ChangeNotifierProvider<ScoreProvider>.value(value: scoreProvider),
          ChangeNotifierProvider(
            create: (_) => GameProvider(repository: MockGameRepository()),
          ),
        ],
        child: app,
      );
}

Future<_Seed> _seed({bool withHistory = true}) async {
  SharedPreferences.setMockInitialValues({});
  // The plugin caches its instance across tests in one file; clear
  // it so a previous seed cannot leak players/sessions into this one.
  await (await SharedPreferences.getInstance()).clear();
  final seed = _Seed(DatabaseHelper.withInterface(WebDatabase()));
  await seed.players.create(
    Player(id: 'a', name: 'Ana', createdAt: DateTime(2026), isOwner: true),
  );
  await seed.players.create(
    Player(id: 'b', name: 'Beto', createdAt: DateTime(2026, 1, 2)),
  );
  await seed.players.create(
    Player(id: 'c', name: 'Caio', createdAt: DateTime(2026, 1, 3)),
  );
  if (withHistory) {
    Future<void> finished(
      String id,
      String title,
      DateTime day,
      List<(String, String, int, int)> rows,
    ) {
      return seed.scores.createSession(
        ScoreSession(
          id: id,
          gameTitle: title,
          targetScore: 200,
          status: 'finished',
          startedAt: day,
          finishedAt: day,
        ),
        [
          for (var i = 0; i < rows.length; i++)
            ScoreSessionPlayer(
              sessionId: id,
              playerId: rows[i].$1,
              playerName: rows[i].$2,
              seatOrder: i,
              finalTotal: rows[i].$3,
              placement: rows[i].$4,
            ),
        ],
      );
    }

    await finished('s1', 'Flip7', DateTime(2026, 1, 10), [
      ('a', 'Ana', 246, 1),
      ('b', 'Beto', 180, 2),
    ]);
    await finished('s2', 'Flip7', DateTime(2026, 1, 11), [
      ('a', 'Ana', 200, 2),
      ('b', 'Beto', 210, 1),
    ]);
    await finished('s3', 'Catan', DateTime(2026, 1, 12), [
      ('a', 'Ana', 12, 1),
      ('c', 'Caio', 10, 2),
      ('b', 'Beto', 8, 3),
    ]);
  }
  return seed;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('stats aggregate finished sessions per person and per game', () async {
    final seed = await _seed();
    final history = await seed.scores.getFinishedHistory();
    final ana = PlayerStatsCalculator.forPlayer('a', history);
    expect(ana.matches, 3);
    expect(ana.wins, 2);
    expect(ana.podiums, 3);
    expect(ana.bestScore, 246);
    expect(ana.averageScore, closeTo(152.67, 0.01));
    expect(ana.winRate, closeTo(2 / 3, 0.001));
    expect(ana.currentWinStreak, 1);
    expect(ana.byGame.first.title, 'Flip7');
    expect(ana.byGame.first.matches, 2);
    expect(ana.byGame.first.wins, 1);
    expect(ana.byGame.first.bestScore, 246);
    expect(ana.history.first.session.gameTitle, 'Catan');

    final nobody = PlayerStatsCalculator.forPlayer('zzz', history);
    expect(nobody.hasMatches, isFalse);
    expect(nobody.winRate, isNull);
  });

  testWidgets(
    'wizard: add, edit, remove people, learned preset, review and start',
    (tester) async {
      final seed = await _seed();
      await pumpTestApp(tester, const ScoreScreen(), providers: seed.providers);
      await tester.pumpAndSettle();

      // Step 1: who plays. Continue is locked below 2 people.
      expect(find.text('Who is playing?'), findsOneWidget);
      expect(find.text('Step 1 of 3'), findsOneWidget);
      expect(find.text('0 selected'), findsOneWidget);
      final continueButton = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Continue'),
      );
      expect(continueButton.onPressed, isNull);

      // Adding a person selects them right away.
      await tester.enterText(find.byType(TextField).first, 'Duda');
      await tester.tap(find.byTooltip('Add person'));
      await tester.pumpAndSettle();
      expect(find.text('Duda'), findsOneWidget);
      expect(find.text('1 selected'), findsOneWidget);

      await tester.tap(find.text('Ana'));
      await tester.tap(find.text('Beto'));
      await tester.pumpAndSettle();
      expect(find.text('3 selected'), findsOneWidget);
      expect(find.text('you'), findsOneWidget);

      // Long press opens edit / profile / remove (the original bug:
      // there was no way to remove a registered person from here).
      await tester.longPress(find.text('Caio'));
      await tester.pumpAndSettle();
      expect(find.text('Edit name'), findsOneWidget);
      expect(find.text('View profile'), findsOneWidget);
      expect(find.text('Remove from roster'), findsOneWidget);
      await tester.tap(find.text('Edit name'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Caio Silva');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Caio Silva'), findsOneWidget);

      await tester.longPress(find.text('Duda'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove from roster'));
      await tester.pumpAndSettle();
      expect(find.textContaining('keep the name and results'), findsOneWidget);
      await tester.tap(find.text('Remove from roster').last);
      await tester.pumpAndSettle();
      expect(find.text('Duda'), findsNothing);
      expect(find.text('2 selected'), findsOneWidget);
      // Let the "removed" snackbar leave the Continue button.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      // Step 2: game + mode cards. Typing a known game applies its
      // last setup; presets adjust the target.
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Which game, and how do you win?'), findsOneWidget);
      expect(find.text('Reach the target'), findsOneWidget);
      expect(find.text('Free play'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, 'Flip7');
      await tester.pumpAndSettle();
      expect(find.text('Last setup for this game applied.'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.widgetWithText(ChoiceChip, '500'),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.widgetWithText(ChoiceChip, '500'));
      await tester.pumpAndSettle();

      // Back keeps the picks; forward again to the review.
      await tester.tap(find.text('Back'));
      await tester.pumpAndSettle();
      expect(find.text('2 selected'), findsOneWidget);
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      // Step 3: one-sentence summary + table order.
      expect(find.text('Review and start'), findsOneWidget);
      expect(find.text('Flip7 · you and Beto · first to 500'), findsOneWidget);
      expect(find.text('Table order'), findsOneWidget);

      // Dragging Beto's handle above Ana changes the seat order.
      await tester.timedDrag(
        find.byIcon(Icons.drag_handle).last,
        const Offset(0, -90),
        const Duration(milliseconds: 600),
      );
      await tester.pumpAndSettle();
      expect(find.text('Flip7 · Beto and you · first to 500'), findsOneWidget);

      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();
      expect(find.text('Add round'), findsOneWidget);
      final detail = seed.scoreProvider.detail!;
      expect(detail.session.gameTitle, 'Flip7');
      expect(detail.session.targetScore, 500);
      expect(detail.players.map((p) => p.playerName), ['Beto', 'Ana']);
      expect(detail.players.map((p) => p.seatOrder), [0, 1]);
    },
  );

  testWidgets('removing the owner warns the roster is left without one', (
    tester,
  ) async {
    final seed = await _seed(withHistory: false);
    await pumpTestApp(tester, const ScoreScreen(), providers: seed.providers);
    await tester.pumpAndSettle();

    await tester.longPress(find.text('Ana'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove from roster'));
    await tester.pumpAndSettle();
    expect(find.textContaining('without an owner'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Ana'), findsOneWidget);
  });

  testWidgets('people list and profile show numbers, history is read-only', (
    tester,
  ) async {
    // Tall viewport: stats, by-game and history all on screen.
    tester.view.physicalSize = const Size(900, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final seed = await _seed();
    await pumpTestApp(tester, const PeopleScreen(), providers: seed.providers);
    await tester.pumpAndSettle();

    expect(find.text('3 matches · 2 wins'), findsOneWidget);
    expect(find.text('you'), findsOneWidget);

    await tester.tap(find.text('Ana'));
    await tester.pumpAndSettle();
    expect(find.text('67%'), findsOneWidget);
    expect(find.text('246'), findsOneWidget);
    expect(find.text('152.7'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('By game'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('2 matches · 1 wins · best 246'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('History'),
      120,
      scrollable: find.byType(Scrollable).first,
    );

    // 'Catan' appears under By game and again in History; the
    // history tile (last) is the tappable one.
    await tester.scrollUntilVisible(
      find.widgetWithText(ListTile, 'Catan').last,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.widgetWithText(ListTile, 'Catan').last);
    await tester.pumpAndSettle();
    expect(find.text('Final standings'), findsOneWidget);
    await tester.drag(find.byType(ListView).first, const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(find.textContaining('Winner: Ana'), findsOneWidget);
    expect(find.text('Rematch'), findsNothing);
    expect(find.text('Add round'), findsNothing);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('History'), findsOneWidget);
  });

  testWidgets('profile empty state, owner transfer and removal keeps history', (
    tester,
  ) async {
    final seed = await _seed();
    await seed.players.create(
      Player(id: 'd', name: 'Duda', createdAt: DateTime(2026, 2)),
    );
    await pumpTestApp(tester, const PeopleScreen(), providers: seed.providers);
    await tester.pumpAndSettle();

    // Fresh person: honest empty state instead of zeros.
    await tester.tap(find.text('Duda'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Has not played a scored match'),
      findsOneWidget,
    );
    await tester.pageBack();
    await tester.pumpAndSettle();

    // "Sou eu" moves: marking Beto clears Ana.
    await tester.tap(find.text('Beto'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    final roster = await seed.players.getAll();
    expect(roster.singleWhere((p) => p.id == 'b').isOwner, isTrue);
    expect(roster.singleWhere((p) => p.id == 'a').isOwner, isFalse);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Removing Caio keeps his finished-match snapshot in history.
    await tester.tap(find.text('Caio'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Remove from roster'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Remove from roster'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove from roster').last);
    await tester.pumpAndSettle();
    expect(find.text('Caio'), findsNothing);

    final history = await seed.scores.getFinishedHistory();
    final caio = PlayerStatsCalculator.forPlayer('c', history);
    expect(caio.matches, 1);
    expect(caio.history.single.total, 10);
  });
}
