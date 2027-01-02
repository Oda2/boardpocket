import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:boardpocket/data/database/database_helper.dart';
import 'package:boardpocket/data/database/web_database.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/models/mesa_models.dart';
import 'package:boardpocket/data/models/score_session.dart';
import 'package:boardpocket/data/repositories/mesa_repository.dart';
import 'package:boardpocket/data/repositories/score_repository.dart';
import 'package:boardpocket/data/repositories/settings_repository.dart';
import 'package:boardpocket/data/services/collection_stats.dart';
import 'package:boardpocket/data/services/ludopedia_service.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/player_provider.dart';
import 'package:boardpocket/presentation/providers/settings_provider.dart';
import 'package:boardpocket/presentation/providers/wishlist_provider.dart';
import 'package:boardpocket/presentation/screens/add_game_screen.dart';
import 'package:boardpocket/presentation/screens/game_detail_screen.dart';
import 'package:boardpocket/presentation/screens/statistics_screen.dart';
import 'package:boardpocket/presentation/widgets/complexity_bar.dart';
import 'package:boardpocket/presentation/widgets/game_loan_section.dart';
import 'package:boardpocket/presentation/widgets/loan_ribbon.dart';

import 'helpers/fake_repositories.dart';
import 'helpers/test_app.dart';

Game _game(
  String id, {
  String title = 'Dobro',
  int totalPlays = 0,
  DateTime? lastPlayed,
  double? complexity,
  int? priceCents,
  DateTime? acquiredAt,
  bool owned = true,
  bool former = false,
}) => Game(
  id: id,
  title: title,
  players: '2-6',
  time: '15m',
  category: 'Jogo de Cartas, Jogo de Entrada',
  complexity: complexity,
  totalPlays: totalPlays,
  lastPlayed: lastPlayed,
  purchasePriceCents: priceCents,
  acquiredAt: acquiredAt,
  isOwned: owned,
  isFormer: former,
  createdAt: DateTime(2026, 1, 1),
  updatedAt: DateTime(2026, 1, 1),
);

ScoreSessionDetail _match(
  String id,
  List<(String, String, int)> players, {
  String? winnerId,
}) {
  return ScoreSessionDetail(
    session: ScoreSession(
      id: id,
      gameTitle: 'Dobro',
      mode: ScoreMode.free,
      status: 'finished',
      winnerPlayerId: winnerId,
      startedAt: DateTime(2026, 12, 1),
      finishedAt: DateTime(2026, 12, 1),
    ),
    players: [
      for (var i = 0; i < players.length; i++)
        ScoreSessionPlayer(
          sessionId: id,
          playerId: players[i].$1,
          playerName: players[i].$2,
          seatOrder: i,
          finalTotal: players[i].$3,
          placement: players[i].$1 == winnerId ? 1 : 2,
        ),
    ],
    rounds: const [],
  );
}

class _FakeLudopedia extends LudopediaService {
  @override
  Future<LudopediaSearchResult> search(
    String token,
    String query, {
    String? type,
    int? baseGameId,
    int page = 1,
  }) async {
    return const LudopediaSearchResult(
      LudopediaStatus.ok,
      games: [LudopediaGame(id: 42, name: 'Dobro')],
      total: 1,
    );
  }

