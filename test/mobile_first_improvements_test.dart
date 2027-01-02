import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:boardpocket/data/database/database_helper.dart';
import 'package:boardpocket/data/database/web_database.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/models/mesa_models.dart';
import 'package:boardpocket/data/models/player.dart';
import 'package:boardpocket/data/models/score_session.dart';
import 'package:boardpocket/data/repositories/mesa_repository.dart';
import 'package:boardpocket/data/repositories/score_repository.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/player_provider.dart';
import 'package:boardpocket/presentation/providers/score_provider.dart';
import 'package:boardpocket/presentation/providers/wishlist_provider.dart';
import 'package:boardpocket/presentation/screens/add_game_screen.dart';
import 'package:boardpocket/presentation/screens/collection_screen.dart';
import 'package:boardpocket/presentation/screens/game_detail_screen.dart';
import 'package:boardpocket/presentation/screens/scheduled_matches_screen.dart';
import 'package:boardpocket/presentation/screens/score_history_screen.dart';
import 'package:boardpocket/presentation/screens/score_screen.dart';
import 'package:boardpocket/presentation/widgets/game_loan_section.dart';
import 'package:boardpocket/presentation/widgets/loan_ribbon.dart';

import 'helpers/fake_repositories.dart';
import 'helpers/test_app.dart';

