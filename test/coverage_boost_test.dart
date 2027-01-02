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

      await tester.tap(find.byKey(const ValueKey('scheduled-s1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('schedule-ics-s1')));
      await tester.pumpAndSettle();
      expect(fake.params?.files, hasLength(1));
      expect(fake.params?.files?.single.mimeType, 'text/calendar');

      await tester.tap(find.byKey(const ValueKey('scheduled-s1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('schedule-share-s1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('schedule-share-more-s1')));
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
      await tester.tap(find.byKey(const ValueKey('scheduled-s1')));
      await tester.pumpAndSettle();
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

  group('all localization getters resolve', () {
    test('every getter is non-empty in pt, en and es', () {
      for (final code in ['pt', 'en', 'es']) {
        final l = AppLocalizations(Locale(code));
        final values = <String>[
          l.appName,
          l.settings,
          l.appearance,
          l.darkMode,
          l.theme,
          l.themeSystem,
          l.themeLight,
          l.themeDark,
          l.selectTheme,
          l.language,
          l.englishUs,
          l.portuguese,
          l.spanish,
          l.dataBackup,
          l.catalog,
          l.catalogDesc,
          l.catalogCheck,
          l.catalogUpToDate,
          l.catalogAvailable,
          l.catalogUpdateNow,
          l.catalogNotNow,
          l.catalogUpdated,
          l.catalogUpdateFailed,
          l.catalogNeedsApp,
          l.onbTitle1,
          l.onbBody1,
          l.onbTitle2,
          l.onbBody2,
          l.onbTitle3,
          l.onbBody3,
          l.onbTitle4,
          l.onbBody4,
          l.onbNext,
          l.onbSkip,
          l.onbEnter,
          l.onbNameLabel,
          l.catalogBaseTitle,
          l.catalogBaseDownload,
          l.catalogBaseLater,
          l.catalogBaseDownloading,
          l.catalogBaseDone,
          l.catalogBaseFailed,
          l.catalogBaseNoConnection,
          l.catalogBaseTimeout,
          l.catalogBaseCancelled,
          l.catalogBaseUnavailable,
          l.catalogBaseMigrationsFailed,
          l.catalogStateMissing,
          l.catalogStateOutdated,
          l.catalogBaseDelete,
          l.catalogBaseDeleteConfirm,
          l.catalogBaseDeleted,
          l.catalogInviteBody,
          l.upgradeNoticeTitle,
          l.settingsHelp,
          l.settingsHelpDesc,
          l.exportImportDesc,
          l.exportJson,
          l.importJson,
          l.about,
          l.version,
          l.privacyPolicy,
          l.collection,
          l.wishlist,
          l.randomizer,
          l.nameDraw,
          l.fingerPicker,
          l.challenge,
          l.addGame,
          l.editGame,
          l.title,
          l.players,
          l.time,
          l.category,
          l.complexity,
          l.description,
          l.catalogTitle,
          l.catalogSubtitle,
          l.catalogSearchHint,
          l.ludopediaTitle,
          l.ludopediaConnected,
          l.ludopediaNotConnected,
          l.ludopediaTokenHint,
          l.ludopediaTokenHelp,
          l.ludopediaClearToken,
          l.ludopediaResults,
          l.ludopediaSearching,
          l.ludopediaNoResults,
          l.ludopediaUnauthorized,
          l.ludopediaForbidden,
          l.ludopediaNetworkError,
          l.ludopediaBadResponse,
          l.integrations,
          l.integrationUnavailableWeb,
          l.ludopediaSyncTitle,
          l.ludopediaSyncDesc,
          l.ludopediaSyncNeedsToken,
          l.ludopediaSyncing,
          l.ludopediaPlaySyncTitle,
          l.ludopediaPlaySyncDesc,
          l.ludopediaPlaySyncNeedsToken,
          l.catalogNoResults,
          l.catalogNoResultsDesc,
          l.catalogManual,
          l.catalogAlreadyAdded,
          l.catalogLoadError,
          l.catalogBrowseHint,
          l.catalogSelectMany,
          l.catalogConfirmTitle,
          l.catalogConfirmBody,
          l.catalogConfirmAdd,
          l.playHistory,
          l.playHistoryEmpty,
          l.gameAnalysisTitle,
          l.gameAnalysisRecord,
          l.gameAnalysisTopWinners,
          l.gameAnalysisNoWinners,
          l.gameAnalysisAvgTime,
          l.gameAnalysisTotalTime,
          l.gameAnalysisTimeNone,
          l.playWon,
          l.playLost,
          l.playDeleteConfirm,
          l.playRemoved,
          l.rules,
          l.saving,
          l.tabOverview,
          l.tabPlays,
          l.tabTutorial,
          l.tabAi,
          l.gameGuideTitle,
          l.gameGuideTooltip,
          l.sessionResultTitle,
          l.dontCount,
          l.noRules,
          l.tutorialYoutubeTitle,
          l.tutorialLoading,
          l.tutorialUnavailable,
          l.tutorialSearchYoutube,
          l.aiTitle,
          l.aiPromptLabel,
          l.aiCopyPrompt,
          l.aiInstalledApps,
          l.aiCheckingApps,
          l.aiNoApps,
          l.aiOpenWebsites,
          l.aiOptionPrefill,
          l.aiOptionCopy,
          l.aiPromptCopied,
          l.aiCopyFailed,
          l.aiPromptCopiedPaste,
          l.noDescription,
          l.designer,
          l.save,
          l.cancel,
          l.delete,
          l.edit,
          l.buy,
          l.confirmDelete,
          l.deleteGameConfirm,
          l.totalPlays,
          l.winRate,
          l.lastPlayed,
          l.never,
          l.boardGamesCollector,
          l.searchGames,
          l.noGamesFound,
          l.startCollection,
          l.backupExported,
          l.backupImported,
          l.errorExporting,
          l.errorImporting,
          l.saveError,
          l.deleteError,
          l.loadError,
          l.gameNotFound,
          l.tryAgain,
          l.goBack,
          l.importCancelled,
          l.importConfirmTitle,
          l.invalidBackup,
          l.selectLanguage,
          l.noGamesYet,
          l.tapToAddFirstGame,
          l.all,
          l.recentlyPlayed,
          l.yourGames,
          l.seeAll,
          l.sortBy,
          l.sortRecent,
          l.sortName,
          l.sortMostPlayed,
          l.sortComplexity,
          l.addAnotherGame,
          l.expandCollection,
          l.showMoreDays,
          l.noResultsTitle,
          l.noResultsSubtitle,
          l.clearFilters,
          l.yourWishlistIsEmpty,
          l.addGamesYouWant,
          l.gameNight,
          l.chooseYourFate,
          l.whoStarts,
          l.fingerPickerDesc,
          l.nameDrawDesc,
          l.challengesDesc,
          l.randomlySelectPlayer,
          l.enterPlayerName,
          l.noPlayersYet,
          l.addPlayersToStart,
          l.drawing,
          l.drawWinner,
          l.theWinnerIs,
          l.drawAgain,
          l.tapToClose,
          l.addPlayers,
          l.sessionOtherGame,
          l.gameMaster,
          l.firstPlayerDecider,
          l.shuffleChallenge,
          l.winnerTakesLead,
          l.newBoardGame,
          l.uploadCover,
          l.gameTitle,
          l.enterGameTitle,
          l.playTime,
          l.addToCollection,
          l.light,
          l.medium,
          l.heavy,
          l.expert,
          l.neverPlayed,
          l.addPlaySession,
          l.won,
          l.lost,
          l.daysAgo,
          l.weeksAgo,
          l.monthsAgo,
          l.today,
          l.yesterday,
          l.fingersCount,
          l.finger,
          l.fingers,
          l.tapToAddFingers,
          l.addMoreFingersOrStart,
          l.startSelection,
          l.clearAll,
          l.selecting,
          l.keepFingersPressed,
          l.fingerNumberWon,
          l.playAgain,
          l.addAtLeastTwoFingers,
          l.seconds,
          l.winnerSelected,
          l.randomGamePicker,
          l.pickRandomGame,
          l.pickAgain,
          l.noGamesToPick,
          l.addGamesToUsePicker,
          l.tapToPickGame,
          l.gameAvailable,
          l.gamesAvailable,
          l.tapCardToViewDetails,
          l.randomGamePickerDesc,
          l.ranking,
          l.statistics,
          l.gamesRanking,
          l.addGamesToSeeRanking,
          l.noGamesPlayedYet,
          l.winsVsLosses,
          l.wins,
          l.losses,
          l.noPlaysRecorded,
          l.mostPlayedGames,
          l.game,
          l.plays,
          l.winRateShort,
          l.performanceOverview,
          l.highlights,
          l.gamesPlayed,
          l.averagePlaysPerGame,
          l.neutralPlays,
          l.bestWinStreak,
          l.currentStreak,
          l.playTimeTotal,
          l.averageSessionTime,
          l.mostPlayedGame,
          l.bestWinRateGame,
          l.topCategory,
          l.categoryBreakdown,
          l.activity,
          l.diceRoller,
          l.diceRollerDesc,
          l.scoreKeeper,
          l.scoreKeeperDesc,
          l.scoreNew,
          l.startMatch,
          l.scoreGameTitle,
          l.scoreDefaultGameTitle,
          l.scorePlayers,
          l.scoreAddPlayer,
          l.scoreTarget,
          l.scoreFree,
          l.scoreStart,
          l.scoreAddRound,
          l.scorePoints,
          l.scoreUndo,
          l.scoreFinish,
          l.scoreAbandon,
          l.scoreWinner,
          l.scoreRematch,
          l.scoreResume,
          l.activeFilters,
          l.backToScoreHome,
          l.scoreResumeAction,
          l.scoreTableSummary,
          l.scoreMinPlayers,
          l.scoreGameSearch,
          l.scoreSuggestGame,
          l.scoreSuggestions,
          l.scoreNoCollectionGames,
          l.scoreInvalidTarget,
          l.scoreInvalidPoints,
          l.scoreEndGame,
          l.scoreContinueForSecond,
          l.scoreTieTitle,
          l.scoreTieRandomWinner,
          l.scoreTieContinueLeaders,
          l.scoreTieEndTied,
          l.scoreTargetReachedBanner,
          l.scoreBoardTab,
          l.scoreAnalysisTab,
          l.scoreAnalysisTitle,
          l.scoreAnalysisSubtitle,
          l.scoreReplayTitle,
          l.scoreReplayRoundTemplate,
          l.scoreReplayStart,
          l.scoreReplayFinal,
          l.scoreReplayRestart,
          l.scoreReplayPlay,
          l.scoreReplayPause,
          l.scoreAnalysisEmpty,
          l.scoreAnalysisSectionEvolution,
          l.scoreAnalysisSectionStats,
          l.scoreAnalysisStatsOverview,
          l.scoreAnalysisStatsPlayers,
          l.scoreAnalysisRounds,
          l.scoreAnalysisFinalMargin,
          l.scoreAnalysisBestRound,
          l.scoreAnalysisMostLed,
          l.scoreAnalysisLongestStreak,
          l.scoreAnalysisAvgTable,
          l.scoreAnalysisAvgRound,
          l.scoreAnalysisRoundWins,
          l.scoreAnalysisStdDev,
          l.scoreAnalysisPlayerRoundsLed,
          l.scoreAnalysisBestStreak,
          l.scoreAnalysisInsights,
          l.scoreAnalysisTiedLead,
          l.scoreAnalysisLeadChanges,
          l.scoreAnalysisLeading,
          l.scoreAnalysisRecent,
          l.scoreAnalysisTrend,
          l.scoreAnalysisConsistency,
          l.scoreAnalysisZeroRounds,
          l.scoreAnalysisWorstRound,
          l.scoreAnalysisShare,
          l.scoreAnalysisToTarget,
          l.scoreAnalysisStatsGeneral,
          l.scoreAnalysisStatsByPlayer,
          l.scoreAnalysisPointsShare,
          l.scoreAnalysisRoundSummary,
          l.scoreAnalysisRoundBlank,
          l.scoreAnalysisPlayerHistory,
          l.scoreFinalStandings,
          l.scoreRule,
          l.scoreTrackTimeTitle,
          l.scoreTrackTimeDesc,
          l.scheduleTitle,
          l.scheduleNew,
          l.scheduleUpcoming,
          l.scheduleEmpty,
          l.scheduleGameOptional,
          l.scheduleDate,
          l.scheduleTime,
          l.scheduleDuration,
          l.scheduleLocation,
          l.scheduleLocationHint,
          l.scheduleNotes,
          l.scheduleGuests,
          l.scheduleSave,
          l.scheduleShareCalendar,
          l.scheduleShareText,
          l.scheduleStartNow,
          l.scheduleDelete,
          l.scheduleWhen,
          l.scheduleWhere,
          l.scheduleWho,
          l.scheduleNoGame,
          l.scheduleConverted,
          l.loanCategory,
          l.loanRibbon,
          l.loanEdit,
          l.loanDelete,
          l.loanDeleteTitle,
          l.loanDeleteBody,
          l.loanReturnedToggle,
          l.loanReturnDate,
          l.formerEdit,
          l.formerDelete,
          l.formerDeleteTitle,
          l.formerDeleteBody,
          l.categorySearchHint,
          l.categoryPickTitle,
          l.complexityHint,
          l.acquiredAt,
          l.acquiredAtHint,
          l.acquiredClear,
          l.purchasePrice,
          l.purchasePriceHint,
          l.ludopediaSyncGame,
          l.ludopediaSyncGameHint,
          l.ludopediaSyncNoToken,
          l.ludopediaSyncWeb,
          l.ludopediaSyncGameDone,
          l.ludopediaSyncNotFound,
          l.ludopediaSyncError,
          l.statsTitle,
          l.statsDesc,
          l.statsSummary,
          l.statsShelfGames,
          l.statsTotalPlays,
          l.statsPlayedGames,
          l.statsNeverPlayed,
          l.statsAvgComplexity,
          l.statsInvested,
          l.statsHIndex,
          l.statsHIndexEmpty,
          l.statsCostPerPlay,
          l.statsCostPerPlayEmpty,
          l.statsStale,
          l.statsStaleDesc,
          l.statsStaleNever,
          l.statsStaleEmpty,
          l.statsRivalries,
          l.statsRivalriesEmpty,
          l.loanLend,
          l.loanReturn,
          l.loanTo,
          l.loanBorrower,
          l.loanBorrowerHint,
          l.loanDate,
          l.loanDescription,
          l.loanDescriptionHint,
          l.loanSave,
          l.loanHistory,
          l.loanEmptyCategory,
          l.formerCategory,
          l.formerRegisterExit,
          l.formerKind,
          l.formerKindSold,
          l.formerKindDonated,
          l.formerKindOther,
          l.formerDate,
          l.formerAmount,
          l.formerSave,
          l.formerBack,
          l.formerHistory,
          l.formerEmptyCategory,
          l.formerNote,
          l.timerModeTitle,
          l.timerModeNone,
          l.timerModeTotal,
          l.timerModeTurn,
          l.timerTurnBudget,
          l.timerCustomSeconds,
          l.timerPassTurn,
          l.timerPause,
          l.timerResume,
          l.timerOvertime,
          l.photosTitle,
          l.photosAdd,
          l.photosGallery,
          l.photosCamera,
          l.photosLocalNote,
          l.photosDelete,
          l.photosEmpty,
          l.scoreJudgeTitle,
          l.scoreJudgeDesc,
          l.scoreJudgeField,
          l.scoreJudgeHint,
          l.scoreDuration,
          l.scoreWithdraw,
          l.scoreWithdrawTitle,
          l.scoreWithdrew,
          l.scoreGroupsTitle,
          l.scoreGroupsDesc,
          l.scoreGroupsAdd,
          l.scoreGroupsRemove,
          l.scoreGroupsNeedTwo,
          l.scoreCustomCategories,
          l.scoreCustomAdd,
          l.scoreCustomEdit,
          l.scoreCustomName,
          l.scoreCustomPointsPerUnit,
          l.scoreCustomPointsHint,
          l.scoreCustomRequired,
          l.scoreCustomEmpty,
          l.scoreCustomNameRequired,
          l.scoreCustomPointsInvalid,
          l.scoreTemplatesTitle,
          l.scoreTemplateTicket,
          l.scoreTemplateCarcassonne,
          l.scoreCardsLabel,
          l.scoreCardsHint,
          l.scoreCardsInvalid,
          l.scoreCardsBust,
          l.scoreRuleFromGame,
          l.cardScan,
          l.cardScanTitle,
          l.cardScanApply,
          l.cardScanRetry,
          l.cardScanNoCards,
          l.cardScanError,
          l.cardScanUnavailable,
          l.cardScanFlip7Bonus,
          l.cardScanRemoveCard,
          l.cardScanFormulaTitle,
          l.cardScanRoundDown,
          l.cardScanRoundUp,
          l.cardScanCustomFormula,
          l.cardScanCustomHint,
          l.cardScanCustomInvalid,
          l.cardScanPhoto,
          l.cardScanCardsTitle,
          l.cardScanManualHint,
          l.cardScanAddCard,
          l.cardScanAdd,
          l.cardScanCardValue,
          l.cardScanCardType,
          l.cardScanChangeType,
          l.cardScanIncreaseValue,
          l.cardScanDecreaseValue,
          l.cardScanQuickTitle,
          l.cardScanQuickAdd,
          l.cardScanQuickSubtract,
          l.cardScanQuickMultiply,
          l.cardScanQuickDivide,
          l.cardScanResetFormula,
          l.scoreOutsideCollection,
          l.scoreOutsideHint,
          l.scoreOutsideDetail,
          l.scorePlayedOutsideTitle,
          l.scoreAddToCollection,
          l.scoreMatchSaved,
          l.scoreShareLive,
          l.scoreShareUnsupported,
          l.scoreShareTitle,
          l.scoreShareDesc,
          l.scoreShareCopy,
          l.scoreShareCopied,
          l.scoreShareCopyFailed,
          l.scoreShareStop,
          l.scoreShareError,
          l.scoreSharePageLive,
          l.scoreSharePageFinished,
          l.scoreSharePageRound,
          l.scoreSharePageWinner,
          l.scoreSharePageTargetReached,
          l.scoreSharePageLastRound,
          l.scoreSharePageHistory,
          l.scoreSharePageWaiting,
          l.scoreSharePageTarget,
          l.scoreSharePageGroup,
          l.scoreSharePageSuggestTitle,
          l.scoreSharePageSuggestHint,
          l.scoreSharePageSuggestWho,
          l.scoreSharePageSuggestPoints,
          l.scoreSharePageSuggestSend,
          l.scoreSharePageSuggestSent,
          l.scoreSharePageSuggestError,
          l.scoreSuggestionsTitle,
          l.scoreSuggestionsHint,
          l.scoreSuggestionApprove,
          l.scoreSuggestionReject,
          l.scoreSuggestionEditTitle,
          l.scoreJoinTitle,
          l.scoreJoinHint,
          l.scoreJoinLink,
          l.scoreJoinScan,
          l.scoreJoinConnect,
          l.scoreJoinWho,
          l.scoreJoinEnter,
          l.scoreJoinError,
          l.scoreGuestRoleViewer,
          l.scoreGuestRoleSuggester,
          l.scoreGuestRoleEditor,
          l.scoreGuestHostDecides,
          l.scoreGuestLaunchRound,
          l.scoreGuestRoundLaunched,
          l.scoreGuestStaleRound,
          l.scoreGuestRevoked,
          l.scoreGuestLeave,
          l.scoreGuestSaveCopy,
          l.scoreGuestSavedCopy,
          l.scoreGuestMapPeople,
          l.scoreGuestImportNew,
          l.scoreGuestsTitle,
          l.scoreGuestsEmpty,
          l.scoreGuestRevoke,
          l.scoreShareDescApp,
          l.people,
          l.peopleDesc,
          l.wizardWhoPlays,
          l.wizardGameMode,
          l.wizardReview,
          l.wizardContinue,
          l.wizardBack,
          l.addPerson,
          l.personName,
          l.personOptions,
          l.managePeople,
          l.personPhotoTitle,
          l.changePhoto,
          l.randomIcon,
          l.chooseFromGallery,
          l.takePhoto,
          l.removePhoto,
          l.editName,
          l.removePerson,
          l.viewProfile,
          l.youBadge,
          l.thisIsMe,
          l.thisIsMeDesc,
          l.andWord,
          l.modeTargetCardTitle,
          l.modeFreeCardTitle,
          l.modeFreeCardDesc,
          l.seatOrder,
          l.seatOrderHint,
          l.personNoMatches,
          l.profileMatches,
          l.profileWinRate,
          l.profilePodiums,
          l.profileBestScore,
          l.profileAverage,
          l.profileStreak,
          l.profileByGame,
          l.profileHistory,
          l.profileEmpty,
          l.lastConfigApplied,
          l.playRecorded,
          l.selectDice,
          l.selectDiceDesc,
          l.noDiceSelected,
          l.yourPool,
          l.rollResult,
          l.roll,
          l.rollDice,
          l.rolling,
          l.total,
          l.shakeToRoll,
          l.newChallenge,
          l.minPlayers,
          l.maxPlayers,
          l.removeCover,
          l.searchWhereToBuy,
          l.addToWishlist,
          l.alreadyOnWishlist,
          l.addedToWishlist,
          l.buildNumber,
          l.sessionTimer,
          l.sessionStart,
          l.sessionPause,
          l.sessionReset,
          l.sessionFinish,
          l.sessionSaved,
          l.lastSession,
          l.searchCovers,
          l.searchCoversHint,
          l.coverSearchNoResults,
          l.coverSearchNoResultsDesc,
          l.coverSearchError,
          l.coverSearchErrorDesc,
          l.coverSearchBusy,
          l.coverSearchBusyDesc,
          l.openSource,
          l.notFoundTitle,
          l.notFoundMessage,
          l.backToCollection,
          l.startupErrorTitle,
          l.startupErrorMessage,
          l.retry,
          l.refresh,
          l.gameName,
          l.enterGameName,
          l.imageUrl,
          l.purchaseLink,
          l.price,
          l.editWishlistItem,
          l.saveChanges,
          l.createdAt,
          l.pleaseEnterGameName,
          l.pleaseEnterGameTitle,
          l.invalidUrl,
          l.invalidPrice,
          l.searchOnline,
          l.uploadImage,
          l.couldNotOpenLink,
          l.reset,
          l.start,
          l.playAgainLabel,
          l.fingerWinner,
          l.wishlistLongPressHint,
          l.defaultUserName,
          l.coverSearchIdle,
          l.coverSearchIdleDesc,
          l.tabCollection,
          l.tabRandomizer,
          l.tabWishlist,
          l.tabTools,
          l.tabScore,
          l.scoreHistoryTitle,
          l.scoreHistorySearch,
          l.scoreHistoryEmpty,
          l.scoreHistoryNoResults,
          l.scoreHistoryAll,
          l.scoreHistoryFinished,
          l.scoreHistoryAbandoned,
          l.scoreLatestMatches,
          l.scoreNewMatch,
          l.scoreHomeSubtitle,
          l.scoreHelpTooltip,
          l.scoreEmptyTitle,
          l.scoreEmptyBody,
          l.scoreHowTitle,
          l.scoreHow1,
          l.scoreHow2,
          l.scoreHow3,
          l.scoreHistoryHeading,
          l.scoreHistorySubtitle,
          l.scoreSeeAllF,
          l.scoreInProgress,
          l.scoreEditGame,
          l.scoreEditGameHint,
          l.scoreEditGameFree,
          l.scoreEditGameCollection,
          l.scoreEditGameSaved,
          l.scoreEditMatch,
          l.scoreDeleteMatch,
          l.scoreDeleteMatchTitle,
          l.scoreDeleteMatchBody,
          l.scoreDeleteMatchDone,
          l.scoreEditMatchSaved,
          l.scoreMatchDate,
          l.scoreMatchPlayers,
          l.scoreMatchAddPlayer,
          l.scoreMatchRoundPoints,
          l.scoreMatchAudit,
          l.scoreMatchAuditEmpty,
          l.scoreMatchEdited,
          l.friendsGames,
          l.friendsAddGame,
          l.friendsOwner,
          l.friendsOwnerHint,
          l.friendsEmpty,
          l.friendsAlreadyPlayed,
          l.friendsNeverPlayed,
          l.friendsAllOwners,
          l.tabSettings,
          l.tools,
          l.toolsSubtitle,
          l.wishlistDesc,
          l.filters,
          l.whatToPlayNow,
          l.notPlayedFor,
          l.homeShelf,
          l.homeHeroTitle,
          l.homePlayNow,
          l.greetingMorning,
          l.greetingAfternoon,
          l.greetingEvening,
          l.yourCollection,
          l.neverPlayedLabel,
          l.dustyLabel,
          l.playNowSubtitle,
          l.complexityLight,
          l.complexityModerate,
          l.complexityChallenging,
          l.notPlayed3Months,
          l.notPlayed3MonthsSub,
          l.onlyOwned,
          l.onlyOwnedSub,
          l.showGames,
          l.upToPrice200,
          l.wishlistTotal,
          l.gridView,
          l.listView,
          l.priority,
          l.priorityHigh,
          l.priorityNormal,
          l.priorityLow,
          l.sortPriority,
          l.playersAtTable,
          l.maxDuration,
          l.shelfState,
          l.recentlyAdded,
          l.rankingDesc,
          l.recordedWin,
          l.recordedLoss,
          l.shareCollection,
          l.shareCardTitle,
          l.gamesLabel,
          l.shareButton,
          l.currentPrice,
          l.targetPrice,
          l.priceAtTarget,
          l.sortBestDeal,
          l.priceHistory,
          l.noPriceHistory,
          l.editUserName,
          l.userName,
          l.userNameHint,
          l.clear,
          l.tapToEditName,
          l.shareCopiedFallback,
          l.shareEmptyTitle,
          l.shareEmptyDesc,
          l.scoreShareResult,
          l.scoreShareResultTitle,
          l.scoreShareTabPhoto,
          l.scoreShareTabVideo,
          l.scoreShareSharePhoto,
          l.scoreShareShareVideo,
          l.scoreShareFinalizingVideo,
          l.scoreShareChampion,
          l.scoreShareChampions,
          l.scoreShareRandomWinner,
          l.scoreShareFinalStandings,
          l.scoreSharePointsLabel,
          l.scoreShareFooter,
          l.scoreShareKicker,
          l.scoreShareVideoCta,
          l.scanBarcode,
          l.barcodeTitle,
          l.barcodeHint,
          l.barcodeManualLabel,
          l.barcodeManualHint,
          l.barcodeManualButton,
          l.barcodeInvalid,
          l.barcodePermissionDenied,
          l.barcodeCameraUnavailable,
          l.barcodeSearching,
          l.barcodeRegisterManually,
          l.addCategory,
          l.newCategoryTitle,
          l.categoryName,
          l.categoryNameRequired,
          l.friendsOwnerSuggestions,
          l.tabExpansions,
          l.expansionsTitle,
          l.expansionsSubtitle,
          l.expansionsEmpty,
          l.expansionName,
          l.expansionNotes,
          l.addExpansion,
          l.expansionNameRequired,
          l.deleteExpansionTitle,
          l.expansionAdded,
          l.expansionRemoved,
          l.scoreCustomStepTitle,
          l.scoreCustomStepSubtitle,
          l.scorePresetsTitle,
          l.scoreCustomizePreset,
          l.scoreSavePreset,
          l.scorePresetName,
          l.scorePresetNameRequired,
          l.scorePresetSearch,
          l.scorePresetNone,
          l.scorePresetIcon,
          l.scorePresetIconTitle,
          l.scoreBaseScoringTitle,
          l.scoreEndMatchTitle,
          l.scoreEndMatchBodyNone,
          l.scoreEndMatchRegister,
          l.scoreEndMatchRemove,
          l.expansionOwned,
          l.expansionAddToWishlist,
          l.expansionOnWishlist,
          l.expansionAddedToWishlist,
          l.scoreMaxPoints,
          l.scoreCardEntryModeTitle,
          l.scoreCardEntryCardsOnly,
          l.scoreCardEntryCardsInput,
          l.scoreCardEntryInputOnly,
          l.scoreCardsTokensTitle,
          l.scoreCardsClear,
          l.scoreCardsRemoveLast,
          l.scoreSelectItemsHint,
          l.scoreItemIncrement,
          l.scoreItemDecrement,
          l.avatarStylePerson,
          l.avatarStylePersonDesc,
          l.avatarStyleAnime,
          l.avatarStyleAnimeDesc,
          l.avatarStyleRobohash,
          l.avatarStyleRobohashDesc,
        ];
        expect(
          values.where((v) => v.trim().isEmpty),
          isEmpty,
          reason: 'empty getter in $code',
        );
      }
    });
  });
}
