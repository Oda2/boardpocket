import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:boardpocket/presentation/screens/game_detail_screen.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/repositories/interfaces/game_repository_interface.dart';
import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/data/models/wishlist_item.dart';
import 'package:boardpocket/data/repositories/interfaces/wishlist_repository_interface.dart';
import 'package:boardpocket/presentation/providers/wishlist_provider.dart';
import 'package:boardpocket/presentation/providers/session_timer_provider.dart';

class MockGameRepository implements IGameRepository {
  Game? _mockGame;

  void setMockGame(Game? game) {
    _mockGame = game;
  }

  @override
  Future<Game> create(Game game) async => game;

  @override
  Future<List<Game>> getAll() async => _mockGame != null ? [_mockGame!] : [];

  @override
  Future<List<Game>> search(String query) async => [];

  @override
  Future<List<Game>> getByCategory(String category) async => [];

  @override
  Future<List<String>> getCategories() async => [];

  @override
  Future<Game?> getById(String id) async => _mockGame;

  @override
  Future<void> update(Game game) async {
    _mockGame = game;
  }

  @override
  Future<void> delete(String id) async {
    _mockGame = null;
  }

  @override
  Future<void> recordPlay(String id, bool won, {int? durationMs}) async {
    if (_mockGame != null) {
      _mockGame = won ? _mockGame!.recordWin() : _mockGame!.recordLoss();
    }
  }
}

/// The detail screen loads the wishlist so the "add to wishlist" button can
/// tell whether this game is already there.
class MockWishlistRepository implements IWishlistRepository {
  final List<WishlistItem> stored = [];

  @override
  Future<WishlistItem> create(WishlistItem item) async {
    stored.add(item);
    return item;
  }

  @override
  Future<void> delete(String id) async => stored.removeWhere((i) => i.id == id);

  @override
  Future<List<WishlistItem>> getAll() async => List.of(stored);

  @override
  Future<WishlistItem?> getById(String id) async {
    for (final item in stored) {
      if (item.id == id) return item;
    }
    return null;
  }

  @override
  Future<void> update(WishlistItem item) async {}
}

Widget createTestWidget({
  required Widget child,
  required GameProvider gameProvider,
  WishlistProvider? wishlistProvider,
  SessionTimerProvider? sessionTimerProvider,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<GameProvider>.value(value: gameProvider),
      ChangeNotifierProvider<SessionTimerProvider>.value(
        value: sessionTimerProvider ?? SessionTimerProvider(),
      ),
      ChangeNotifierProvider<WishlistProvider>.value(
        value:
            wishlistProvider ??
            WishlistProvider(repository: MockWishlistRepository()),
      ),
    ],
    child: MaterialApp(
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en')],
      home: child,
    ),
  );
}

Game createTestGame({
  String id = 'game-1',
  String title = 'Catan',
  String players = '3-4',
  String time = '60 min',
  String category = 'Strategy',
  String? imagePath,
  int totalPlays = 10,
  int wins = 6,
  int losses = 4,
  DateTime? lastPlayed,
}) {
  return Game(
    id: id,
    title: title,
    players: players,
    time: time,
    category: category,
    imagePath: imagePath,
    totalPlays: totalPlays,
    wins: wins,
    losses: losses,
    lastPlayed: lastPlayed ?? DateTime.now().subtract(const Duration(days: 2)),
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );
}