  @override
  Future<LudopediaDetailResult> detail(String token, int id) async {
    return const LudopediaDetailResult(
      LudopediaStatus.ok,
      game: LudopediaGame(
        id: 42,
        name: 'Dobro',
        minPlayers: 2,
        maxPlayers: 6,
        playTimeMinutes: 15,
        complexity: 1.1,
        category: 'Jogo de Cartas',
      ),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('schema v19 fields', () {
    test('game round-trips acquired date and price', () {
      final game = _game(
        'g1',
        acquiredAt: DateTime(2026, 12, 25),
        priceCents: 19990,
      );
      final restored = Game.fromMap(game.toMap());
      expect(restored.acquiredAt, DateTime(2026, 12, 25));
      expect(restored.purchasePriceCents, 19990);
      // Legacy rows without the columns stay null, never invented.
      final legacy = Game.fromMap({
        'id': 'old',
        'title': 'Azul',
        'players': '2-4',
        'time': '45m',
        'category': '',
        'created_at': 0,
        'updated_at': 0,
      });
      expect(legacy.acquiredAt, isNull);
      expect(legacy.purchasePriceCents, isNull);
    });

    test('backup export/import keeps acquired date and price', () async {
      final db = WebDatabase();
      await db.insertGame(
        _game(
          'g1',
          acquiredAt: DateTime(2026, 6, 1),
          priceCents: 12345,
        ).toMap(),
      );
      final exported = await db.exportAllData();
      final games = exported['games'] as List;
      expect((games.first as Map)['acquired_at'], isNotNull);
      expect((games.first as Map)['purchase_price_cents'], 12345);

      final restoredDb = WebDatabase();
      await restoredDb.importAllData(exported);
      final rows = await restoredDb.getAllGames();
      final restored = Game.fromMap(rows.first);
      expect(restored.acquiredAt, DateTime(2026, 6, 1));
      expect(restored.purchasePriceCents, 12345);
    });
  });

  group('collection statistics', () {
    test('summary, h-index, cost per play, stale and rivalries', () {
      final now = DateTime(2027, 1, 1);
      final games = [
        _game(
          'a',
          title: 'A',
          totalPlays: 10,
          complexity: 1.1,
          priceCents: 10000,
          lastPlayed: DateTime(2026, 12, 30),
        ),
        _game(
          'b',
          title: 'B',
          totalPlays: 5,
          complexity: 2.9,
          priceCents: 20000,
          lastPlayed: DateTime(2026, 1, 1),
        ),
        _game('c', title: 'C', totalPlays: 3, complexity: 4.0),
        _game('d', title: 'D', totalPlays: 0),
        _game('e', title: 'E', totalPlays: 99, owned: false),
        _game('f', title: 'F', totalPlays: 99, former: true, owned: false),
      ];
      final matches = [
        _match('m1', [
          ('ana', 'Ana', 50),
          ('beto', 'Beto', 30),
        ], winnerId: 'ana'),
        _match('m2', [
          ('ana', 'Ana', 20),
          ('beto', 'Beto', 40),
        ], winnerId: 'beto'),
        _match('m3', [
          ('ana', 'Ana', 60),
          ('beto', 'Beto', 10),
        ], winnerId: 'ana'),
      ];
      final stats = computeCollectionStats(
        games: games,
        finishedMatches: matches,
        now: now,
      );
      expect(stats.shelfGames, 4);
      expect(stats.totalPlays, 18);
      expect(stats.playedGames, 3);
      expect(stats.neverPlayed, 1);
      expect(stats.averageComplexity, closeTo(2.67, 0.01));
      expect(stats.investedCents, 30000);
      // Plays 10,5,3,0 -> h=3 (3 games with 3+ plays).
      expect(stats.hIndex, 3);
      expect(stats.costPerPlay.map((e) => e.game.id), ['a', 'b']);
      expect(stats.costPerPlay.first.costCents, 1000);
      // D never played first, then B (365 days), C never? C has no
      // lastPlayed either: never-played group before B.
      expect(
        stats.staleGames.map((e) => e.game.id),
        containsAll(['b', 'c', 'd']),
      );
      expect(stats.staleGames.last.game.id, 'b');
      expect(stats.rivalries, hasLength(1));
      final rivalry = stats.rivalries.single;
      expect(rivalry.matches, 3);
      expect({rivalry.winsA, rivalry.winsB}, {2, 1});
    });

    testWidgets('statistics screen shows the numbers', (tester) async {
      await pumpTestApp(
        tester,
        StatisticsScreen(
          gamesOverride: [
            _game(
              'a',
              title: 'Dobro',
              totalPlays: 4,
              complexity: 1.1,
              priceCents: 8000,
              lastPlayed: DateTime(2026, 12, 1),
            ),
          ],
          matchesOverride: const [],
          nowOverride: DateTime(2027, 1, 1),
        ),
        locale: const Locale('pt'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Estatísticas'), findsOneWidget);
      expect(find.byKey(const ValueKey('stats-h-index-value')), findsOneWidget);
      expect(find.text('1'), findsWidgets);
      await tester.scrollUntilVisible(find.text('Custo por partida'), 200);
      expect(find.textContaining('R\$ 20,00'), findsOneWidget);
    });
  });

  group('edit match reflects on the collection (bug)', () {
    test('moving the game moves record and counters', () async {
      final helper = DatabaseHelper.withInterface(WebDatabase());
      final repo = ScoreRepository(databaseHelper: helper);
      final finishedAt = DateTime(2026, 12, 20, 21);
      await helper.insertPlayer({
        'id': 'ana',
        'name': 'Ana',
        'created_at': 0,
        'is_owner': 1,
      });
      await helper.insertPlayer({
        'id': 'beto',
        'name': 'Beto',
        'created_at': 0,
        'is_owner': 0,
      });
      await helper.insertGame(
        _game('wrong', title: 'Errado')
            .copyWith(
              totalPlays: 1,
              wins: 1,
              winRate: 100,
              lastPlayed: finishedAt,
            )
            .toMap(),
      );
      await helper.insertGame(_game('right', title: 'Dobro').toMap());
      await helper.insertPlayRecord({
        'id': 'play-1',
        'game_id': 'wrong',
        'won': 1,
        'played_at': finishedAt.millisecondsSinceEpoch,
        'duration_ms': null,
        'outcome_recorded': 1,
      });
      final session = ScoreSession(
        id: 's1',
        gameId: 'wrong',
        gameTitle: 'Errado',
        mode: ScoreMode.free,
        status: 'finished',
        winnerPlayerId: 'ana',
        startedAt: finishedAt,
        finishedAt: finishedAt,
      );
      await repo.createSession(session, [
        const ScoreSessionPlayer(
          sessionId: 's1',
          playerId: 'ana',
          playerName: 'Ana',
          seatOrder: 0,
          finalTotal: 50,
          placement: 1,
        ),
        const ScoreSessionPlayer(
          sessionId: 's1',
          playerId: 'beto',
          playerName: 'Beto',
          seatOrder: 1,
          finalTotal: 30,
          placement: 2,
        ),
      ]);
      await repo.addRound('s1', {'ana': 50, 'beto': 30});

      await repo.editMatch(
        's1',
        title: 'Dobro',
        gameId: 'right',
        date: finishedAt,
        players: [(id: 'ana', name: 'Ana'), (id: 'beto', name: 'Beto')],
        roundsPoints: [
          {'ana': 50, 'beto': 30},
        ],
      );

      final wrong = Game.fromMap((await helper.getGameById('wrong'))!);
      final right = Game.fromMap((await helper.getGameById('right'))!);
      expect(wrong.totalPlays, 0);
      expect(wrong.wins, 0);
      expect(wrong.lastPlayed, isNull);
      expect(await helper.getPlayRecords('wrong'), isEmpty);
      expect(right.totalPlays, 1);
      expect(right.wins, 1);
      expect(right.lastPlayed, finishedAt);
      expect(await helper.getPlayRecords('right'), hasLength(1));

      // Correcting the points flips the winner: win becomes loss.
      await repo.editMatch(
        's1',
        title: 'Dobro',
        gameId: 'right',
        date: finishedAt,
        players: [(id: 'ana', name: 'Ana'), (id: 'beto', name: 'Beto')],
        roundsPoints: [
          {'ana': 10, 'beto': 30},
        ],
      );
      final flipped = Game.fromMap((await helper.getGameById('right'))!);
      expect(flipped.totalPlays, 1);
      expect(flipped.wins, 0);
      expect(flipped.losses, 1);

      // Unlinking removes the play from the collection entirely.
      await repo.editMatch(
        's1',
        title: 'Dobro',
        date: finishedAt,
        players: [(id: 'ana', name: 'Ana'), (id: 'beto', name: 'Beto')],
        roundsPoints: [
          {'ana': 10, 'beto': 30},
        ],
      );
      final unlinked = Game.fromMap((await helper.getGameById('right'))!);
      expect(unlinked.totalPlays, 0);
      expect(await helper.getPlayRecords('right'), isEmpty);
    });
  });

  group('complexity vertical bar', () {
    testWidgets('tap sets 0.1 steps and shows the value', (tester) async {
      var value = 1.1;
      await pumpTestApp(
        tester,
        StatefulBuilder(
          builder: (context, setState) => ComplexityBarInput(
            value: value,
            valueLabel: '$value de 5',
            onChanged: (v) => setState(() => value = v),
          ),
        ),
        scaffold: true,
      );
      expect(find.text('1.1'), findsWidgets);
      final track = find.byKey(const ValueKey('complexity-bar-track'));
      final rect = tester.getRect(track);
      // Tap near the top: close to 5.
      await tester.tapAt(Offset(rect.center.dx, rect.top + 4));
      await tester.pumpAndSettle();
      expect(value, greaterThan(4.5));
      // Tap at the bottom: 0.
      await tester.tapAt(Offset(rect.center.dx, rect.bottom - 2));
      await tester.pumpAndSettle();
      expect(value, lessThan(0.2));
    });
  });

  group('game form', () {
    Future<MockGameRepository> pumpForm(
      WidgetTester tester, {
      Game? existing,
      SettingsProvider? settings,
      LudopediaService? ludopedia,
    }) async {
      final repo = MockGameRepository();
      if (existing != null) await repo.create(existing);
      final gameProvider = GameProvider(repository: repo);
      await gameProvider.loadGames();
      await pumpTestApp(
        tester,
        AddGameScreen(gameId: existing?.id, ludopediaService: ludopedia),
        locale: const Locale('pt'),
        providers: (app) => MultiProvider(
          providers: [
            ChangeNotifierProvider<GameProvider>.value(value: gameProvider),
            ChangeNotifierProvider<PlayerProvider>(
              create: (_) => PlayerProvider(repository: MockPlayerRepository()),
            ),
            if (settings != null)
              ChangeNotifierProvider<SettingsProvider>.value(value: settings),
          ],
          child: app,
        ),
      );
      await tester.pumpAndSettle();
      return repo;
    }

    testWidgets('category combo searches and picks, incl. none', (
      tester,
    ) async {
      await pumpForm(tester, existing: _game('g1'));
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('category-combo')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const ValueKey('category-combo')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('category-search-field')),
        findsOneWidget,
      );
      await tester.enterText(
        find.byKey(const ValueKey('category-search-field')),
        'party',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('category-option-Party')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('category-combo-value')))
            .data,
        contains('Festa'),
      );
      // And "no category" is one tap away.
      await tester.tap(find.byKey(const ValueKey('category-combo')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('category-option-none')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('category-combo-value')))
            .data,
        contains('Sem categoria'),
      );
    });

    testWidgets('acquired defaults to today; price and complexity save', (
      tester,
    ) async {
      final repo = await pumpForm(tester);
      await tester.enterText(find.byType(TextField).first, 'Novo Jogo');
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('acquired-at-field')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      final today = MaterialLocalizations.of(
        tester.element(find.byKey(const ValueKey('acquired-at-value'))),
      ).formatShortDate(DateTime.now());
      expect(find.text(today), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'ex.: 199,90'),
        '199,90',
      );
      await tester.scrollUntilVisible(
        find.text('Adicionar à Coleção'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Adicionar à Coleção'));
      await tester.pumpAndSettle();
      final saved = (await repo.getAll()).single;
      expect(saved.purchasePriceCents, 19990);
      expect(saved.acquiredAt, isNotNull);
      expect(saved.acquiredAt!.day, DateTime.now().day);
      expect(saved.complexity, 3.0);
    });

    testWidgets('ludopedia sync disabled without token, works with one', (
      tester,
    ) async {
      final settings = SettingsProvider(repository: SettingsRepository());
      await pumpForm(
        tester,
        existing: _game('g1', complexity: 3),
        settings: settings,
        ludopedia: _FakeLudopedia(),
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('ludopedia-sync-game')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      final button = tester.widget<FilledButton>(
        find.descendant(
          of: find.byKey(const ValueKey('ludopedia-sync-game')),
          matching: find.byType(FilledButton),
        ),
      );
      expect(button.onPressed, isNull);
      expect(find.textContaining('token da Ludopedia'), findsOneWidget);

      await settings.setLudopediaToken('token-de-teste');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ludopedia-sync-game')));
      await tester.pumpAndSettle();
      expect(find.textContaining('atualizado pela Ludopedia'), findsOneWidget);
      // Complexity came from Ludopedia: 1.1, not truncated to 1 star.
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('complexity-bar-value')),
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('1.1'), findsWidgets);
    });
  });

  group('loan history edit/remove + detail ribbon/buttons', () {
    testWidgets('history record edits and deletes with confirmation', (
      tester,
    ) async {
      final helper = DatabaseHelper.withInterface(WebDatabase());
      final repo = MesaRepository(db: helper);
      await repo.addLoan(
        GameLoan(
          id: 'loan-1',
          gameId: 'g1',
          borrowerName: 'Carlota',
          loanedAt: DateTime(2027, 1, 1),
          returnedAt: DateTime(2027, 1, 2),
          createdAt: DateTime(2027, 1, 1),
        ),
      );
      final gameRepo = MockGameRepository();
      await gameRepo.create(_game('g1'));
      await pumpTestApp(
        tester,
        GameLoanSection(game: _game('g1'), repository: repo),
        locale: const Locale('pt'),
        scaffold: true,
        providers: (app) => MultiProvider(
          providers: [
            ChangeNotifierProvider<GameProvider>(
              create: (_) => GameProvider(repository: gameRepo),
            ),
            ChangeNotifierProvider<PlayerProvider>(
              create: (_) => PlayerProvider(repository: MockPlayerRepository()),
            ),
          ],
          child: app,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Carlota'), findsWidgets);

      // Edit: rename the borrower.
      await tester.tap(find.byKey(const ValueKey('loan-record-loan-1-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('loan-record-loan-1-edit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('loan-borrower-field')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('loan-borrower-search')),
        'Lurdinha',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('loan-borrower-free')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('loan-save')));
      await tester.pumpAndSettle();
      expect((await repo.loans(gameId: 'g1')).single.borrowerName, 'Lurdinha');
      expect(find.text('Lurdinha'), findsWidgets);

      // Delete: asks first, then removes.
      await tester.tap(find.byKey(const ValueKey('loan-record-loan-1-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('loan-record-loan-1-delete')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Remover este registro'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('history-delete-confirm')));
      await tester.pumpAndSettle();
      expect(await repo.loans(gameId: 'g1'), isEmpty);
    });

    testWidgets('detail cover shows EMPRESTADO ribbon when loaned', (
      tester,
    ) async {
      final helper = DatabaseHelper.withInterface(WebDatabase());
      final mesa = MesaRepository(db: helper);
      await mesa.addLoan(
        GameLoan(
          id: 'loan-1',
          gameId: 'g1',
          borrowerName: 'Carlota',
          loanedAt: DateTime(2027, 1, 1),
          createdAt: DateTime(2027, 1, 1),
        ),
      );
      final gameRepo = MockGameRepository();
      await gameRepo.create(_game('g1', complexity: 1.1));
      final gameProvider = GameProvider(
        repository: gameRepo,
        mesaRepository: mesa,
      );
      await gameProvider.loadGames();
      expect(gameProvider.isLoaned('g1'), isTrue);
      await pumpTestApp(
        tester,
        const GameDetailScreen(gameId: 'g1'),
        locale: const Locale('pt'),
        providers: (app) => MultiProvider(
          providers: [
            ChangeNotifierProvider<GameProvider>.value(value: gameProvider),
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
      expect(find.byType(LoanRibbon), findsOneWidget);
      expect(find.text('EMPRESTADO'), findsOneWidget);
      // Detail actions live in the overflow sheet now; the
      // overview stays clean (loaned game: return, no lend).
      expect(find.byKey(const ValueKey('game-add-expansion')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('game-detail-actions')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('game-add-expansion')), findsOneWidget);
      expect(find.byKey(const ValueKey('loan-return')), findsOneWidget);
      expect(find.byKey(const ValueKey('loan-lend')), findsNothing);
    });
  });
}
