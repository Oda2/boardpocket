import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/data/catalog/catalog_migrations.dart';
import 'package:boardpocket/data/database/database_helper.dart';
import 'package:boardpocket/data/database/web_database.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/models/game_expansion.dart';
import 'package:boardpocket/data/models/player.dart';
import 'package:boardpocket/data/models/score_rule.dart';
import 'package:boardpocket/data/models/score_session.dart';
import 'package:boardpocket/data/models/scoring_preset.dart';
import 'package:boardpocket/data/models/wishlist_item.dart';
import 'package:boardpocket/data/repositories/game_repository.dart';
import 'package:boardpocket/data/repositories/interfaces/game_repository_interface.dart';
import 'package:boardpocket/data/repositories/interfaces/player_repository_interface.dart';
import 'package:boardpocket/data/repositories/interfaces/wishlist_repository_interface.dart';
import 'package:boardpocket/data/repositories/score_repository.dart';
import 'package:boardpocket/data/services/game_expansions_seed.dart';
import 'package:boardpocket/data/services/match_share_service.dart';
import 'package:boardpocket/data/services/score_engine.dart';
import 'package:boardpocket/data/services/scoring_preset_defaults.dart';
import 'package:boardpocket/data/services/scoring_preset_service.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/player_provider.dart';
import 'package:boardpocket/presentation/providers/score_provider.dart';
import 'package:boardpocket/presentation/providers/session_timer_provider.dart';
import 'package:boardpocket/presentation/providers/wishlist_provider.dart';
import 'package:boardpocket/presentation/screens/add_game_screen.dart';
import 'package:boardpocket/presentation/screens/game_detail_screen.dart';
import 'package:boardpocket/presentation/screens/score_screen.dart';
import 'package:boardpocket/presentation/widgets/match_share_card.dart';

import 'helpers/test_app.dart';

class _MemoryGameRepo implements IGameRepository {
  final List<Game> games = [];
  final List<GameExpansion> expansions = [];

  @override
  Future<Game> create(Game game) async {
    games.add(game);
    return game;
  }

  @override
  Future<List<Game>> getAll() async => List.of(games);

  @override
  Future<List<String>> getCategories() async =>
      games.map((g) => g.category).where((c) => c.isNotEmpty).toSet().toList();

  @override
  Future<Game?> getById(String id) async {
    for (final game in games) {
      if (game.id == id) return game;
    }
    return null;
  }

  @override
  Future<List<Game>> getByCategory(String category) async =>
      games.where((g) => g.category == category).toList();

  @override
  Future<List<Game>> search(String query) async =>
      games.where((g) => g.title.contains(query)).toList();

  @override
  Future<void> update(Game game) async {
    final i = games.indexWhere((g) => g.id == game.id);
    if (i >= 0) games[i] = game;
  }

  @override
  Future<void> delete(String id) async => games.removeWhere((g) => g.id == id);

  @override
  Future<void> recordPlay(String id, bool won, {int? durationMs}) async {}
}

class _ExpansionMemoryRepo extends _MemoryGameRepo
    implements GameExpansionRepository {
  @override
  Future<GameExpansion> createExpansion(GameExpansion expansion) async {
    expansions.add(expansion);
    return expansion;
  }

  @override
  Future<List<GameExpansion>> getExpansions(String gameId) async =>
      expansions.where((e) => e.gameId == gameId).toList();

  @override
  Future<void> deleteExpansion(String id) async =>
      expansions.removeWhere((e) => e.id == id);

  @override
  Future<void> updateExpansion(GameExpansion expansion) async {
    final i = expansions.indexWhere((e) => e.id == expansion.id);
    if (i >= 0) expansions[i] = expansion;
  }
}

class _PlayerRepo implements IPlayerRepository {
  _PlayerRepo(this.items);
  final List<Player> items;
  @override
  Future<Player> create(Player player) async {
    items.add(player);
    return player;
  }

  @override
  Future<List<Player>> getAll() async => List.of(items);
  @override
  Future<void> delete(String id) async => items.removeWhere((p) => p.id == id);
}

class _WishlistRepo implements IWishlistRepository {
  final List<WishlistItem> items = [];
  @override
  Future<WishlistItem> create(WishlistItem item) async {
    items.add(item);
    return item;
  }

  @override
  Future<void> delete(String id) async => items.removeWhere((i) => i.id == id);
  @override
  Future<List<WishlistItem>> getAll() async => List.of(items);
  @override
  Future<WishlistItem?> getById(String id) async {
    for (final item in items) {
      if (item.id == id) return item;
    }
    return null;
  }

  @override
  Future<void> update(WishlistItem item) async {
    final i = items.indexWhere((e) => e.id == item.id);
    if (i >= 0) items[i] = item;
  }
}

Game _game({String? slug, String category = 'Strategy'}) => Game(
  id: 'g1',
  title: 'Catan',
  players: '3-4',
  time: '60m',
  category: category,
  catalogSlug: slug,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

ScoreSessionDetail _tieDetail({String tieBreak = 'shared'}) =>
    ScoreSessionDetail(
      session: ScoreSession(
        id: 's1',
        gameTitle: 'Catan',
        targetScore: 10,
        status: 'finished',
        tieBreak: tieBreak,
        winnerPlayerId: tieBreak == 'random' ? 'b' : null,
        startedAt: DateTime(2026, 12, 20, 20),
        finishedAt: DateTime(2026, 12, 20, 21),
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
          entries: const {'a': 10, 'b': 10},
        ),
      ],
    );

