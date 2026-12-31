import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:boardpocket/presentation/screens/collection_screen.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/repositories/interfaces/game_repository_interface.dart';
import 'package:boardpocket/core/i18n/app_localizations.dart';

class MockGameRepository implements IGameRepository {
  MockGameRepository([this.games = const []]);
  final List<Game> games;

  @override
  Future<Game> create(Game game) async => game;
  @override
  Future<List<Game>> getAll() async => games;
  @override
  Future<List<Game>> search(String query) async => [];
  @override
  Future<List<Game>> getByCategory(String category) async => [];
  @override
  Future<List<String>> getCategories() async =>
      games.map((g) => g.category).toSet().toList();
  @override
  Future<Game?> getById(String id) async => null;
  @override
  Future<void> update(Game game) async {}
  @override
  Future<void> delete(String id) async {}
  @override
  Future<void> recordPlay(String id, bool won, {int? durationMs}) async {}
}

Widget createTestWidget({required GameProvider gameProvider}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<GameProvider>.value(value: gameProvider),
    ],
    child: MaterialApp(
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en')],
      home: const CollectionScreen(),
    ),
  );
}

void main() {
  group('CollectionScreen - Basic Rendering', () {
    late GameProvider gameProvider;
    late MockGameRepository mockRepository;

    setUp(() {
      mockRepository = MockGameRepository();
      gameProvider = GameProvider(repository: mockRepository);
    });

    testWidgets('should render without errors', (tester) async {
      await tester.pumpWidget(createTestWidget(gameProvider: gameProvider));
      await tester.pumpAndSettle();
      expect(find.byType(Scaffold), findsOneWidget);
    });

    testWidgets('should have SafeArea', (tester) async {
      await tester.pumpWidget(createTestWidget(gameProvider: gameProvider));
      await tester.pumpAndSettle();
      expect(find.byType(SafeArea), findsWidgets);
    });

    testWidgets('should have Stack', (tester) async {
      await tester.pumpWidget(createTestWidget(gameProvider: gameProvider));
      await tester.pumpAndSettle();
      expect(find.byType(Stack), findsWidgets);
    });

    testWidgets('should have Column', (tester) async {
      await tester.pumpWidget(createTestWidget(gameProvider: gameProvider));
      await tester.pumpAndSettle();
      expect(find.byType(Column), findsWidgets);
    });

    testWidgets('should have TextField', (tester) async {
      await tester.pumpWidget(createTestWidget(gameProvider: gameProvider));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsWidgets);
    });

    testWidgets(
      'shows no-results state (not empty collection) on search miss',
      (tester) async {
        final game = Game(
          id: '1',
          title: 'Catan',
          players: '3-4',
          time: '60 min',
          category: 'Strategy',
          totalPlays: 8,
          wins: 3,
          losses: 5,
          winRate: 37.5, // model stores 0-100, not a fraction
          lastPlayed: DateTime(2026, 12, 14),
          createdAt: DateTime(2026, 1, 1),
          updatedAt: DateTime(2026, 1, 1),
        );
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(tester.view.reset);
        final provider = GameProvider(repository: MockGameRepository([game]));
        await tester.pumpWidget(createTestWidget(gameProvider: provider));
        await tester.pumpAndSettle();

        // Header counter + hero on top; recently played sits below
        // the fold since the hero opened the screen (mockup).
        expect(find.text('1 game on the shelf'), findsOneWidget);
        expect(find.text('How about a match of'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Recently played'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.text('Recently played'), findsOneWidget);
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('collection-tile-1')),
          findsOneWidget,
        );

        await tester.drag(find.byType(CustomScrollView), const Offset(0, 2000));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'zzz-no-match');
        await tester.pumpAndSettle();

        expect(find.text('No games match'), findsOneWidget);
        expect(find.text('No games yet'), findsNothing);

        await tester.tap(find.text('Clear filters'));
        await tester.pumpAndSettle();

        expect(find.text('No games match'), findsNothing);
        expect(find.text('Catan'), findsWidgets);
      },
    );
  });
}
