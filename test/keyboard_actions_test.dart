import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:boardpocket/core/components/person_avatar.dart';
import 'package:boardpocket/data/database/database_helper.dart';
import 'package:boardpocket/data/database/web_database.dart';
import 'package:boardpocket/data/models/models.dart';
import 'package:boardpocket/data/repositories/mesa_repository.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/player_provider.dart';
import 'package:boardpocket/presentation/providers/settings_provider.dart';
import 'package:boardpocket/presentation/providers/wishlist_provider.dart';
import 'package:boardpocket/core/theme/app_theme.dart';
import 'package:boardpocket/presentation/screens/collection_screen.dart';
import 'package:boardpocket/presentation/screens/game_detail_screen.dart';
import 'package:boardpocket/presentation/screens/name_draw_screen.dart';
import 'package:boardpocket/presentation/screens/settings_screen.dart';
import 'package:boardpocket/presentation/widgets/game_actions_sheet.dart';
import 'package:boardpocket/presentation/widgets/game_loan_section.dart';
import 'package:boardpocket/presentation/widgets/keyboard_aware_sheet.dart';

import 'helpers/fake_repositories.dart';
import 'helpers/test_app.dart';

Game _game(
  String id,
  String title, {
  bool owned = true,
  String? owner,
  int plays = 0,
}) => Game(
  id: id,
  title: title,
  players: '2-4',
  time: '30m',
  category: 'Family',
  isOwned: owned,
  ownerName: owner,
  totalPlays: plays,
  lastPlayed: plays > 0 ? DateTime(2026, 12, 30) : null,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(
    () => SharedPreferences.setMockInitialValues({'onboarding_done_v1': true}),
  );

  testWidgets('sheet rises above keyboard, save pinned and tappable', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      wrapTestApp(
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                key: const ValueKey('open-sheet'),
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  showDragHandle: true,
                  builder: (_) => KeyboardAwareSheet(
                    title: 'Folha',
                    footer: FilledButton(
                      key: const ValueKey('sheet-save'),
                      onPressed: () {},
                      child: const Text('Salvar'),
                    ),
                    children: [
                      for (var i = 0; i < 6; i++)
                        TextField(
                          key: ValueKey('sheet-field-$i'),
                          decoration: InputDecoration(labelText: 'Campo $i'),
                        ),
                    ],
                  ),
                ),
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
        locale: const Locale('pt'),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('open-sheet')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sheet-field-5')));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 900);
    await tester.pumpAndSettle();
    final save = tester.getRect(find.byKey(const ValueKey('sheet-save')));
    expect(save.bottom, lessThanOrEqualTo(500));
    expect(save.height, greaterThanOrEqualTo(40));
    final field = tester.getRect(find.byKey(const ValueKey('sheet-field-5')));
    expect(field.bottom, lessThanOrEqualTo(500));
  });

  testWidgets('borrower search filters, free name kept', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final repo = MesaRepository(
      db: DatabaseHelper.withInterface(WebDatabase()),
    );
    final gameRepo = MockGameRepository();
    await gameRepo.create(_game('g1', 'Azul'));
    final playerRepo = MockPlayerRepository();
    for (var i = 0; i < 12; i++) {
      await playerRepo.create(
        Player(id: 'p$i', name: 'Pessoa $i', createdAt: DateTime(2027)),
      );
    }
    await playerRepo.create(
      Player(id: 'ana', name: 'Ana', createdAt: DateTime(2027)),
    );
    final gameProvider = GameProvider(repository: gameRepo);
    final playerProvider = PlayerProvider(repository: playerRepo);
    await playerProvider.loadPlayers();
    await tester.pumpWidget(
      wrapTestApp(
        Scaffold(
          body: SingleChildScrollView(
            child: GameLoanSection(game: _game('g1', 'Azul'), repository: repo),
          ),
        ),
        locale: const Locale('pt'),
        providers: (app) => MultiProvider(
          providers: [
            ChangeNotifierProvider<GameProvider>.value(value: gameProvider),
            ChangeNotifierProvider<PlayerProvider>.value(value: playerProvider),
          ],
          child: app,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('loan-lend')));
    await tester.pumpAndSettle();
    expect(find.byType(ChoiceChip), findsNothing);
    await tester.tap(find.byKey(const ValueKey('loan-borrower-field')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('loan-borrower-search')),
      'An',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('loan-borrower-ana')), findsOneWidget);
    expect(find.byKey(const ValueKey('loan-borrower-p0')), findsNothing);
    await tester.enterText(
      find.byKey(const ValueKey('loan-borrower-search')),
      'Vizinho',
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('nome digitado'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('loan-borrower-free')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('loan-save')));
    await tester.pumpAndSettle();
    expect((await repo.activeLoans()).single.borrowerName, 'Vizinho');
    expect((await repo.activeLoans()).single.borrowerPlayerId, isNull);
  });

  testWidgets('collection: wishlist chip last, no redundant filter level, '
      'long-press options, compact recent rail', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final repo = MockGameRepository();
    await repo.create(_game('g1', 'Catan', plays: 3));
    await repo.recordPlay('g1', true);
    await repo.create(_game('g2', 'Flip 7', owned: false, owner: 'Gabriel'));
    await repo.create(_game('g3', 'Azul', owned: false, owner: 'Cecilia'));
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
    expect(provider.recentByDay, isNotEmpty);

    final formerX = tester
        .getCenter(find.byKey(const ValueKey('category-chip-former')))
        .dx;
    final wishlistX = tester
        .getCenter(find.byKey(const ValueKey('category-chip-wishlist')))
        .dx;
    expect(wishlistX, greaterThan(formerX));

    await tester.scrollUntilVisible(
      find.text('Jogados recentemente'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('recent-rail')), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const ValueKey('recent-rail'))).height,
      lessThanOrEqualTo(170),
    );

    await tester.longPress(find.byKey(const ValueKey('recent-tile-g1')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('collection-action-start')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('collection-action-edit')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('loan-lend')), findsOneWidget);
    expect(find.byKey(const ValueKey('former-register')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('collection-action-delete')),
      findsOneWidget,
    );
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    provider.setCategory(GameProvider.friendsCategory);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('active-filter-category')), findsNothing);
    expect(find.byKey(const ValueKey('active-filter-bar')), findsNothing);
    provider.setFriendOwner('Gabriel');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('active-filter-owner')), findsNothing);
    expect(find.byKey(const ValueKey('active-filter-bar')), findsNothing);
    expect(find.text('Flip 7'), findsWidgets);
  });

  testWidgets('settings profile follows owner person avatar', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final playerRepo = MockPlayerRepository();
    await playerRepo.create(
      Player(
        id: 'me',
        name: 'Renato',
        avatar: '🎲',
        isOwner: true,
        createdAt: DateTime(2027),
      ),
    );
    final playerProvider = PlayerProvider(repository: playerRepo);
    await playerProvider.loadPlayers();
    await pumpTestApp(
      tester,
      const SettingsScreen(),
      locale: const Locale('pt'),
      providers: (app) => MultiProvider(
        providers: [
          ChangeNotifierProvider<SettingsProvider>(
            create: (_) =>
                SettingsProvider(repository: MockSettingsRepository()),
          ),
          ChangeNotifierProvider<PlayerProvider>.value(value: playerProvider),
          ChangeNotifierProvider<GameProvider>(
            create: (_) => GameProvider(repository: MockGameRepository()),
          ),
        ],
        child: app,
      ),
    );
    await tester.pumpAndSettle();
    final avatar = tester.widget<PersonAvatar>(
      find.byKey(const ValueKey('settings-profile-avatar')),
    );
    expect(avatar.name, 'Renato');
    expect(avatar.avatar, '🎲');
  });

  testWidgets('name draw shows person avatars in list and result', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final playerRepo = MockPlayerRepository();
    await playerRepo.create(
      Player(id: 'ana', name: 'Ana', avatar: '🦊', createdAt: DateTime(2027)),
    );
    final playerProvider = PlayerProvider(repository: playerRepo);
    await playerProvider.loadPlayers();
    await tester.pumpWidget(
      wrapTestApp(
        const NameDrawScreen(),
        locale: const Locale('pt'),
        providers: (app) => ChangeNotifierProvider<PlayerProvider>.value(
          value: playerProvider,
          child: app,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('name-draw-avatar-ana')), findsOneWidget);
    await tester.tap(find.text('SORTEAR VENCEDOR'));
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('name-draw-winner-avatar')),
      findsOneWidget,
    );
    expect(find.text('Ana'), findsWidgets);
  });

  testWidgets('actions sheet returns value, destructive styled', (
    tester,
  ) async {
    String? picked;
    await tester.pumpWidget(
      wrapTestApp(
        Builder(
          builder: (context) => Scaffold(
            body: FilledButton(
              key: const ValueKey('open-actions'),
              onPressed: () async {
                picked = await showGameActionsSheet(
                  context,
                  title: 'Opções',
                  options: const [
                    GameActionOption(
                      value: 'edit',
                      key: ValueKey('act-edit'),
                      icon: Icons.edit_outlined,
                      label: 'Editar',
                    ),
                    GameActionOption(
                      value: 'delete',
                      key: ValueKey('act-delete'),
                      icon: Icons.delete_outline,
                      label: 'Remover',
                      destructive: true,
                    ),
                  ],
                );
              },
              child: const Text('Abrir'),
            ),
          ),
        ),
        locale: const Locale('pt'),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('open-actions')));
    await tester.pumpAndSettle();
    expect(find.text('Opções'), findsOneWidget);
    await tester.tap(find.text('Remover'));
    await tester.pumpAndSettle();
    expect(picked, 'delete');
  });

  testWidgets('collection long-press dispatches wishlist, lend, exit, delete', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final repo = MockGameRepository();
    await repo.create(_game('g1', 'Catan'));
    final provider = GameProvider(repository: repo);
    await provider.loadGames();
    final wishlist = WishlistProvider(repository: MockWishlistRepository());
    await wishlist.loadItems();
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
          ChangeNotifierProvider<WishlistProvider>.value(value: wishlist),
        ],
        child: app,
      ),
    );
    await tester.pumpAndSettle();

    Future<void> longPressGame() async {
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('collection-tile-g1')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.longPress(find.byKey(const ValueKey('collection-tile-g1')));
      await tester.pumpAndSettle();
    }

    // Wishlist adds through the sheet.
    await longPressGame();
    await tester.tap(find.byKey(const ValueKey('game-wishlist-action')));
    await tester.pumpAndSettle();
    expect(wishlist.findByTitle('Catan'), isNotNull);

    // Lend opens the keyboard-aware sheet; cancel closes it.
    await longPressGame();
    await tester.tap(find.byKey(const ValueKey('loan-lend')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('loan-borrower-field')), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    // Register exit opens its sheet; cancel closes it.
    await longPressGame();
    await tester.tap(find.byKey(const ValueKey('former-register')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('former-save')), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    // Delete asks first; cancelling keeps the game.
    await longPressGame();
    await tester.tap(find.byKey(const ValueKey('collection-action-delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar').last);
    await tester.pumpAndSettle();
    expect(provider.games.single.title, 'Catan');
  });

  testWidgets('borrower select, clear, reselect saves player id', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final repo = MesaRepository(
      db: DatabaseHelper.withInterface(WebDatabase()),
    );
    final gameRepo = MockGameRepository();
    await gameRepo.create(_game('g1', 'Azul'));
    final playerRepo = MockPlayerRepository();
    await playerRepo.create(
      Player(id: 'ana', name: 'Ana', avatar: '🎲', createdAt: DateTime(2027)),
    );
    final gameProvider = GameProvider(repository: gameRepo);
    final playerProvider = PlayerProvider(repository: playerRepo);
    await playerProvider.loadPlayers();
    expect(playerProvider.owner, isNull);
    await tester.pumpWidget(
      wrapTestApp(
        Scaffold(
          body: SingleChildScrollView(
            child: GameLoanSection(game: _game('g1', 'Azul'), repository: repo),
          ),
        ),
        locale: const Locale('pt'),
        providers: (app) => MultiProvider(
          providers: [
            ChangeNotifierProvider<GameProvider>.value(value: gameProvider),
            ChangeNotifierProvider<PlayerProvider>.value(value: playerProvider),
          ],
          child: app,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('loan-lend')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('loan-borrower-field')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('loan-borrower-search')),
      'An',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('loan-borrower-ana')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('loan-borrower-selected')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('loan-borrower-clear')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('loan-borrower-selected')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('loan-borrower-field')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('loan-borrower-search')),
      'Ana',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('loan-borrower-ana')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('loan-save')));
    await tester.pumpAndSettle();
    expect((await repo.activeLoans()).single.borrowerPlayerId, 'ana');
  });

  testWidgets('keyboard sheet without footer renders children', (tester) async {
    await tester.pumpWidget(
      wrapTestApp(
        const Scaffold(
          body: KeyboardAwareSheet(children: [Text('conteúdo'), TextField()]),
        ),
        locale: const Locale('pt'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('conteúdo'), findsOneWidget);
  });

  testWidgets('collection long-press start and edit navigate', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final repo = MockGameRepository();
    await repo.create(_game('g1', 'Catan'));
    final provider = GameProvider(repository: repo);
    await provider.loadGames();
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const CollectionScreen()),
        GoRoute(
          path: '/score',
          builder: (_, state) => Scaffold(
            body: Text('score-${state.uri.queryParameters['gameId']}'),
          ),
        ),
        GoRoute(
          path: '/edit-game/:id',
          builder: (_, state) =>
              Scaffold(body: Text('edit-${state.pathParameters['id']}')),
        ),
      ],
    );
    await tester.pumpWidget(
      MultiProvider(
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
        child: MaterialApp.router(
          locale: const Locale('pt'),
          supportedLocales: testSupportedLocales,
          localizationsDelegates: testLocalizationsDelegates,
          theme: AppTheme.lightTheme,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> longPressGame() async {
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('collection-tile-g1')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.longPress(find.byKey(const ValueKey('collection-tile-g1')));
      await tester.pumpAndSettle();
    }

    await longPressGame();
    await tester.tap(find.byKey(const ValueKey('collection-action-start')));
    await tester.pumpAndSettle();
    expect(find.text('score-g1'), findsOneWidget);
    router.go('/');
    await tester.pumpAndSettle();
    await longPressGame();
    await tester.tap(find.byKey(const ValueKey('collection-action-edit')));
    await tester.pumpAndSettle();
    expect(find.text('edit-g1'), findsOneWidget);
  });

  testWidgets('detail overflow dispatches lend and exit sheets', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final repo = MockGameRepository();
    await repo.create(_game('g1', 'Catan'));
    final provider = GameProvider(repository: repo);
    await provider.loadGames();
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
    // Overview is clean: actions only inside the overflow sheet.
    expect(find.byKey(const ValueKey('loan-lend')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('game-detail-actions')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('loan-lend')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('loan-borrower-field')), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('game-detail-actions')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('former-register')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('former-save')), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
  });

  testWidgets('settings profile falls back without owner person', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await pumpTestApp(
      tester,
      const SettingsScreen(),
      locale: const Locale('pt'),
      providers: (app) => MultiProvider(
        providers: [
          ChangeNotifierProvider<SettingsProvider>(
            create: (_) =>
                SettingsProvider(repository: MockSettingsRepository()),
          ),
          ChangeNotifierProvider<PlayerProvider>(
            create: (_) => PlayerProvider(repository: MockPlayerRepository()),
          ),
          ChangeNotifierProvider<GameProvider>(
            create: (_) => GameProvider(repository: MockGameRepository()),
          ),
        ],
        child: app,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('settings-profile-avatar')), findsNothing);
  });

  testWidgets('collection long-press return loan and back from former', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final mesa = MesaRepository(
      db: DatabaseHelper.withInterface(WebDatabase()),
    );
    await mesa.addLoan(
      GameLoan(
        id: 'loan-kb-1',
        gameId: 'g1',
        borrowerName: 'Ana',
        loanedAt: DateTime(2027),
        createdAt: DateTime(2027),
      ),
    );
    await mesa.addExit(
      GameExit(
        id: 'exit-kb-1',
        gameId: 'g2',
        kind: 'sold',
        exitedAt: DateTime(2027),
        createdAt: DateTime(2027),
      ),
    );
    final repo = MockGameRepository();
    await repo.create(_game('g1', 'Catan'));
    await repo.create(
      _game('g2', 'Azul', owned: false).copyWith(isFormer: true),
    );
    final provider = GameProvider(repository: repo, mesaRepository: mesa);
    await provider.loadGames();
    expect(provider.isLoaned('g1'), isTrue);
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

    Future<void> longPressTile(String id) async {
      await tester.scrollUntilVisible(
        find.byKey(ValueKey('collection-tile-$id')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.longPress(find.byKey(ValueKey('collection-tile-$id')));
      await tester.pumpAndSettle();
    }

    await longPressTile('g1');
    expect(find.byKey(const ValueKey('loan-return')), findsOneWidget);
    expect(find.byKey(const ValueKey('loan-lend')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('loan-return')));
    await tester.pumpAndSettle();
    expect((await mesa.loans(gameId: 'g1')).single.isActive, isFalse);

    provider.setCategory(GameProvider.formerCategory);
    await tester.pumpAndSettle();
    await longPressTile('g2');
    expect(find.byKey(const ValueKey('former-back')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('former-back')));
    await tester.pumpAndSettle();
    expect((await mesa.exits(gameId: 'g2')).single.isActive, isFalse);
    expect(provider.games.firstWhere((g) => g.id == 'g2').isFormer, isFalse);
  });
}
