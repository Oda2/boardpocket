import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:boardpocket/presentation/screens/add_game_screen.dart';
import 'package:boardpocket/data/models/player.dart';
import 'package:boardpocket/data/repositories/interfaces/player_repository_interface.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/player_provider.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/repositories/interfaces/game_repository_interface.dart';
import 'package:boardpocket/core/i18n/app_localizations.dart';

class MockGameRepository implements IGameRepository {
  Game? _mockGame;

  void setMockGame(Game? game) => _mockGame = game;

  @override
  Future<Game> create(Game game) async => game;
  @override
  Future<List<Game>> getAll() async => _mockGame != null ? [_mockGame!] : [];
  @override
  Future<List<Game>> search(String query) async => [];
  @override
  Future<List<Game>> getByCategory(String category) async => [];
  @override
  Future<List<String>> getCategories() async => ['Strategy', 'Party'];
  @override
  Future<Game?> getById(String id) async => _mockGame;
  @override
  Future<void> update(Game game) async => _mockGame = game;
  @override
  Future<void> delete(String id) async => _mockGame = null;
  @override
  Future<void> recordPlay(String id, bool won, {int? durationMs}) async {}
}

class _MemoryPlayerRepo implements IPlayerRepository {
  final List<Player> items = [];
  @override
  Future<Player> create(Player player) async {
    items.add(player);
    return player;
  }

  @override
  Future<List<Player>> getAll() async => items;
  @override
  Future<void> delete(String id) async => items.removeWhere((p) => p.id == id);
}

Widget createTestWidget({
  required Widget child,
  required GameProvider gameProvider,
  PlayerProvider? playerProvider,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<GameProvider>.value(value: gameProvider),
      if (playerProvider != null)
        ChangeNotifierProvider<PlayerProvider>.value(value: playerProvider),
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

void main() {
  group('AddGameScreen - Basic Rendering', () {
    late GameProvider gameProvider;
    late MockGameRepository mockRepository;

    setUp(() {
      mockRepository = MockGameRepository();
      gameProvider = GameProvider(repository: mockRepository);
    });

    testWidgets('should render without errors', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          child: const AddGameScreen(),
          gameProvider: gameProvider,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Scaffold), findsOneWidget);
    });

    testWidgets('should have SingleChildScrollView', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          child: const AddGameScreen(),
          gameProvider: gameProvider,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SingleChildScrollView), findsOneWidget);
    });

    testWidgets('should have TextFields', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          child: const AddGameScreen(),
          gameProvider: gameProvider,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsWidgets);
    });

    testWidgets('should have ElevatedButton', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          child: const AddGameScreen(),
          gameProvider: gameProvider,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ElevatedButton), findsOneWidget);
    });

    testWidgets('should have Column', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          child: const AddGameScreen(),
          gameProvider: gameProvider,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Column), findsWidgets);
    });
  });

  group('AddGameScreen - Editing and validation', () {
    late GameProvider gameProvider;
    late MockGameRepository mockRepository;

    setUp(() {
      mockRepository = MockGameRepository();
      gameProvider = GameProvider(repository: mockRepository);
    });

    testWidgets('missing edited game shows the not-found state', (
      tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(
          child: const AddGameScreen(gameId: 'missing'),
          gameProvider: gameProvider,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Game not found'), findsOneWidget);
      expect(find.text('Go back'), findsOneWidget);
    });

    testWidgets('edits a friend game with owner suggestion and form values', (
      tester,
    ) async {
      mockRepository.setMockGame(
        Game(
          id: 'g1',
          title: 'Old Title',
          players: '2-3',
          time: '45 min',
          category: '',
          minPlayers: 2,
          maxPlayers: 3,
          playTime: 45,
          complexity: 2,
          isOwned: false,
          ownerName: 'Old Owner',
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
        ),
      );
      final playerProvider = PlayerProvider(repository: _MemoryPlayerRepo());
      await playerProvider.addPlayer('Ana');
      await tester.pumpWidget(
        createTestWidget(
          child: const AddGameScreen(gameId: 'g1'),
          gameProvider: gameProvider,
          playerProvider: playerProvider,
        ),
      );
      await tester.pumpAndSettle();
      final titleField = find.byWidgetPredicate(
        (widget) =>
            widget is TextField && widget.controller?.text == 'Old Title',
      );
      expect(titleField, findsOneWidget);
      await tester.enterText(titleField, 'New Title');
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -1400),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('owner-field')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('owner-field')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('owner-suggestion-Ana')));
      await tester.pumpAndSettle();
      final saveButton = find.byType(ElevatedButton);
      await tester.ensureVisible(saveButton);
      await tester.pumpAndSettle();
      await tester.tap(saveButton);
      await tester.pumpAndSettle();
      final updated = await gameProvider.getGameById('g1');
      expect(updated, isNotNull);
      expect(updated!.title, 'New Title');
      expect(updated.ownerName, 'Ana');
      expect(updated.isOwned, isFalse);
      expect(updated.minPlayers, 2);
      expect(updated.maxPlayers, 3);
      expect(updated.playTime, 45);
      expect(updated.complexity, 2);
    });

    testWidgets('custom category dialog cancels and submits from keyboard', (
      tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(
          child: const AddGameScreen(),
          gameProvider: gameProvider,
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
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('new-category-field')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('add-category-button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('new-category-field')),
        'Deckbuilder',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('new-category-field')), findsNothing);
      expect(find.text('Deckbuilder'), findsWidgets);
    });

    testWidgets('validation error clears when the title is edited', (
      tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(
          child: const AddGameScreen(),
          gameProvider: gameProvider,
        ),
      );
      await tester.pumpAndSettle();
      final saveButton = find.byType(ElevatedButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();
      expect(find.text('Please enter the game title'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, 'Novo');
      await tester.pumpAndSettle();
      expect(find.text('Please enter the game title'), findsNothing);
    });
  });
}
