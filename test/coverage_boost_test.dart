import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:share_plus_platform_interface/share_plus_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:boardpocket/core/i18n/i18n.dart';
import 'package:boardpocket/data/database/database_helper.dart';
import 'package:boardpocket/data/database/web_database.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/models/mesa_models.dart';
import 'package:boardpocket/data/models/player.dart';
import 'package:boardpocket/data/models/score_session.dart';
import 'package:boardpocket/data/repositories/mesa_repository.dart';
import 'package:boardpocket/data/repositories/score_repository.dart';
import 'package:boardpocket/data/services/collection_stats.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/player_provider.dart';
import 'package:boardpocket/data/services/ludopedia_service.dart';
import 'package:boardpocket/presentation/providers/score_provider.dart';
import 'package:boardpocket/presentation/providers/settings_provider.dart';
import 'package:boardpocket/data/repositories/settings_repository.dart';
import 'package:boardpocket/presentation/screens/add_game_screen.dart';
import 'package:boardpocket/presentation/screens/challenge_screen.dart';
import 'package:boardpocket/presentation/screens/people_screen.dart';
import 'package:boardpocket/presentation/screens/ranking_screen.dart';
import 'package:boardpocket/presentation/screens/score_history_screen.dart';
import 'package:boardpocket/presentation/screens/settings_screen.dart';
import 'package:boardpocket/presentation/screens/wishlist_screen.dart';
import 'package:boardpocket/presentation/screens/scheduled_matches_screen.dart';
import 'package:boardpocket/presentation/screens/statistics_screen.dart';
import 'package:boardpocket/presentation/widgets/complexity_bar.dart';
import 'package:boardpocket/presentation/widgets/detail_action_button.dart';
import 'package:boardpocket/presentation/widgets/game_loan_section.dart';
import 'package:boardpocket/presentation/widgets/loan_ribbon.dart';
import 'package:boardpocket/presentation/providers/wishlist_provider.dart';
import 'package:boardpocket/presentation/screens/game_detail_screen.dart';

import 'helpers/fake_repositories.dart';
import 'helpers/test_app.dart';

class _FailLudopedia extends LudopediaService {
  @override
  Future<LudopediaSearchResult> search(
    String token,
    String query, {
    String? type,
    int? baseGameId,
    int page = 1,
  }) async => const LudopediaSearchResult(LudopediaStatus.networkError);
}

class _FakeShare extends SharePlatform {
  ShareParams? params;
  @override
  Future<ShareResult> share(ShareParams params) async {
    this.params = params;
    return const ShareResult('ok', ShareResultStatus.success);
  }
}

Game _g(
  String id, {
  int plays = 0,
  DateTime? last,
  double? cx,
  int? price,
  DateTime? acquired,
}) => Game(
  id: id,
  title: 'Jogo $id',
  players: '2-4',
  time: '30m',
  category: 'Euro',
  complexity: cx,
  totalPlays: plays,
  lastPlayed: last,
  purchasePriceCents: price,
  acquiredAt: acquired,
  createdAt: DateTime(2025, 1, 1),
  updatedAt: DateTime(2025, 1, 1),
);