Future<void> _openScoreSetup(
  WidgetTester tester, {
  ScoreProvider? scoreProvider,
  GameProvider? gameProvider,
  ScoringPresetService? presetService,
}) async {
  SharedPreferences.setMockInitialValues({});
  final players = [
    Player(id: 'a', name: 'Ana', createdAt: DateTime(2026)),
    Player(id: 'b', name: 'Beto', createdAt: DateTime(2026)),
  ];
  final score =
      scoreProvider ??
      ScoreProvider(
        repository: ScoreRepository(
          databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
        ),
      );
  final playerProvider = PlayerProvider(repository: _PlayerRepo(players));
  await playerProvider.loadPlayers();
  await tester.pumpWidget(
    wrapTestApp(
      ScoreScreen(presetService: presetService),
      providers: (app) => MultiProvider(
        providers: [
          ChangeNotifierProvider<PlayerProvider>.value(value: playerProvider),
          ChangeNotifierProvider<GameProvider>.value(
            value: gameProvider ?? GameProvider(repository: _MemoryGameRepo()),
          ),
          ChangeNotifierProvider<ScoreProvider>.value(value: score),
        ],
        child: app,
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Ana'));
  await tester.tap(find.text('Beto'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Continue'));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('random tie-break in share', () {
    test('random winner sets tieBreak and share text/card flag', () async {
      SharedPreferences.setMockInitialValues({});
      final repo = ScoreRepository(
        databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
      );
      await repo.createSession(
        ScoreSession(
          id: 's1',
          gameTitle: 'Catan',
          targetScore: 10,
          startedAt: DateTime(2026),
        ),
        const [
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
      );
      await repo.addRound('s1', {'a': 10, 'b': 10});
      await repo.finishSession('s1', winnerPlayerId: 'b');
      final detail = (await repo.getSession('s1'))!;
      expect(detail.session.tieBreak, 'random');
      final data = MatchShareData.fromDetail(detail);
      expect(data.randomWinner, isTrue);
      expect(data.winnerName, 'Beto');
      expect(
        data.shareText(AppLocalizations(const Locale('en'))),
        contains('after a random draw'),
      );
      final shared = MatchShareData.fromDetail(_tieDetail());
      expect(shared.randomWinner, isFalse);
      expect(shared.isTie, isTrue);
    });

    testWidgets('photo and reel show the random winner badge', (tester) async {
      final data = MatchShareData.fromDetail(_tieDetail(tieBreak: 'random'));
      await tester.pumpWidget(
        wrapTestApp(
          SingleChildScrollView(
            child: Column(
              children: [
                MatchShareCard(data: data, media: const MatchMedia()),
                MatchReelFrame(
                  data: data,
                  media: const MatchMedia(),
                  progress: 1,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('match-share-random-winner')),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('match-reel-random-winner')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.byKey(const ValueKey('match-reel-random-winner')),
        findsOneWidget,
      );
      expect(find.text('Winner picked at random'), findsWidgets);
    });
  });

  group('game expansions', () {
    test(
      'seed catalog expands known slugs and persists relationship',
      () async {
        SharedPreferences.setMockInitialValues({});
        final helper = DatabaseHelper.withInterface(WebDatabase());
        final repo = GameRepository(databaseHelper: helper);
        final provider = GameProvider(repository: repo);
        final game = _game(slug: 'catan');
        await provider.addGame(game);
        final expansions = await provider.getExpansions(game.id);
        expect(expansions, hasLength(3));
        expect(expansions.first.name, contains('Seafarers'));

        final added = await provider.addExpansion(
          gameId: game.id,
          name: 'Custom Expansion',
          description: 'House rules',
        );
        expect(
          (await provider.getExpansions(game.id)).map((e) => e.name),
          contains('Custom Expansion'),
        );
        await provider.updateExpansion(
          expansions.first.copyWith(isOwned: true),
        );
        expect((await provider.getExpansions(game.id)).first.isOwned, isTrue);
        await provider.deleteExpansion(added.id);
        expect(
          (await provider.getExpansions(game.id)).map((e) => e.name),
          isNot(contains('Custom Expansion')),
        );

        // Backup round-trip carries the relationship table.
        final backup = await helper.exportAllData();
        expect(backup['game_expansions'], hasLength(3));
        final restored = WebDatabase();
        await restored.importAllData(backup);
        expect(await restored.getGameExpansions(game.id), hasLength(3));
      },
    );

    test('expansion seeds cover localization', () {
      expect(
        gameExpansionSeeds.keys,
        containsAll(['catan', 'ticket-to-ride', 'carcassonne']),
      );
      final seed = gameExpansionSeeds['catan']!.first;
      expect(seed.nameFor('pt'), 'Catan: Navegadores');
      expect(seed.nameFor('es'), 'Catan: Navegantes');
      expect(seed.descriptionFor('en'), isNotEmpty);
      expect(seed.descriptionFor('pt'), isNotEmpty);
      expect(seed.descriptionFor('es'), isNotEmpty);
    });

    testWidgets('detail shows Expansions tab only with linked expansions', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final helper = DatabaseHelper.withInterface(WebDatabase());
      final provider = GameProvider(
        repository: GameRepository(databaseHelper: helper),
      );
      await provider.addGame(_game(slug: 'catan'));
      await provider.addGame(
        Game(
          id: 'g2',
          title: 'Azul',
          players: '2-4',
          time: '45m',
          category: 'Abstract',
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
        ),
      );
      final seeded = await provider.getExpansions('g1');
      final firstExpansion = seeded.first;
      final wishlistRepo = _WishlistRepo();
      final wishlist = WishlistProvider(repository: wishlistRepo);
      await wishlist.loadItems();
      await tester.pumpWidget(
        wrapTestApp(
          const GameDetailScreen(gameId: 'g1'),
          providers: (app) => MultiProvider(
            providers: [
              ChangeNotifierProvider<GameProvider>.value(value: provider),
              ChangeNotifierProvider(create: (_) => SessionTimerProvider()),
              ChangeNotifierProvider<WishlistProvider>.value(value: wishlist),
            ],
            child: app,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Expansions'), findsOneWidget);
      await tester.tap(find.text('Expansions'));
      await tester.pumpAndSettle();
      expect(find.text('Catan: Seafarers'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Catan: Cities & Knights'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Catan: Cities & Knights'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Catan: Seafarers'),
        -200,
        scrollable: find.byType(Scrollable).last,
      );

      // Mark ownership and send an unowned expansion to the wishlist.
      final wishlistButton = find.byKey(
        ValueKey('expansion-wishlist-${firstExpansion.id}'),
      );
      await tester.tap(wishlistButton);
      await tester.pumpAndSettle();
      expect(
        wishlistRepo.items.any((item) => item.title == firstExpansion.name),
        isTrue,
      );
      expect(find.text('On wishlist'), findsOneWidget);
      await tester.tap(
        find.byKey(ValueKey('expansion-owned-${firstExpansion.id}')),
      );
      await tester.pumpAndSettle();
      expect(
        (await provider.getExpansions('g1'))
            .firstWhere((e) => e.id == firstExpansion.id)
            .isOwned,
        isTrue,
      );

      // Add a new expansion and delete it via the tab.
      await tester.drag(find.byType(Scrollable).last, const Offset(0, 400));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('expansion-add-button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('expansion-add-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('expansion-save-button')));
      await tester.pumpAndSettle();
      expect(find.text('Enter the expansion name.'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('expansion-name-field')),
        'Mini Expansion',
      );
      await tester.enterText(
        find.byKey(const ValueKey('expansion-notes-field')),
        'Extra tiles',
      );
      await tester.tap(find.byKey(const ValueKey('expansion-save-button')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Mini Expansion'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Mini Expansion'), findsOneWidget);

      await tester.drag(find.byType(Scrollable).first, const Offset(0, -200));
      await tester.pumpAndSettle();
      final deleteBtn = find.descendant(
        of: find.ancestor(
          of: find.text('Mini Expansion'),
          matching: find.byType(ListTile),
        ),
        matching: find.byIcon(Icons.delete_outline),
      );
      await tester.ensureVisible(deleteBtn);
      await tester.pumpAndSettle();
      await tester.tap(deleteBtn);
      await tester.pumpAndSettle();
      expect(find.text('Delete expansion?'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('expansion-delete-confirm')));
      await tester.pumpAndSettle();
      expect(find.text('Mini Expansion'), findsNothing);
    });

    testWidgets('game without expansions hides tab and allows adding one', (
      tester,
    ) async {
      final provider = GameProvider(repository: _ExpansionMemoryRepo());
      await provider.addGame(
        Game(
          id: 'g1',
          title: 'Azul',
          players: '2-4',
          time: '45m',
          category: 'Abstract',
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
        ),
      );
      await tester.pumpWidget(
        wrapTestApp(
          const GameDetailScreen(gameId: 'g1'),
          providers: (app) => MultiProvider(
            providers: [
              ChangeNotifierProvider<GameProvider>.value(value: provider),
              ChangeNotifierProvider(create: (_) => SessionTimerProvider()),
              ChangeNotifierProvider(
                create: (_) => WishlistProvider(repository: _WishlistRepo()),
              ),
            ],
            child: app,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Expansions'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('game-detail-actions')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('game-add-expansion')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('expansion-name-field')),
        'Crystal Palace',
      );
      await tester.tap(find.byKey(const ValueKey('expansion-save-button')));
      await tester.pumpAndSettle();
      expect(find.text('Expansions'), findsOneWidget);
    });
  });

  group('game form categories and owner suggestions', () {
    testWidgets('adds a custom category and selects it', (tester) async {
      final repo = _MemoryGameRepo();
      final provider = GameProvider(repository: repo);
      await tester.pumpWidget(
        wrapTestApp(
          const AddGameScreen(),
          providers: (app) => MultiProvider(
            providers: [
              ChangeNotifierProvider<GameProvider>.value(value: provider),
              ChangeNotifierProvider(
                create: (_) => PlayerProvider(repository: _PlayerRepo([])),
              ),
            ],
            child: app,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('add-category-button')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('add-category-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('new-category-save')));
      await tester.pumpAndSettle();
      expect(find.text('Enter a category name.'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('new-category-field')),
        'Deckbuilder',
      );
      await tester.tap(find.byKey(const ValueKey('new-category-save')));
      await tester.pumpAndSettle();
      expect(find.text('Deckbuilder'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'Dominion');
      await tester.tap(find.text('Add to Collection').last);
      await tester.pumpAndSettle();
      expect(repo.games.single.category, 'Deckbuilder');
    });

    testWidgets('friend game suggests registered people as owner', (
      tester,
    ) async {
      final repo = _MemoryGameRepo();
      final provider = GameProvider(repository: repo);
      final players = [
        Player(id: 'a', name: 'Ana', createdAt: DateTime(2026)),
        Player(id: 'b', name: 'Beto', createdAt: DateTime(2026)),
      ];
      final playerProvider = PlayerProvider(repository: _PlayerRepo(players));
      await playerProvider.loadPlayers();
      await tester.pumpWidget(
        wrapTestApp(
          const AddGameScreen(friend: true),
          providers: (app) => MultiProvider(
            providers: [
              ChangeNotifierProvider<GameProvider>.value(value: provider),
              ChangeNotifierProvider<PlayerProvider>.value(
                value: playerProvider,
              ),
            ],
            child: app,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('owner-field')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('owner-field')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('owner-suggestion-Beto')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Azul');
      await tester.tap(find.text('Add to Collection').last);
      await tester.pumpAndSettle();
      expect(repo.games.single.ownerName, 'Beto');
      expect(repo.games.single.isOwned, isFalse);
    });
  });

  group('score setup presets', () {
    test('target default is 100 and Flip 7 wording is gone', () {
      for (final code in ['en', 'pt', 'es']) {
        final l10n = AppLocalizations(Locale(code));
        expect(l10n.modeTargetCardDesc(100), isNot(contains('Flip')));
        expect(l10n.scoreRuleLabel('cards'), 'Flip 7');
      }
      expect(
        AppLocalizations(const Locale('pt')).scoreRuleLabel('standard'),
        'Maior pontuação vence',
      );
      expect(
        AppLocalizations(const Locale('en')).scoreRuleLabel('standard'),
        'Highest score wins',
      );
      expect(
        AppLocalizations(const Locale('es')).scoreRuleLabel('standard'),
        'Gana la puntuación más alta',
      );
    });

    testWidgets('default target field starts at 100', (tester) async {
      await _openScoreSetup(tester);
      final targetFinder = find.byWidgetPredicate(
        (widget) => widget is TextField && widget.controller?.text == '100',
      );
      await tester.scrollUntilVisible(
        targetFinder,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.widget<TextField>(targetFinder).controller?.text, '100');
      await tester.enterText(targetFinder, '0');
      await tester.pumpAndSettle();
      expect(find.text('Enter a target greater than 0'), findsOneWidget);
    });

    testWidgets(
      'presets include Ticket to Ride and Carcassonne; custom step saves a preset',
      (tester) async {
        await _openScoreSetup(tester);
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('score-personalized-card')),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('score-personalized-card')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();
        expect(find.text('Custom'), findsWidgets);
        expect(find.text('Step 3 of 4'), findsOneWidget);

        final ttrCard = find.byKey(const ValueKey('score-template-ticket'));
        final carcCard = find.byKey(
          const ValueKey('score-template-carcassonne'),
        );
        await tester.scrollUntilVisible(
          ttrCard,
          150,
          scrollable: find.byType(Scrollable).first,
        );
        expect(ttrCard, findsOneWidget);
        await tester.scrollUntilVisible(
          carcCard,
          150,
          scrollable: find.byType(Scrollable).first,
        );
        expect(carcCard, findsOneWidget);
        await tester.ensureVisible(ttrCard);
        await tester.pumpAndSettle();
        await tester.tap(ttrCard);
        await tester.pumpAndSettle();
        expect(find.text('1-car routes'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('score-save-preset-switch')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('score-save-preset-switch')),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('score-preset-name')),
          'Meu Preset',
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();
        expect(find.text('Step 4 of 4'), findsOneWidget);
        await tester.tap(find.text('Start'));
        await tester.pumpAndSettle();
        final score = tester
            .element(find.byType(ScoreScreen))
            .read<ScoreProvider>();
        expect(score.detail!.session.scoringRule, ScoreRule.custom);
        expect(score.detail!.session.customCategories, hasLength(9));
        expect(score.detail!.session.gameTitle, 'Ticket to Ride');
        final savedPreset = score.customPresets.single;
        expect(savedPreset.slug, 'user-meu-preset');
        expect(savedPreset.gameSlug, 'ticket-to-ride');
        expect(savedPreset.gameTitle, 'Ticket to Ride');
        expect(savedPreset.target, 100);
      },
    );

    testWidgets('modes are exclusive and personalized sets max points', (
      tester,
    ) async {
      bool selected(String key) => tester
          .widget<ListTile>(
            find.descendant(
              of: find.byKey(ValueKey(key)),
              matching: find.byType(ListTile),
            ),
          )
          .selected;

      await _openScoreSetup(tester);
      final personalized = find.byKey(
        const ValueKey('score-personalized-card'),
      );
      await tester.scrollUntilVisible(
        personalized,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(personalized);
      await tester.pumpAndSettle();
      expect(selected('score-personalized-card'), isTrue);

      // Switching back to Reach the target deselects Personalizado.
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 1500));
      await tester.pumpAndSettle();
      final targetCard = find.byKey(const ValueKey('score-mode-target'));
      await tester.scrollUntilVisible(
        targetCard,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(selected('score-mode-target'), isFalse);
      await tester.tap(targetCard);
      await tester.pumpAndSettle();
      expect(selected('score-mode-target'), isTrue);
      await tester.scrollUntilVisible(
        personalized,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(selected('score-personalized-card'), isFalse);

      // Personalizado configures the preset and its maximum score.
      await tester.tap(personalized);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Step 3 of 4'), findsOneWidget);
      final maxField = find.byKey(const ValueKey('score-max-points-field'));
      expect(tester.widget<TextField>(maxField).controller?.text, '100');
      final catanCard = find.byKey(const ValueKey('score-rule-catan'));
      await tester.scrollUntilVisible(
        catanCard,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(catanCard);
      await tester.pumpAndSettle();
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 1500));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(maxField).controller?.text, '10');
      await tester.enterText(maxField, '0');
      await tester.pumpAndSettle();
      expect(find.text('Enter a target greater than 0'), findsOneWidget);
      await tester.enterText(maxField, '25');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();
      final score = tester
          .element(find.byType(ScoreScreen))
          .read<ScoreProvider>();
      expect(score.detail!.session.scoringRule, ScoreRule.catan);
      expect(score.detail!.session.targetScore, 25);
      expect(score.detail!.session.mode, ScoreMode.target);
    });

    testWidgets('Flip 7 card input mode, tokens and saved preset', (
      tester,
    ) async {
      await _openScoreSetup(tester);
      final personalized = find.byKey(
        const ValueKey('score-personalized-card'),
      );
      await tester.scrollUntilVisible(
        personalized,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(personalized);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      final flipCard = find.byKey(const ValueKey('score-rule-cards'));
      await tester.scrollUntilVisible(
        flipCard,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(flipCard);
      await tester.pumpAndSettle();
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 1500));
      await tester.pumpAndSettle();
      final maxField = find.byKey(const ValueKey('score-max-points-field'));
      expect(tester.widget<TextField>(maxField).controller?.text, '200');
      final cardsOnly = find.byKey(
        const ValueKey('score-card-entry-cards-only'),
      );
      await tester.scrollUntilVisible(
        cardsOnly,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(cardsOnly);
      await tester.pumpAndSettle();
      final cardsInput = find.byKey(
        const ValueKey('score-card-entry-cards-input'),
      );
      await tester.scrollUntilVisible(
        cardsInput,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(cardsInput);
      await tester.pumpAndSettle();
      expect(tester.widget<ChoiceChip>(cardsInput).selected, isTrue);
      final inputOnly = find.byKey(const ValueKey('score-card-entry-input'));
      await tester.ensureVisible(inputOnly);
      await tester.pumpAndSettle();
      await tester.tap(inputOnly);
      await tester.pumpAndSettle();
      expect(tester.widget<ChoiceChip>(inputOnly).selected, isTrue);
      await tester.tap(cardsOnly);
      await tester.pumpAndSettle();

      final saveSwitch = find.byKey(const ValueKey('score-save-preset-switch'));
      await tester.scrollUntilVisible(
        saveSwitch,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(saveSwitch);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('score-preset-name')),
        'Meu Flip',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();
      final score = tester
          .element(find.byType(ScoreScreen))
          .read<ScoreProvider>();
      expect(score.detail!.session.scoringRule, ScoreRule.cards);
      expect(score.detail!.session.targetScore, 200);
      expect(score.detail!.session.cardInputMode, CardInputMode.cardsOnly);
      final saved = score.customPresets.single;
      expect(saved.slug, 'user-meu-flip');
      expect(saved.rule, ScoreRule.cards);
      expect(saved.cardInputMode, CardInputMode.cardsOnly);
      expect(saved.target, 200);

      await tester.tap(find.text('Add round'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('score-cards-a')), findsNothing);
      final preview = find.byKey(const ValueKey('score-cards-preview-a'));
      expect(preview, findsOneWidget);
      for (final token in ['3', '5', 'x2']) {
        final chip = find.byKey(ValueKey('score-card-token-a-$token'));
        await tester.ensureVisible(chip);
        await tester.pumpAndSettle();
        await tester.tap(chip);
        await tester.pumpAndSettle();
      }
      expect(
        tester
            .widget<Text>(
              find.descendant(of: preview, matching: find.byType(Text)),
            )
            .data,
        '3, 5, x2',
      );
      expect(find.text('This round: 16'), findsOneWidget);
      final backspace = find.byKey(const ValueKey('score-cards-backspace-a'));
      await tester.ensureVisible(backspace);
      await tester.pumpAndSettle();
      await tester.tap(backspace);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Text>(
              find.descendant(of: preview, matching: find.byType(Text)),
            )
            .data,
        '3, 5',
      );
      expect(find.text('This round: 8'), findsOneWidget);
      await tester.ensureVisible(find.text('Add round').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add round').last);
      await tester.pumpAndSettle();
      expect(ScoreEngine.totals(score.detail!), {'a': 8, 'b': 0});
      final stored = await ScoreRepository(
        databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
      ).getSession(score.detail!.session.id);
      expect(stored!.session.cardInputMode, CardInputMode.cardsOnly);
    });

    testWidgets('selecting a preset links the collection game and cover', (
      tester,
    ) async {
      final repo = _MemoryGameRepo();
      final catan = Game(
        id: 'g1',
        title: 'Catan',
        players: '3-4',
        time: '60m',
        category: 'Strategy',
        imagePath: 'covers/catan.png',
        catalogSlug: 'catan',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      await repo.create(catan);
      final gameProvider = GameProvider(repository: repo);
      await gameProvider.loadGames();
      await _openScoreSetup(tester, gameProvider: gameProvider);
      final personalized = find.byKey(
        const ValueKey('score-personalized-card'),
      );
      await tester.scrollUntilVisible(
        personalized,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(personalized);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      final catanCard = find.byKey(const ValueKey('score-rule-catan'));
      await tester.scrollUntilVisible(
        catanCard,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(catanCard);
      await tester.pumpAndSettle();
      // The game field now carries the linked game title.
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 1500));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Back'));
      await tester.pumpAndSettle();
      final linkedField = find.byWidgetPredicate(
        (widget) => widget is TextField && widget.controller?.text == 'Catan',
      );
      expect(linkedField, findsOneWidget);
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 1500));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();
      final score = tester
          .element(find.byType(ScoreScreen))
          .read<ScoreProvider>();
      expect(score.detail!.session.gameId, 'g1');
      expect(score.detail!.session.gameTitle, 'Catan');
    });

    testWidgets('outside-collection preset keeps catalog slug for cover', (
      tester,
    ) async {
      final repo = _MemoryGameRepo();
      final gameProvider = GameProvider(repository: repo);
      await gameProvider.loadGames();
      final score = ScoreProvider(
        repository: ScoreRepository(
          databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
        ),
      );
      // Select Catan/Preset then finish; the tracked game keeps the slug.
      await score.create(
        title: 'Catan',
        players: [
          Player(id: 'a', name: 'Ana', createdAt: DateTime(2026)),
          Player(id: 'b', name: 'Beto', createdAt: DateTime(2026)),
        ],
        mode: ScoreMode.target,
        target: 10,
        scoringRule: ScoreRule.catan,
        cardInputMode: CardInputMode.inputOnly,
      );
      await score.addRound({'a': 10, 'b': 2});
      await score.finish();
      final linked = await gameProvider.recordScorePlay(
        title: score.detail!.session.gameTitle,
        won: true,
        catalogSlug: 'catan',
      );
      expect(linked!.catalogSlug, 'catan');
      expect(linked.isOwned, isFalse);
    });

    testWidgets('cards + input shows tokens and editable text field', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final helper = DatabaseHelper.withInterface(WebDatabase());
      final score = ScoreProvider(
        repository: ScoreRepository(databaseHelper: helper),
      );
      final players = [
        Player(id: 'a', name: 'Ana', createdAt: DateTime(2026)),
        Player(id: 'b', name: 'Beto', createdAt: DateTime(2026)),
      ];
      final playerProvider = PlayerProvider(repository: _PlayerRepo(players));
      await playerProvider.loadPlayers();
      final gameProvider = GameProvider(repository: _MemoryGameRepo());
      await gameProvider.loadGames();
      await score.create(
        title: 'Flip 7',
        players: players,
        mode: ScoreMode.target,
        target: 200,
        scoringRule: ScoreRule.cards,
        cardInputMode: CardInputMode.cardsAndInput,
      );
      await tester.pumpWidget(
        wrapTestApp(
          const ScoreScreen(),
          providers: (app) => MultiProvider(
            providers: [
              ChangeNotifierProvider<PlayerProvider>.value(
                value: playerProvider,
              ),
              ChangeNotifierProvider<GameProvider>.value(value: gameProvider),
              ChangeNotifierProvider<ScoreProvider>.value(value: score),
            ],
            child: app,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add round'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('score-cards-a')), findsOneWidget);
      final token = find.byKey(const ValueKey('score-card-token-a-7'));
      await tester.ensureVisible(token);
      await tester.pumpAndSettle();
      await tester.tap(token);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('score-cards-a')))
            .controller
            ?.text,
        '7',
      );
      expect(find.text('This round: 7'), findsOneWidget);
    });

    testWidgets('customize preset keeps categories in custom step', (
      tester,
    ) async {
      await _openScoreSetup(tester);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('score-personalized-card')),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('score-personalized-card')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      final carcCard = find.byKey(const ValueKey('score-template-carcassonne'));
      await tester.scrollUntilVisible(
        carcCard,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(carcCard);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Completed cities (tiles + shields)'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Completed cities (tiles + shields)'), findsOneWidget);
      // Switching to the custom option keeps the preset items so any
      // preset can be edited/saved as a custom configuration.
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 1500));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('score-rule-custom')),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const ValueKey('score-rule-custom')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Completed cities (tiles + shields)'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Completed cities (tiles + shields)'), findsOneWidget);
    });
  });

  group('scoring preset table and migrations', () {
    test('preset game link and session card input mode round-trip', () {
      final preset = ScoringPreset.fromJson({
        'slug': 'card-game',
        'nome': {'en': 'Card Game'},
        'regra': 'cards',
        'meta': 150,
        'entrada': 'cards_input',
        'jogo_slug': 'flip-7',
        'jogo_nome': 'Flip 7',
      });
      expect(preset.gameSlug, 'flip-7');
      expect(preset.gameTitle, 'Flip 7');
      expect(preset.cardInputMode, CardInputMode.cardsAndInput);
      expect(preset.target, 150);
      final encoded = ScoringPreset.fromJson(preset.toJson());
      expect(encoded.gameSlug, 'flip-7');
      expect(encoded.cardInputMode, CardInputMode.cardsAndInput);
      expect(defaultScoringPresets.first.gameSlug, 'catan');

      final session = ScoreSession(
        id: 's1',
        gameTitle: 'Flip 7',
        scoringRule: ScoreRule.cards,
        cardInputMode: CardInputMode.cardsOnly,
        startedAt: DateTime(2026),
      );
      final restored = ScoreSession.fromMap(session.toMap());
      expect(restored.cardInputMode, CardInputMode.cardsOnly);
      final legacy = ScoreSession.fromMap({
        ...session.toMap(),
        'scoring_config': null,
      });
      expect(legacy.cardInputMode, CardInputMode.inputOnly);
    });

    test('default table and localized labels', () {
      expect(defaultScoringPresets.map((p) => p.slug), [
        'catan',
        'flip-7',
        'ticket-to-ride',
        'carcassonne',
      ]);
      final ttr = defaultScoringPresets.firstWhere(
        (p) => p.slug == 'ticket-to-ride',
      );
      expect(ttr.rule, ScoreRule.custom);
      expect(ttr.nameFor('pt'), 'Ticket to Ride');
      expect(ttr.descriptionFor('pt'), contains('rotas'));
      expect(ttr.categoriesFor('en').first.label, '1-car routes');
      final restored = ScoringPreset.fromRowMap(ttr.toRowMap());
      expect(restored.slug, ttr.slug);
      expect(restored.categories, ttr.categories);
      expect(LocalizedText.fromJson('plain').forLanguage('pt'), 'plain');
      expect(LocalizedText.fromJson({'pt-BR': 'Olá'}).forLanguage('pt'), 'Olá');
    });

    test('parsing rejects invalid payloads', () {
      expect(
        () => ScoringPreset.fromJson({'slug': 'Bad Slug', 'nome': 'X'}),
        throwsFormatException,
      );
      expect(
        () => ScoringPreset.fromJson({
          'slug': 'ok',
          'nome': 'X',
          'regra': 'unknown',
        }),
        throwsFormatException,
      );
      expect(
        () => ScoringPreset.fromJson({
          'slug': 'ok',
          'nome': '',
          'regra': 'custom',
        }),
        throwsFormatException,
      );
      expect(
        () => ScoringPreset.fromJson({
          'slug': 'ok',
          'nome': 'X',
          'regra': 'custom',
          'categorias': [
            {'id': 'a', 'pontos': 'bad'},
          ],
        }),
        throwsFormatException,
      );
      expect(
        PresetCategory.fromJson({'id': 'a', 'pontos': 1}).label
            .forLanguage('en'),
        '',
      );
    });

    test('overlay rule migrations upsert, patch, delete and round-trip', () {
      final overlay = CatalogOverlay();
      final rule = {
        'slug': 'new-game',
        'nome': {'en': 'New Game'},
        'regra': 'custom',
        'categorias': [
          {
            'id': 'vp',
            'pontos': 2,
            'rotulo': {'en': 'Victory points'},
          },
        ],
      };
      final renames = applyMigrationOps(overlay, {
        'version': 1,
        'schema': 1,
        'ops': [
          {'op': 'upsert_rule', 'rule': rule},
          {
            'op': 'patch_rule',
            'slug': 'new-game',
            'set': {'meta': 50},
          },
          {'op': 'delete_rule', 'slug': 'carcassonne'},
        ],
      }, expectedVersion: 1);
      expect(renames, isEmpty);
      expect(overlay.ruleUpserts['new-game']!['meta'], 50);
      expect(overlay.ruleDeletes, contains('carcassonne'));

      final merged = ScoringPresetService.mergePresets(
        defaultScoringPresets,
        overlay: overlay,
        userPresets: [
          ScoringPreset(
            slug: 'user-custom',
            name: const LocalizedText({'en': 'Mine'}),
            description: const LocalizedText({}),
            rule: ScoreRule.custom,
            categories: const [
              PresetCategory(
                id: 'c1',
                points: 1,
                label: LocalizedText({'en': 'Item'}),
              ),
            ],
            builtIn: false,
          ),
        ],
      );
      expect(merged.map((p) => p.slug), [
        'catan',
        'flip-7',
        'ticket-to-ride',
        'new-game',
        'user-custom',
      ]);
      expect(merged.firstWhere((p) => p.slug == 'new-game').target, 50);

      final json = overlay.toJson();
      final decoded = CatalogOverlay.fromJson(json);
      expect(decoded.ruleUpserts.keys, contains('new-game'));
      expect(decoded.ruleDeletes, contains('carcassonne'));

      expect(
        () => applyMigrationOps(CatalogOverlay(), {
          'version': 1,
          'ops': [
            {
              'op': 'upsert_rule',
              'rule': {'slug': 'Bad', 'nome': 'X'},
            },
          ],
        }, expectedVersion: 1),
        throwsFormatException,
      );
      expect(
        () => applyMigrationOps(CatalogOverlay(), {
          'version': 1,
          'ops': [
            {'op': 'patch_rule', 'slug': 'missing', 'set': {}},
          ],
        }, expectedVersion: 1),
        throwsFormatException,
      );
    });

    test(
      'service loads asset, overlay and user presets with fallback',
      () async {
        final service = ScoringPresetService(
          loader: () async =>
              '[{"slug":"hello","nome":"Hello","regra":"standard"}]',
        );
        final loaded = await service.load();
        expect(loaded.single.slug, 'hello');
        final failed = ScoringPresetService(loader: () async => 'not json');
        expect((await failed.load()).map((p) => p.slug), contains('catan'));
      },
    );

    test('repository persists and deletes user presets', () async {
      SharedPreferences.setMockInitialValues({});
      final helper = DatabaseHelper.withInterface(WebDatabase());
      final repo = ScoreRepository(databaseHelper: helper);
      final preset = ScoringPreset(
        slug: 'user-mine',
        name: const LocalizedText({'en': 'Mine'}),
        description: const LocalizedText({'en': 'Custom'}),
        rule: ScoreRule.custom,
        categories: const [
          PresetCategory(
            id: 'c1',
            points: 3,
            label: LocalizedText({'en': 'Points'}),
          ),
        ],
        builtIn: false,
      );
      await repo.saveUserPreset(preset);
      final loaded = await repo.getUserPresets();
      expect(loaded.single.slug, preset.slug);
      expect(loaded.single.categories.single.points, 3);
      final provider = ScoreProvider(repository: repo);
      await provider.loadActive();
      expect(provider.customPresets, hasLength(1));
      await provider.deleteCustomPreset('user-mine');
      expect(provider.customPresets, isEmpty);
    });

    test('web store tolerates corrupt preset rows and exports them', () async {
      SharedPreferences.setMockInitialValues({
        'game_rules_custom_data':
            '[{"slug":"bad","data":"not-json","built_in":0,"updated_at":1}]',
      });
      final db = WebDatabase();
      final rows = await db.getScoringPresets();
      expect(rows, hasLength(1));
      final helper = DatabaseHelper.withInterface(db);
      final repo = ScoreRepository(databaseHelper: helper);
      expect(await repo.getUserPresets(), isEmpty);
      await db.upsertScoringPreset({
        'slug': 'user-a',
        'data': '{"slug":"user-a","nome":"A","regra":"custom","categorias":[]}',
        'built_in': 0,
        'updated_at': 2,
      });
      await db.upsertScoringPreset({
        'slug': 'user-a',
        'data': '{"slug":"user-a","nome":"B","regra":"custom","categorias":[]}',
        'built_in': 0,
        'updated_at': 3,
      });
      expect((await repo.getUserPresets()).single.nameFor('en'), 'B');
      final exported = await db.exportAllData();
      expect(exported['game_rules_custom'], hasLength(2));
      expect(await db.deleteScoringPreset('user-a'), 1);
      expect(await db.deleteScoringPreset('user-a'), 0);
    });
  });

  group('preset icon and scalable preset list', () {
    testWidgets('saves the chosen icon with a new preset', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final score = ScoreProvider(
        repository: ScoreRepository(
          databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
        ),
      );
      await _openScoreSetup(tester, scoreProvider: score);
      final personalized = find.byKey(
        const ValueKey('score-personalized-card'),
      );
      await tester.scrollUntilVisible(
        personalized,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(personalized);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      final flipCard = find.byKey(const ValueKey('score-rule-cards'));
      await tester.scrollUntilVisible(
        flipCard,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(flipCard);
      await tester.pumpAndSettle();
      final saveSwitch = find.byKey(const ValueKey('score-save-preset-switch'));
      await tester.scrollUntilVisible(
        saveSwitch,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(saveSwitch);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('score-preset-name')),
        '',
      );
      await tester.pumpAndSettle();
      expect(find.text('Enter a name for the preset.'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('score-preset-name')),
        'Icon Preset',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('score-preset-icon')));
      await tester.pumpAndSettle();
      expect(find.text('Choose an icon'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('score-preset-icon-train')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('score-preset-icon')),
          matching: find.byIcon(Icons.train_outlined),
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();
      expect(score.customPresets.single.icon, 'train');
    });

    testWidgets('large preset library exposes search, count and scrolling', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final presets = [
        ...defaultScoringPresets,
        for (var i = 0; i < 105; i++)
          ScoringPreset(
            slug: 'user-saved-$i',
            name: LocalizedText({'en': 'Saved preset $i'}),
            description: LocalizedText({'en': 'Custom rule $i'}),
            rule: ScoreRule.custom,
            target: 20,
            icon: i.isEven ? 'dice' : 'star',
            builtIn: false,
          ),
      ];
      final score = ScoreProvider(
        repository: ScoreRepository(
          databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
        ),
      );
      await _openScoreSetup(
        tester,
        scoreProvider: score,
        presetService: ScoringPresetService(
          loader: () async =>
              jsonEncode([for (final preset in presets) preset.toJson()]),
        ),
      );
      final personalized = find.byKey(
        const ValueKey('score-personalized-card'),
      );
      await tester.scrollUntilVisible(
        personalized,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(personalized);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      final total = defaultScoringPresets.length + 105;
      expect(find.byKey(const ValueKey('score-preset-search')), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('score-preset-count')))
            .data,
        '$total of $total',
      );
      expect(find.byKey(const ValueKey('score-preset-list')), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('score-preset-search')),
        'Saved preset 100',
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('score-preset-list')),
          matching: find.text('Saved preset 100'),
        ),
        findsOneWidget,
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('score-preset-count')))
            .data,
        '1 of $total',
      );
      await tester.enterText(
        find.byKey(const ValueKey('score-preset-search')),
        'does-not-exist',
      );
      await tester.pumpAndSettle();
      expect(find.text('No presets found.'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('score-preset-search-clear')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey('score-preset-search')),
            )
            .controller
            ?.text,
        isEmpty,
      );
    });
  });

  testWidgets(
    'active match card shows target round, cover, leader and withdrawal',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final scoreRepo = ScoreRepository(
        databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
      );
      final score = ScoreProvider(repository: scoreRepo);
      final ana = Player(id: 'a', name: 'Ana', createdAt: DateTime(2026));
      final beto = Player(id: 'b', name: 'Beto', createdAt: DateTime(2026));
      await score.create(
        title: 'Catan',
        players: [ana, beto],
        mode: ScoreMode.target,
        target: 10,
        gameId: 'g1',
      );
      await score.addRound({'a': 5, 'b': 2});
      await score.withdrawPlayer('b');
      await score.loadActive();
      score.clearDetail();
      final gameRepo = _MemoryGameRepo();
      await gameRepo.create(
        Game(
          id: 'g1',
          title: 'Catan',
          imagePath: 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
          catalogSlug: 'catan',
          players: '3-4',
          time: '60m',
          category: 'Strategy',
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
        ),
      );
      final gameProvider = GameProvider(repository: gameRepo);
      await gameProvider.loadGames();
      final players = PlayerProvider(repository: _PlayerRepo([ana, beto]));
      await players.loadPlayers();
      await pumpTestApp(
        tester,
        const ScoreScreen(),
        providers: (app) => MultiProvider(
          providers: [
            ChangeNotifierProvider<PlayerProvider>.value(value: players),
            ChangeNotifierProvider<GameProvider>.value(value: gameProvider),
            ChangeNotifierProvider<ScoreProvider>.value(value: score),
          ],
          child: app,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(
          ValueKey('score-resume-card-${score.activeSessions.single.id}'),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Target 10'), findsOneWidget);
      expect(find.byIcon(Icons.workspace_premium_rounded), findsOneWidget);
      expect(find.textContaining('Withdrew'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  group('last active player end-match dialog', () {
    Future<ScoreProvider> pumpActiveMatch(
      WidgetTester tester,
      List<Player> players,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final helper = DatabaseHelper.withInterface(WebDatabase());
      final score = ScoreProvider(
        repository: ScoreRepository(databaseHelper: helper),
      );
      final playerProvider = PlayerProvider(repository: _PlayerRepo(players));
      await playerProvider.loadPlayers();
      final gameProvider = GameProvider(repository: _MemoryGameRepo());
      await gameProvider.loadGames();
      await score.create(
        title: 'Catan',
        players: players,
        mode: ScoreMode.free,
      );
      final id = score.detail!.session.id;
      await score.addRound({
        for (var i = 0; i < players.length; i++) players[i].id: 10 - i,
      });
      await score.open(id);
      await tester.pumpWidget(
        wrapTestApp(
          const ScoreScreen(),
          providers: (app) => MultiProvider(
            providers: [
              ChangeNotifierProvider<PlayerProvider>.value(
                value: playerProvider,
              ),
              ChangeNotifierProvider<GameProvider>.value(value: gameProvider),
              ChangeNotifierProvider<ScoreProvider>.value(value: score),
            ],
            child: app,
          ),
        ),
      );
      await tester.pumpAndSettle();
      return score;
    }

    testWidgets('withdrawing the other player offers record or remove', (
      tester,
    ) async {
      final players = [
        Player(id: 'a', name: 'Ana', createdAt: DateTime(2026)),
        Player(id: 'b', name: 'Beto', createdAt: DateTime(2026)),
      ];
      final score = await pumpActiveMatch(tester, players);
      await tester.tap(find.byKey(const ValueKey('score-withdraw-b')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('score-withdraw-confirm')));
      await tester.pumpAndSettle();
      expect(find.text('End match?'), findsOneWidget);
      expect(find.byKey(const ValueKey('score-end-register')), findsOneWidget);
      expect(find.byKey(const ValueKey('score-end-remove')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('score-end-register')));
      await tester.pumpAndSettle();
      expect(score.detail!.session.status, 'finished');
      expect(score.detail!.session.winnerPlayerId, 'a');
    });

    testWidgets('remove option deletes the unfinished match', (tester) async {
      final players = [
        Player(id: 'a', name: 'Ana', createdAt: DateTime(2026)),
        Player(id: 'b', name: 'Beto', createdAt: DateTime(2026)),
      ];
      final score = await pumpActiveMatch(tester, players);
      await tester.tap(find.byKey(const ValueKey('score-withdraw-b')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('score-withdraw-confirm')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('score-end-remove')));
      await tester.pumpAndSettle();
      expect(score.detail, isNull);
      expect(score.allSessions, isEmpty);
    });
  });

  group('match end dialogs with generated avatars', () {
    Future<PlayerProvider> autoAvatarPlayers() async {
      final players = PlayerProvider(repository: _PlayerRepo([]));
      await players.addPlayer('Ana');
      await players.addPlayer('Beto');
      expect(players.players, hasLength(2));
      for (final player in players.players) {
        expect(player.avatar, startsWith('data:image/png;base64,'));
      }
      return players;
    }

    testWidgets(
      'tie target dialog lays out and finishes with generated avatars',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        SharedPreferences.setMockInitialValues({});
        final helper = DatabaseHelper.withInterface(WebDatabase());
        final score = ScoreProvider(
          repository: ScoreRepository(databaseHelper: helper),
        );
        final players = await autoAvatarPlayers();
        final gameProvider = GameProvider(repository: _MemoryGameRepo());
        await gameProvider.loadGames();
        await score.create(
          title: 'Catan',
          players: players.players,
          mode: ScoreMode.target,
          target: 10,
        );
        await pumpTestApp(
          tester,
          const ScoreScreen(),
          locale: const Locale('pt'),
          providers: (app) => MultiProvider(
            providers: [
              ChangeNotifierProvider<PlayerProvider>.value(value: players),
              ChangeNotifierProvider<GameProvider>.value(value: gameProvider),
              ChangeNotifierProvider<ScoreProvider>.value(value: score),
            ],
            child: app,
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Lançar rodada'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(ValueKey('score-points-${players.players[0].id}')),
          '10',
        );
        await tester.enterText(
          find.byKey(ValueKey('score-points-${players.players[1].id}')),
          '10',
        );
        await tester.tap(find.text('Lançar rodada').last);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Empate no objetivo!'), findsOneWidget);
        expect(find.byKey(const ValueKey('score-tie-end')), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('score-tie-end')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(score.detail!.session.status, 'finished');
      },
    );

    testWidgets(
      'one-player end-match dialog records the match with generated avatars',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final helper = DatabaseHelper.withInterface(WebDatabase());
        final score = ScoreProvider(
          repository: ScoreRepository(databaseHelper: helper),
        );
        final players = await autoAvatarPlayers();
        final gameProvider = GameProvider(repository: _MemoryGameRepo());
        await gameProvider.loadGames();
        await score.create(
          title: 'Catan',
          players: players.players,
          mode: ScoreMode.free,
        );
        final id = score.detail!.session.id;
        await score.addRound({
          players.players[0].id: 10,
          players.players[1].id: 2,
        });
        await score.open(id);
        await pumpTestApp(
          tester,
          const ScoreScreen(),
          locale: const Locale('pt'),
          providers: (app) => MultiProvider(
            providers: [
              ChangeNotifierProvider<PlayerProvider>.value(value: players),
              ChangeNotifierProvider<GameProvider>.value(value: gameProvider),
              ChangeNotifierProvider<ScoreProvider>.value(value: score),
            ],
            child: app,
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(ValueKey('score-withdraw-${players.players[1].id}')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('score-withdraw-confirm')));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Encerrar partida?'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('score-end-register')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('score-end-register')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(score.detail!.session.status, 'finished');
        expect(score.detail!.session.winnerPlayerId, players.players[0].id);
      },
    );
  });
}
