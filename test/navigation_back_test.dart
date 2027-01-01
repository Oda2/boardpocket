import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/data/database/database_helper.dart';
import 'package:boardpocket/data/database/web_database.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/models/player.dart';
import 'package:boardpocket/data/models/score_session.dart';
import 'package:boardpocket/data/repositories/score_repository.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/player_provider.dart';
import 'package:boardpocket/presentation/providers/score_provider.dart';
import 'package:boardpocket/presentation/providers/settings_provider.dart';
import 'package:boardpocket/presentation/screens/collection_screen.dart';
import 'package:boardpocket/presentation/screens/score_screen.dart';

import 'helpers/fake_repositories.dart';
import 'helpers/test_app.dart';

Game _game(String id, String title, {int plays = 0, DateTime? last}) => Game(
  id: id,
  title: title,
  players: '2-4',
  time: '30m',
  category: 'Family',
  totalPlays: plays,
  lastPlayed: last,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('collection filter stays in place and clear restores home', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final repo = MockGameRepository();
    await repo.create(_game('1', 'Takenoko'));
    await repo.create(_game('2', 'Catan', plays: 3, last: DateTime(2026, 12)));
    final provider = GameProvider(repository: repo);
    await provider.loadGames();
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const CollectionScreen()),
        GoRoute(
          path: '/score',
          builder: (_, _) => const Scaffold(body: Text('score-page')),
        ),
        GoRoute(
          path: '/wishlist',
          builder: (_, _) => const Scaffold(body: Text('wishlist-page')),
        ),
        GoRoute(
          path: '/add-game',
          builder: (_, _) => const Scaffold(body: Text('add-page')),
        ),
        GoRoute(
          path: '/game-detail/:id',
          builder: (_, _) => const Scaffold(body: Text('detail-page')),
        ),
      ],
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<GameProvider>.value(value: provider),
          ChangeNotifierProvider<SettingsProvider>.value(
            value: SettingsProvider(repository: MockSettingsRepository()),
          ),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          locale: const Locale('pt'),
          supportedLocales: testSupportedLocales,
          localizationsDelegates: testLocalizationsDelegates,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Na mesa hoje'), findsOneWidget);

    // Tapping "never played" filters inside Collection: hero and
    // context stay, the active bar offers the way back.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('table-chip-never')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('table-chip-never')));
    await tester.pumpAndSettle();
    expect(provider.neverPlayedOnly, isTrue);
    expect(find.byKey(const ValueKey('active-filter-bar')), findsOneWidget);
    expect(find.byKey(const ValueKey('active-filter-never')), findsOneWidget);
    expect(find.text('Na mesa hoje'), findsOneWidget);

    // System back clears the filter instead of leaving.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(provider.hasActiveFilter, isFalse);
    expect(find.byKey(const ValueKey('active-filter-bar')), findsNothing);

    // Filter again and leave through Limpar.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('table-chip-never')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('table-chip-never')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('clear-active-filters')));
    await tester.pumpAndSettle();
    expect(provider.hasActiveFilter, isFalse);
    expect(find.byKey(const ValueKey('active-filter-bar')), findsNothing);
    expect(find.text('Na mesa hoje'), findsOneWidget);
  });

  testWidgets('score home resume, summary and exits from board/result', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final score = ScoreProvider(
      repository: ScoreRepository(
        databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
      ),
    );
    final ana = Player(id: 'a', name: 'Ana', createdAt: DateTime(2026));
    final beto = Player(id: 'b', name: 'Beto', createdAt: DateTime(2026));
    await score.create(
      title: 'Flip 7',
      players: [ana, beto],
      mode: ScoreMode.free,
    );
    await score.addRound({'a': 30, 'b': 10});
    await score.finish();
    final activeId = await score.create(
      title: 'Catan',
      players: [ana, beto],
      mode: ScoreMode.target,
      target: 10,
    );
    score.clearDetail();
    await score.loadActive();

    final games = GameProvider(repository: MockGameRepository());
    await games.loadGames();
    final playerRepo = MockPlayerRepository();
    await playerRepo.create(ana);
    await playerRepo.create(beto);
    final players = PlayerProvider(repository: playerRepo);
    await players.loadPlayers();

    await pumpTestApp(
      tester,
      const ScoreScreen(asTab: true),
      locale: const Locale('pt'),
      providers: (app) => MultiProvider(
        providers: [
          ChangeNotifierProvider<ScoreProvider>.value(value: score),
          ChangeNotifierProvider<GameProvider>.value(value: games),
          ChangeNotifierProvider<PlayerProvider>.value(value: players),
        ],
        child: app,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    // Mockup home: big title, in-progress card with standings.
    expect(find.text('Placar'), findsWidgets);
    expect(find.text('Suas partidas e resultados'), findsOneWidget);
    expect(find.byKey(ValueKey('score-resume-card-$activeId')), findsOneWidget);
    expect(find.text('Em andamento'), findsOneWidget);
    expect(find.text('Ana'), findsWidgets);

    // Resume opens the board; back returns home, match stays active.
    await tester.tap(find.byKey(ValueKey('score-resume-action-$activeId')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('score-back-home')), findsOneWidget);
    expect(find.byKey(const ValueKey('score-back-collection')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('score-back-home')));
    await tester.pumpAndSettle();
    expect(find.text('Nova partida'), findsOneWidget);
    expect(score.activeSessions, isNotEmpty);

    // Round entry sheet has a visible way out without launching.
    await tester.tap(find.byKey(ValueKey('score-resume-action-$activeId')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Lançar rodada'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Lançar rodada'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('round-entry-back')), findsOneWidget);
    expect(find.byKey(const ValueKey('round-entry-cancel')), findsOneWidget);
    // "Cancelar" must not wrap ("Cancela/r" print): one line tall.
    final cancelText = find.descendant(
      of: find.byKey(const ValueKey('round-entry-cancel')),
      matching: find.text('Cancelar'),
    );
    expect(cancelText, findsOneWidget);
    expect(tester.getSize(cancelText).height, lessThan(40));
    expect(tester.getSize(cancelText).width, greaterThan(60));
    await tester.tap(find.byKey(const ValueKey('round-entry-cancel')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('round-entry-cancel')), findsNothing);
  });

  test('new navigation strings exist in pt/en/es', () {
    for (final code in ['pt', 'en', 'es']) {
      final l = AppLocalizations(Locale(code));
      expect(l.activeFilters, isNotEmpty);
      expect(l.backToScoreHome, isNotEmpty);
      expect(l.scoreResumeAction, isNotEmpty);
      expect(l.scoreTableSummary, isNotEmpty);
      expect(l.scoreMatchesCount(2), contains('2'));
      expect(l.scoreMostWins('Ana', 3), contains('Ana'));
      expect(l.scoreHomeSubtitle, isNotEmpty);
      expect(l.scoreHistoryHeading, isNotEmpty);
      expect(l.scoreHistorySubtitle, isNotEmpty);
      expect(l.scoreInProgress, isNotEmpty);
      expect(l.scoreRoundOf(4, 7), contains('4'));
      expect(l.scorePlayersCount(4), contains('4'));
      expect(l.scorePointsShort(32), contains('32'));
      expect(
        l.scoreAgo(DateTime.now().subtract(const Duration(minutes: 12))),
        contains('12'),
      );
    }
  });
}