ScoreSessionDetail _m(
  String id,
  List<(String, int)> players, {
  String? winner,
}) => ScoreSessionDetail(
  session: ScoreSession(
    id: id,
    gameTitle: 'X',
    mode: ScoreMode.free,
    status: 'finished',
    winnerPlayerId: winner,
    startedAt: DateTime(2026, 1, 1),
    finishedAt: DateTime(2026, 1, 1),
  ),
  players: [
    for (var i = 0; i < players.length; i++)
      ScoreSessionPlayer(
        sessionId: id,
        playerId: players[i].$1,
        playerName: players[i].$1,
        seatOrder: i,
        finalTotal: 10,
        placement: players[i].$2,
      ),
  ],
  rounds: const [],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('collection stats edges', () {
    test('empty collection', () {
      final s = computeCollectionStats(
        games: const [],
        finishedMatches: const [],
        now: DateTime(2027),
      );
      expect(s.shelfGames, 0);
      expect(s.hIndex, 0);
      expect(s.averageComplexity, isNull);
      expect(s.costPerPlay, isEmpty);
      expect(s.staleGames, isEmpty);
      expect(s.rivalries, isEmpty);
    });

    test('stale ordering, thresholds and acquired fallback', () {
      final now = DateTime(2027, 1, 1);
      final s = computeCollectionStats(
        games: [
          _g('new', plays: 1, last: DateTime(2026, 12, 31)),
          _g('old', plays: 1, last: DateTime(2025, 1, 1)),
          _g('mid', plays: 1, last: DateTime(2026, 1, 1)),
          _g('never2', acquired: DateTime(2026, 6, 1)),
          _g('never1', acquired: DateTime(2025, 6, 1)),
          _g('free', plays: 2, price: 0, last: DateTime(2026, 12, 1)),
          _g('noprice', plays: 2, last: DateTime(2026, 12, 1)),
        ],
        finishedMatches: const [],
        now: now,
        staleDays: 90,
      );
      expect(s.staleGames.map((e) => e.game.id), [
        'never1',
        'never2',
        'old',
        'mid',
      ]);
      expect(s.costPerPlay, isEmpty);
    });

    test('rivalry ties, solo, duplicates and placement winner', () {
      final s = computeCollectionStats(
        games: [_g('a', plays: 1)],
        finishedMatches: [
          _m('1', [('ana', 1), ('beto', 1)]), // tie: no winner
          _m('2', [('ana', 1), ('beto', 2)]), // placement winner
          _m('3', [('solo', 1)]),
          _m('4', [('ana', 1), ('ana', 2), ('beto', 2)], winner: 'beto'),
          _m('5', [('carla', 1), ('duda', 2)], winner: 'carla'),
        ],
        now: DateTime(2027),
      );
      expect(s.rivalries, hasLength(1));
      expect(s.rivalries.single.matches, 4);
      expect(s.rivalries.single.winsA + s.rivalries.single.winsB, 3);
    });
  });

  group('statistics screen states', () {
    testWidgets('empty states and stale chips', (tester) async {
      await pumpTestApp(
        tester,
        StatisticsScreen(
          gamesOverride: [
            _g('a', plays: 1, last: DateTime(2026, 10, 1)),
            _g('b'),
          ],
          matchesOverride: const [],
          nowOverride: DateTime(2027, 1, 1),
        ),
        locale: const Locale('pt'),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('stats-stale-90')),
        200,
      );
      await tester.tap(find.byKey(const ValueKey('stats-stale-90')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('stats-stale-365')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Rivalidades diretas'), 200);
      expect(find.textContaining('Jogo b'), findsWidgets);
    });

    testWidgets('full cards with cost stale rivalry', (tester) async {
      await pumpTestApp(
        tester,
        StatisticsScreen(
          gamesOverride: [
            _g(
              'a',
              plays: 5,
              cx: 3.5,
              price: 50000,
              last: DateTime(2025, 1, 1),
            ),
          ],
          matchesOverride: [
            _m('1', [('ana', 1), ('beto', 2)], winner: 'ana'),
            _m('2', [('ana', 2), ('beto', 1)], winner: 'beto'),
          ],
          nowOverride: DateTime(2027, 1, 1),
        ),
        locale: const Locale('en'),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.textContaining('ana'), 300);
      expect(find.textContaining('ana'), findsWidgets);
    });
  });

  group('widgets', () {
    testWidgets('complexity bar clamps and input drags', (tester) async {
      double value = 0;
      await pumpTestApp(
        tester,
        StatefulBuilder(
          builder: (context, setState) => Column(
            children: [
              const ComplexityBar(value: -1),
              const ComplexityBar(value: 9),
              ComplexityBarInput(
                value: value,
                valueLabel: 'peso',
                onChanged: (v) => setState(() => value = v),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      final track = find.byKey(const ValueKey('complexity-bar-track'));
      await tester.tapAt(tester.getTopLeft(track) + const Offset(28, 5));
      await tester.pumpAndSettle();
      expect(value, greaterThan(4));
      await tester.drag(track, const Offset(0, 170));
      await tester.pumpAndSettle();
      expect(value, lessThan(1));
    });

    testWidgets('detail action button variants', (tester) async {
      var taps = 0;
      await pumpTestApp(
        tester,
        Column(
          children: [
            DetailActionButton(
              icon: Icons.star,
              label: 'A',
              onPressed: () => taps++,
            ),
            const DetailActionButton(
              icon: Icons.star,
              label: 'B',
              onPressed: null,
              primary: true,
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('A'));
      expect(taps, 1);
    });

    testWidgets('loan ribbon renders', (tester) async {
      await pumpTestApp(
        tester,
        const Stack(children: [LoanRibbon(label: 'EMPRESTADO')]),
      );
      await tester.pumpAndSettle();
      expect(find.text('EMPRESTADO'), findsOneWidget);
    });
  });

  group('scheduled matches actions', () {
    test('model copyWith and upcoming', () {
      final m = ScheduledMatch(
        id: 's',
        gameTitle: 'Azul',
        scheduledAt: DateTime.now().add(const Duration(days: 1)),
        createdAt: DateTime.now(),
      );
      expect(m.isUpcoming, isTrue);
      expect(m.endsAt.difference(m.scheduledAt).inMinutes, 120);
      final c = m.copyWith(status: 'converted', sessionId: 'x');
      expect(c.status, 'converted');
      expect(c.sessionId, 'x');
      expect(c.gameTitle, 'Azul');
      expect(m.copyWith().status, 'scheduled');
    });

    testWidgets('share ics/text, start and create with pickers', (
      tester,
    ) async {
      final fake = _FakeShare();
      SharePlatform.instance = fake;
      final repo = MesaRepository(
        db: DatabaseHelper.withInterface(WebDatabase()),
      );
      await repo.addScheduledMatch(
        ScheduledMatch(
          id: 's1',
          gameTitle: '',
          scheduledAt: DateTime(2027, 2, 1, 19),
          location: 'Casa',
          notes: 'levar pizza',
          playerIds: const ['p1', 'ghost'],
          playerNames: const ['Ana', 'Fantasma'],
          createdAt: DateTime.now(),
        ),
      );
      final gameRepo = MockGameRepository();
      await gameRepo.create(_g('g1'));
      final playerRepo = MockPlayerRepository();
      await playerRepo.create(
        Player(id: 'p1', name: 'Ana', createdAt: DateTime(2027)),
      );
      await pumpTestApp(
        tester,
        ScheduledMatchesScreen(repository: repo),
        locale: const Locale('pt'),
        providers: (app) => MultiProvider(
          providers: [
            ChangeNotifierProvider<GameProvider>(
              create: (_) => GameProvider(repository: gameRepo),
            ),
            ChangeNotifierProvider<PlayerProvider>(
              create: (_) => PlayerProvider(repository: playerRepo),
            ),
            ChangeNotifierProvider<ScoreProvider>(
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

      await tester.tap(find.byKey(const ValueKey('schedule-ics-s1')));
      await tester.pumpAndSettle();
      expect(fake.params?.files, hasLength(1));
      expect(fake.params?.files?.single.mimeType, 'text/calendar');

      await tester.tap(find.byKey(const ValueKey('schedule-share-s1')));
      await tester.pumpAndSettle();
      expect(fake.params?.text, contains('Ana'));

      // Create: game dropdown, guest chip, notes, date/time pickers.
      await tester.tap(find.byKey(const ValueKey('schedule-new')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('schedule-game-field')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Jogo g1').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.calendar_month_outlined));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.schedule_outlined));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('schedule-guest-p1')),
      );
      await tester.tap(find.byKey(const ValueKey('schedule-guest-p1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('schedule-guest-p1')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('schedule-notes-field')),
        'obs',
      );
      await tester.ensureVisible(find.byKey(const ValueKey('schedule-save')));
      await tester.tap(find.byKey(const ValueKey('schedule-save')));
      await tester.pumpAndSettle();
      expect((await repo.scheduledMatches()).length, 2);

      // Start converts and navigates to the score screen.
      await tester.ensureVisible(
        find.byKey(const ValueKey('schedule-start-s1')),
      );
      await tester.tap(find.byKey(const ValueKey('schedule-start-s1')));
      await tester.pumpAndSettle();
      final converted = (await repo.scheduledMatches()).firstWhere(
        (m) => m.id == 's1',
      );
      expect(converted.status, 'converted');
      expect(converted.sessionId, isNotNull);
    });
  });

  group('i18n stats getters', () {
    test('all locales render stats strings', () {
      for (final locale in [
        const Locale('pt'),
        const Locale('en'),
        const Locale('es'),
      ]) {
        final l = AppLocalizations(locale);
        expect(l.statsTitle, isNotEmpty);
        expect(l.statsRivalryLine('Ana', 2, 1, 'Beto', 3), contains('Ana'));
        expect(l.statsLastPlayed('01/01'), contains('01/01'));
        expect(l.detailAcquired('01/01'), contains('01/01'));
        expect(l.detailCostPerPlay('R\$ 1'), contains('R\$ 1'));
        expect(l.loanLend, isNotEmpty);
        expect(l.loanReturn, isNotEmpty);
      }
    });
  });

  group('collection list and secondary screens', () {
    testWidgets('people and challenge screens render', (tester) async {
      final playerRepo = MockPlayerRepository();
      await playerRepo.create(
        Player(id: 'p1', name: 'Ana', createdAt: DateTime(2027)),
      );
      await pumpTestApp(
        tester,
        const PeopleScreen(),
        locale: const Locale('pt'),
        providers: (app) => MultiProvider(
          providers: [
            ChangeNotifierProvider<PlayerProvider>(
              create: (_) => PlayerProvider(repository: playerRepo),
            ),
            ChangeNotifierProvider<ScoreProvider>(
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
      expect(find.textContaining('Ana'), findsWidgets);

      await pumpTestApp(
        tester,
        const ChallengeScreen(),
        locale: const Locale('pt'),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ChallengeScreen), findsOneWidget);
    });
  });

  group('game form extra paths', () {
    testWidgets('new category, clear acquired, ludopedia error', (
      tester,
    ) async {
      final repo = MockGameRepository();
      await repo.create(
        _g('g1', acquired: DateTime(2026, 1, 2), price: 10000, plays: 2),
      );
      final provider = GameProvider(repository: repo);
      await provider.loadGames();
      final settings = SettingsProvider(repository: SettingsRepository());
      await settings.setLudopediaToken('tok');
      await pumpTestApp(
        tester,
        AddGameScreen(gameId: 'g1', ludopediaService: _FailLudopedia()),
        locale: const Locale('pt'),
        providers: (app) => MultiProvider(
          providers: [
            ChangeNotifierProvider<GameProvider>.value(value: provider),
            ChangeNotifierProvider<PlayerProvider>(
              create: (_) => PlayerProvider(repository: MockPlayerRepository()),
            ),
            ChangeNotifierProvider<SettingsProvider>.value(value: settings),
          ],
          child: app,
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('add-category-button')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const ValueKey('add-category-button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('new-category-field')),
        'Cooperativo Pesado',
      );
      await tester.tap(find.byKey(const ValueKey('new-category-save')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Cooperativo Pesado'), findsWidgets);

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('acquired-at-clear')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const ValueKey('acquired-at-clear')));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('ludopedia-sync-game')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const ValueKey('ludopedia-sync-game')));
      await tester.pumpAndSettle();
    });
  });

  group('mesa models and exit history', () {
    test('exit/loan/photo round trips and copyWith', () {
      final exit = GameExit(
        id: 'e1',
        gameId: 'g1',
        kind: 'sold',
        exitedAt: DateTime(2027, 1, 1),
        amountCents: 5000,
        description: 'vendi',
        createdAt: DateTime(2027, 1, 1),
      );
      final back = GameExit.fromMap(exit.toMap());
      expect(back.amountCents, 5000);
      expect(back.isActive, isTrue);
      expect(exit.copyWith(amountCents: null).amountCents, isNull);
      expect(exit.copyWith(kind: 'donated').kind, 'donated');
      expect(exit.copyWith(returnedAt: DateTime(2027, 2, 1)).isActive, isFalse);
      final loan = GameLoan(
        id: 'l1',
        gameId: 'g1',
        borrowerName: 'Ana',
        loanedAt: DateTime(2027, 1, 1),
        createdAt: DateTime(2027, 1, 1),
      );
      expect(GameLoan.fromMap(loan.toMap()).borrowerName, 'Ana');
      expect(loan.copyWith(borrowerName: 'Beto').borrowerName, 'Beto');
    });

    testWidgets('exit record edits and deletes; detail shows acquired', (
      tester,
    ) async {
      final repo = MesaRepository(
        db: DatabaseHelper.withInterface(WebDatabase()),
      );
      await repo.addExit(
        GameExit(
          id: 'e1',
          gameId: 'g1',
          kind: 'sold',
          exitedAt: DateTime(2027, 1, 1),
          amountCents: 5000,
          description: 'obs',
          createdAt: DateTime(2027, 1, 1),
        ),
      );
      final gameRepo = MockGameRepository();
      final game = _g(
        'g1',
        plays: 2,
        price: 10000,
        acquired: DateTime(2026, 5, 4),
        cx: 1.1,
      );
      await gameRepo.create(game);
      final provider = GameProvider(repository: gameRepo, mesaRepository: repo);
      await provider.loadGames();
      await pumpTestApp(
        tester,
        GameLoanSection(game: game, repository: repo),
        locale: const Locale('pt'),
        scaffold: true,
        providers: (app) => MultiProvider(
          providers: [
            ChangeNotifierProvider<GameProvider>.value(value: provider),
            ChangeNotifierProvider<PlayerProvider>(
              create: (_) => PlayerProvider(repository: MockPlayerRepository()),
            ),
          ],
          child: app,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('exit-record-e1-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('exit-record-e1-edit')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('former-save')));
      await tester.tap(find.byKey(const ValueKey('former-save')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('exit-record-e1-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('exit-record-e1-delete')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('history-delete-confirm')));
      await tester.pumpAndSettle();
      expect(await repo.exits(gameId: 'g1'), isEmpty);

      await pumpTestApp(
        tester,
        const GameDetailScreen(gameId: 'g1'),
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
      await tester.dragFrom(const Offset(180, 500), const Offset(0, -800));
      await tester.pumpAndSettle();
      expect(find.byType(GameDetailScreen), findsOneWidget);
    });
  });

  group('more screens render', () {
    testWidgets('statistics production load path', (tester) async {
      final repo = MockGameRepository();
      await repo.create(_g('g1', plays: 2, cx: 2.0));
      final provider = GameProvider(repository: repo);
      await provider.loadGames();
      await pumpTestApp(
        tester,
        const StatisticsScreen(),
        locale: const Locale('pt'),
        providers: (app) => ChangeNotifierProvider<GameProvider>.value(
          value: provider,
          child: app,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Estatísticas'), findsOneWidget);
    });

    testWidgets('ranking, history, wishlist, settings render', (tester) async {
      final repo = MockGameRepository();
      await repo.create(_g('g1', plays: 3));
      final provider = GameProvider(repository: repo);
      await provider.loadGames();
      Widget wrap(Widget child) => MultiProvider(
        providers: [
          ChangeNotifierProvider<GameProvider>.value(value: provider),
          ChangeNotifierProvider<PlayerProvider>(
            create: (_) => PlayerProvider(repository: MockPlayerRepository()),
          ),
          ChangeNotifierProvider<ScoreProvider>(
            create: (_) => ScoreProvider(
              repository: ScoreRepository(
                databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
              ),
            ),
          ),
          ChangeNotifierProvider<WishlistProvider>(
            create: (_) =>
                WishlistProvider(repository: MockWishlistRepository()),
          ),
          ChangeNotifierProvider<SettingsProvider>(
            create: (_) => SettingsProvider(repository: SettingsRepository()),
          ),
        ],
        child: child,
      );
      for (final screen in [
        const RankingScreen(),
        const ScoreHistoryScreen(),
        const WishlistScreen(),
        const SettingsScreen(),
      ]) {
        await pumpTestApp(
          tester,
          screen,
          locale: const Locale('pt'),
          providers: wrap,
        );
        await tester.pumpAndSettle();
        expect(find.byType(screen.runtimeType), findsOneWidget);
        await tester.dragFrom(const Offset(180, 500), const Offset(0, -600));
        await tester.pumpAndSettle();
      }
    });
  });
}