Game _game(
  String id, {
  String title = 'Azul',
  bool owned = true,
  double? complexity,
  int? playTime,
}) => Game(
  id: id,
  title: title,
  players: '2-4',
  time: '${playTime ?? 45}m',
  category: 'Family',
  isOwned: owned,
  complexity: complexity,
  playTime: playTime,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

void _phone(WidgetTester tester, {double height = 800}) {
  tester.view.physicalSize = Size(360 * 3, height * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Future<void> _seedHistorySession(
  ScoreRepository repo, {
  required String id,
  required String title,
  required DateTime finishedAt,
}) async {
  await repo.createSession(
    ScoreSession(
      id: id,
      gameTitle: title,
      mode: ScoreMode.free,
      status: 'finished',
      tieBreak: 'shared',
      startedAt: finishedAt.subtract(const Duration(hours: 1)),
      finishedAt: finishedAt,
    ),
    [
      ScoreSessionPlayer(
        sessionId: id,
        playerId: 'a',
        playerName: 'Ana',
        seatOrder: 0,
        finalTotal: 10,
        placement: 1,
      ),
      ScoreSessionPlayer(
        sessionId: id,
        playerId: 'b',
        playerName: 'Beto',
        seatOrder: 1,
        finalTotal: 5,
        placement: 2,
      ),
    ],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('loan history shows days out and borrower picker is a modal', (
    tester,
  ) async {
    _phone(tester);
    final mesa = MesaRepository(
      db: DatabaseHelper.withInterface(WebDatabase()),
    );
    await mesa.addLoan(
      GameLoan(
        id: 'loan-1',
        gameId: 'g1',
        borrowerName: 'Ana',
        loanedAt: DateTime.now().subtract(const Duration(days: 5)),
        createdAt: DateTime.now(),
      ),
    );
    final gameRepo = MockGameRepository();
    await gameRepo.create(_game('g1'));
    final playerRepo = MockPlayerRepository();
    await playerRepo.create(
      Player(id: 'ana', name: 'Ana', createdAt: DateTime(2027)),
    );
    await playerRepo.create(
      Player(id: 'beto', name: 'Beto', createdAt: DateTime(2027)),
    );
    final gameProvider = GameProvider(
      repository: gameRepo,
      mesaRepository: mesa,
    );
    await gameProvider.loadGames();
    final playerProvider = PlayerProvider(repository: playerRepo);
    await playerProvider.loadPlayers();
    await pumpTestApp(
      tester,
      GameLoanSection(game: _game('g1'), repository: mesa),
      locale: const Locale('pt'),
      scaffold: true,
      providers: (app) => MultiProvider(
        providers: [
          ChangeNotifierProvider<GameProvider>.value(value: gameProvider),
          ChangeNotifierProvider<PlayerProvider>.value(value: playerProvider),
        ],
        child: app,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('5 dias'), findsWidgets);

    // Edit opens the searchable person modal instead of inline chips.
    await tester.tap(find.byKey(const ValueKey('loan-record-loan-1-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('loan-record-loan-1-edit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('loan-borrower-field')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('loan-borrower-search')), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('loan-borrower-search')),
      'Bet',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('loan-borrower-beto')), findsOneWidget);
    expect(find.byKey(const ValueKey('loan-borrower-ana')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('loan-borrower-beto')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('loan-save')));
    await tester.pumpAndSettle();
    expect((await mesa.loans(gameId: 'g1')).single.borrowerName, 'Beto');
  });

  testWidgets('detail cover shows loan ribbon right after saving a loan', (
    tester,
  ) async {
    _phone(tester, height: 900);
    final mesa = MesaRepository(
      db: DatabaseHelper.withInterface(WebDatabase()),
    );
    final gameRepo = MockGameRepository();
    await gameRepo.create(_game('g1', title: 'Azul'));
    final playerRepo = MockPlayerRepository();
    await playerRepo.create(
      Player(id: 'ana', name: 'Ana', createdAt: DateTime(2027)),
    );
    final gameProvider = GameProvider(
      repository: gameRepo,
      mesaRepository: mesa,
    );
    await gameProvider.loadGames();
    final playerProvider = PlayerProvider(repository: playerRepo);
    await playerProvider.loadPlayers();
    await pumpTestApp(
      tester,
      GameDetailScreen(gameId: 'g1', mesaRepository: mesa),
      locale: const Locale('pt'),
      providers: (app) => MultiProvider(
        providers: [
          ChangeNotifierProvider<GameProvider>.value(value: gameProvider),
          ChangeNotifierProvider<PlayerProvider>.value(value: playerProvider),
          ChangeNotifierProvider<WishlistProvider>(
            create: (_) =>
                WishlistProvider(repository: MockWishlistRepository()),
          ),
        ],
        child: app,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(LoanRibbon), findsNothing);

    await tester.tap(find.byKey(const ValueKey('game-detail-actions')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('loan-lend')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('loan-borrower-field')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('loan-borrower-ana')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('loan-save')));
    await tester.pumpAndSettle();
    expect(gameProvider.isLoaned('g1'), isTrue);
    expect(find.byType(LoanRibbon), findsOneWidget);
    expect(find.text('EMPRESTADO'), findsWidgets);
  });

  testWidgets('score history filters by month/year and by game', (
    tester,
  ) async {
    _phone(tester);
    final repo = ScoreRepository(
      databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
    );
    await _seedHistorySession(
      repo,
      id: 's1',
      title: 'Catan',
      finishedAt: DateTime(2026, 3, 10, 20),
    );
    await _seedHistorySession(
      repo,
      id: 's2',
      title: 'Azul',
      finishedAt: DateTime(2026, 7, 5, 20),
    );
    await _seedHistorySession(
      repo,
      id: 's3',
      title: 'Catan',
      finishedAt: DateTime(2025, 3, 10, 20),
    );
    final score = ScoreProvider(repository: repo);
    await score.loadActive();
    final games = GameProvider(repository: MockGameRepository());
    await games.loadGames();
    await pumpTestApp(
      tester,
      const ScoreHistoryScreen(),
      locale: const Locale('pt'),
      providers: (app) => MultiProvider(
        providers: [
          ChangeNotifierProvider<ScoreProvider>.value(value: score),
          ChangeNotifierProvider<GameProvider>.value(value: games),
        ],
        child: app,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Azul'), findsOneWidget);
    expect(find.text('Catan'), findsNWidgets(2));

    await tester.tap(find.byKey(const ValueKey('score-history-filter-toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('score-history-date-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('score-history-year-2026')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('score-history-month-3')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('score-history-date-apply')));
    await tester.pumpAndSettle();
    expect(find.text('Azul'), findsNothing);
    expect(find.text('Catan'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('score-history-clear-filters')));
    await tester.pumpAndSettle();
    expect(find.text('Azul'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('score-history-game-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('score-history-game-Azul')));
    await tester.pumpAndSettle();
    // The active game filter chip also shows the game name.
    expect(find.text('Azul'), findsNWidgets(2));
    expect(find.text('Catan'), findsNothing);
  });

  testWidgets('score latest match card opens options on long press mobile', (
    tester,
  ) async {
    _phone(tester);
    final repo = ScoreRepository(
      databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
    );
    await _seedHistorySession(
      repo,
      id: 's1',
      title: 'Catan',
      finishedAt: DateTime(2026, 12, 20, 20),
    );
    final score = ScoreProvider(repository: repo);
    await score.loadActive();
    final players = PlayerProvider(repository: MockPlayerRepository());
    await players.loadPlayers();
    final games = GameProvider(repository: MockGameRepository());
    await games.loadGames();
    await pumpTestApp(
      tester,
      const ScoreScreen(asTab: true),
      locale: const Locale('pt'),
      providers: (app) => MultiProvider(
        providers: [
          ChangeNotifierProvider<ScoreProvider>.value(value: score),
          ChangeNotifierProvider<PlayerProvider>.value(value: players),
          ChangeNotifierProvider<GameProvider>.value(value: games),
        ],
        child: app,
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('score-match-s1')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('score-match-menu-s1')), findsNothing);
    await tester.longPress(find.byKey(const ValueKey('score-match-s1')));
    await tester.pumpAndSettle();
    expect(find.text('Opções da partida'), findsOneWidget);
    expect(find.byKey(const ValueKey('score-match-edit-s1')), findsOneWidget);
    expect(find.byKey(const ValueKey('score-match-delete-s1')), findsOneWidget);
  });

  testWidgets('scheduled match card and free duration on mobile', (
    tester,
  ) async {
    _phone(tester);
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call);
      return true;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    final mesa = MesaRepository(
      db: DatabaseHelper.withInterface(WebDatabase()),
    );
    await mesa.addScheduledMatch(
      ScheduledMatch(
        id: 's1',
        gameTitle: 'Catan',
        scheduledAt: DateTime(2027, 2, 1, 19),
        location: 'Casa',
        playerIds: const ['p1'],
        playerNames: const ['Ana'],
        createdAt: DateTime.now(),
      ),
    );
    final gameRepo = MockGameRepository();
    await gameRepo.create(_game('g1', title: 'Catan', playTime: 45));
    final playerRepo = MockPlayerRepository();
    await playerRepo.create(
      Player(id: 'p1', name: 'Ana', createdAt: DateTime(2027)),
    );
    await pumpTestApp(
      tester,
      ScheduledMatchesScreen(repository: mesa),
      locale: const Locale('pt'),
      providers: (app) => MultiProvider(
        providers: [
          ChangeNotifierProvider<GameProvider>(
            create: (_) => GameProvider(repository: gameRepo),
          ),
          ChangeNotifierProvider<PlayerProvider>(
            create: (_) => PlayerProvider(repository: playerRepo),
          ),
          ChangeNotifierProvider<ScoreProvider>(create: (_) => ScoreProvider()),
        ],
        child: app,
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byKey(const ValueKey('scheduled-s1'))).width,
      tester.view.physicalSize.width / tester.view.devicePixelRatio,
    );
    // Options live behind pressing the card on mobile.
    expect(find.byKey(const ValueKey('schedule-share-s1')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('scheduled-s1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('schedule-share-s1')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('schedule-share-s1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('schedule-share-whatsapp-s1')));
    await tester.pumpAndSettle();
    expect(calls, hasLength(1));
    final args = calls.single.arguments as Map;
    final uri = Uri.parse(args['url'] as String);
    expect(uri.host, 'wa.me');
    expect(uri.queryParameters['text'], contains('Catan'));
    expect(uri.queryParameters['text'], contains('Ana'));

    await tester.tap(find.byKey(const ValueKey('scheduled-s1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('schedule-share-s1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('schedule-share-telegram-s1')));
    await tester.pumpAndSettle();
    expect(calls, hasLength(2));
    final telegram = Uri.parse((calls.last.arguments as Map)['url'] as String);
    expect(telegram.host, 't.me');

    // Free duration: starts with a suggestion, follows the game, and
    // can be cleared ("Livre") or typed freely.
    await tester.tap(find.byKey(const ValueKey('schedule-new')));
    await tester.pumpAndSettle();
    final durationField = find.byKey(const ValueKey('schedule-duration-field'));
    expect(tester.widget<TextField>(durationField).controller!.text, '120');
    await tester.tap(find.byKey(const ValueKey('schedule-game-field')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Catan').last);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(durationField).controller!.text, '45');
    await tester.tap(find.byKey(const ValueKey('schedule-duration-free')));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(durationField).controller!.text, isEmpty);
    await tester.ensureVisible(find.byKey(const ValueKey('schedule-save')));
    await tester.tap(find.byKey(const ValueKey('schedule-save')));
    await tester.pumpAndSettle();
    final created = (await mesa.scheduledMatches()).firstWhere(
      (m) => m.id != 's1',
    );
    expect(created.durationMinutes, 0);
    expect(find.textContaining('Livre'), findsWidgets);
  });

  testWidgets('owner picker is after price and accepts a free name', (
    tester,
  ) async {
    _phone(tester, height: 900);
    final gameRepo = MockGameRepository();
    final gameProvider = GameProvider(repository: gameRepo);
    final playerRepo = MockPlayerRepository();
    await playerRepo.create(
      Player(id: 'a', name: 'Ana', createdAt: DateTime(2026)),
    );
    final players = PlayerProvider(repository: playerRepo);
    await players.loadPlayers();
    await pumpTestApp(
      tester,
      const AddGameScreen(friend: true),
      locale: const Locale('pt'),
      providers: (app) => MultiProvider(
        providers: [
          ChangeNotifierProvider<GameProvider>.value(value: gameProvider),
          ChangeNotifierProvider<PlayerProvider>.value(value: players),
        ],
        child: app,
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -1400),
    );
    await tester.pumpAndSettle();
    final priceY = tester
        .getTopLeft(find.byKey(const ValueKey('acquired-at-field')))
        .dy;
    final ownerY = tester
        .getTopLeft(find.byKey(const ValueKey('owner-field')))
        .dy;
    expect(ownerY, greaterThan(priceY));

    await tester.ensureVisible(find.byKey(const ValueKey('owner-field')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('owner-field')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('owner-search')),
      'Gabriel',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('owner-free')));
    await tester.pumpAndSettle();
    expect(find.text('Gabriel'), findsOneWidget);
  });

  testWidgets('collection tile shows a prominent complexity badge', (
    tester,
  ) async {
    _phone(tester);
    SharedPreferences.setMockInitialValues({'onboarding_done_v1': true});
    final repo = MockGameRepository();
    await repo.create(_game('g1', title: 'Brass', complexity: 4.2));
    final provider = GameProvider(repository: repo);
    await provider.loadGames();
    await pumpTestApp(
      tester,
      const CollectionScreen(),
      locale: const Locale('pt'),
      providers: (app) => MultiProvider(
        providers: [
          ChangeNotifierProvider<GameProvider>.value(value: provider),
          ChangeNotifierProvider<PlayerProvider>(
            create: (_) => PlayerProvider(repository: MockPlayerRepository()),
          ),
          ChangeNotifierProvider<WishlistProvider>(
            create: (_) =>
                WishlistProvider(repository: MockWishlistRepository()),
          ),
        ],
        child: app,
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('collection-tile-g1')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('collection-complexity-g1')),
      findsOneWidget,
    );
    expect(find.text('4.2'), findsOneWidget);
  });
}