void main() {
  group('GameDetailScreen - Game Display', () {
    late GameProvider gameProvider;
    late MockGameRepository mockRepository;

    setUp(() async {
      mockRepository = MockGameRepository();
      mockRepository.setMockGame(
        createTestGame(
          title: 'Catan',
          category: 'Strategy',
          players: '3-4',
          time: '60 min',
          totalPlays: 10,
          wins: 6,
          losses: 4,
        ),
      );
      gameProvider = GameProvider(repository: mockRepository);
      await gameProvider.loadGames();
    });

    testWidgets('should display game title', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          child: const GameDetailScreen(gameId: 'game-1'),
          gameProvider: gameProvider,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Catan'), findsOneWidget);
    });

    testWidgets('should display game category', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          child: const GameDetailScreen(gameId: 'game-1'),
          gameProvider: gameProvider,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('STRATEGY'), findsOneWidget);
    });

    testWidgets('should display total plays', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          child: const GameDetailScreen(gameId: 'game-1'),
          gameProvider: gameProvider,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('10'), findsWidgets);
    });
  });

  group('GameDetailScreen - Buttons', () {
    late GameProvider gameProvider;
    late MockGameRepository mockRepository;

    setUp(() async {
      mockRepository = MockGameRepository();
      mockRepository.setMockGame(
        createTestGame(
          id: 'game-1',
          title: 'Catan',
          totalPlays: 10,
          wins: 6,
          losses: 4,
        ),
      );
      gameProvider = GameProvider(repository: mockRepository);
      await gameProvider.loadGames();
    });

    testWidgets('should have edit button', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          child: const GameDetailScreen(gameId: 'game-1'),
          gameProvider: gameProvider,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.edit), findsOneWidget);
    });

    testWidgets('should have delete button', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          child: const GameDetailScreen(gameId: 'game-1'),
          gameProvider: gameProvider,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.delete), findsOneWidget);
    });

    testWidgets('should have back button', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          child: const GameDetailScreen(gameId: 'game-1'),
          gameProvider: gameProvider,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.arrow_back_ios_new), findsOneWidget);
    });

    testWidgets('should show the general analysis card on Plays tab', (
      tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(
          child: const GameDetailScreen(gameId: 'game-1'),
          gameProvider: gameProvider,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Plays'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('game-analysis-card')), findsOneWidget);
      expect(find.text('General analysis'), findsOneWidget);
      expect(find.byIcon(Icons.insights_outlined), findsOneWidget);
    });

    testWidgets('no longer shows manual Won/Lost buttons or timer', (
      tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(
          child: const GameDetailScreen(gameId: 'game-1'),
          gameProvider: gameProvider,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Plays'));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.sentiment_dissatisfied), findsNothing);
      expect(find.text('Won'), findsNothing);
      expect(find.text('Lost'), findsNothing);
      expect(find.text('Session timer'), findsNothing);
    });
  });

  group('GameDetailScreen - Delete Dialog', () {
    late GameProvider gameProvider;
    late MockGameRepository mockRepository;

    setUp(() async {
      mockRepository = MockGameRepository();
      mockRepository.setMockGame(createTestGame(id: 'game-1', title: 'Catan'));
      gameProvider = GameProvider(repository: mockRepository);
      await gameProvider.loadGames();
    });

    testWidgets('should open delete dialog when delete button tapped', (
      tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(
          child: const GameDetailScreen(gameId: 'game-1'),
          gameProvider: gameProvider,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.delete));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
    });
  });

  group('GameDetailScreen - Layout', () {
    late GameProvider gameProvider;
    late MockGameRepository mockRepository;

    setUp(() async {
      mockRepository = MockGameRepository();
      mockRepository.setMockGame(createTestGame(id: 'game-1', title: 'Catan'));
      gameProvider = GameProvider(repository: mockRepository);
      await gameProvider.loadGames();
    });

    testWidgets('should have SliverAppBar', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          child: const GameDetailScreen(gameId: 'game-1'),
          gameProvider: gameProvider,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SliverAppBar), findsOneWidget);
    });

    testWidgets('should have FlexibleSpaceBar', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          child: const GameDetailScreen(gameId: 'game-1'),
          gameProvider: gameProvider,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(FlexibleSpaceBar), findsOneWidget);
    });

    testWidgets('should have NestedScrollView with tabs', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          child: const GameDetailScreen(gameId: 'game-1'),
          gameProvider: gameProvider,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(NestedScrollView), findsOneWidget);
    });

    testWidgets('should have Scaffold', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          child: const GameDetailScreen(gameId: 'game-1'),
          gameProvider: gameProvider,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(Scaffold), findsOneWidget);
    });
  });

  group('GameDetailScreen - Timer and Group Icons', () {
    late GameProvider gameProvider;
    late MockGameRepository mockRepository;

    setUp(() async {
      mockRepository = MockGameRepository();
      mockRepository.setMockGame(
        createTestGame(
          id: 'game-1',
          title: 'Catan',
          players: '3-4',
          time: '60 min',
        ),
      );
      gameProvider = GameProvider(repository: mockRepository);
      await gameProvider.loadGames();
    });

    testWidgets('should have timer icon', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          child: const GameDetailScreen(gameId: 'game-1'),
          gameProvider: gameProvider,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.timer), findsOneWidget);
    });

    testWidgets('should have group icon', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          child: const GameDetailScreen(gameId: 'game-1'),
          gameProvider: gameProvider,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.group), findsOneWidget);
    });
  });

  group('GameDetailScreen - Outside collection games', () {
    late GameProvider gameProvider;
    late MockGameRepository mockRepository;

    setUp(() async {
      mockRepository = MockGameRepository();
      mockRepository.setMockGame(
        createTestGame(
          id: 'game-1',
          title: 'Wingspan',
          category: '',
        ).copyWith(isOwned: false),
      );
      gameProvider = GameProvider(repository: mockRepository);
      await gameProvider.loadGames();
    });

    testWidgets('shows outside badge and adds the game to the collection', (
      tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(
          child: const GameDetailScreen(gameId: 'game-1'),
          gameProvider: gameProvider,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Outside collection'), findsOneWidget);
      expect(find.text('Add to collection'), findsOneWidget);
      expect(gameProvider.games, isEmpty);

      await tester.tap(find.text('Add to collection'));
      await tester.pumpAndSettle();

      expect(gameProvider.games.single.isOwned, isTrue);
      expect(find.text('Add to collection'), findsNothing);
      expect(find.text('Outside collection'), findsNothing);
      expect(find.textContaining('added to your collection'), findsOneWidget);
    });
  });
}
