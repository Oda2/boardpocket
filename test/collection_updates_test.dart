import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/settings_provider.dart';
import 'package:boardpocket/presentation/screens/collection_screen.dart';

import 'helpers/fake_repositories.dart';
import 'helpers/test_app.dart';

Game _game(
  String id,
  String title, {
  bool owned = true,
  String? owner,
  int plays = 0,
  DateTime? last,
}) => Game(
  id: id,
  title: title,
  players: '2-4',
  time: '45m',
  category: 'Family',
  minPlayers: 2,
  maxPlayers: 4,
  playTime: 45,
  complexity: 2.0,
  totalPlays: plays,
  lastPlayed: last,
  isOwned: owned,
  ownerName: owner,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

Widget _app(GameProvider provider) {
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => const CollectionScreen()),
      GoRoute(
        path: '/wishlist',
        builder: (_, _) => const Scaffold(body: Text('wishlist')),
      ),
      GoRoute(
        path: '/add-game',
        builder: (_, _) => const Scaffold(body: Text('add')),
      ),
      GoRoute(
        path: '/game-detail/:id',
        builder: (_, _) => const Scaffold(body: Text('detail')),
      ),
    ],
  );
  return MultiProvider(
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
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('filter button and play-now chip open the same unified sheet', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final repo = MockGameRepository();
    await repo.create(_game('1', 'Catan', plays: 2, last: DateTime(2026)));
    final provider = GameProvider(repository: repo);
    await provider.loadGames();
    await tester.pumpWidget(_app(provider));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('search-filter-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('play-now-minutes')), findsOneWidget);
    expect(find.byKey(const ValueKey('play-now-show')), findsOneWidget);
    expect(find.text('O que jogar agora?'), findsWidgets);
    expect(find.text('Filtros'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('table-chip-play-now')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('table-chip-play-now')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('play-now-minutes')), findsOneWidget);
    expect(find.byKey(const ValueKey('play-now-show')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('play-now-players-plus')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('play-now-show')),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('play-now-show')));
    await tester.pumpAndSettle();
    expect(provider.playerCount, 4);
  });

  testWidgets('home discovery chips align their icons', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final repo = MockGameRepository();
    await repo.create(_game('1', 'Catan'));
    final provider = GameProvider(repository: repo);
    await provider.loadGames();
    await tester.pumpWidget(_app(provider));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('table-chip-play-now')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    double iconTop(Key chip, IconData icon) {
      final iconFinder = find.descendant(
        of: find.byKey(chip),
        matching: find.byIcon(icon),
      );
      return tester.getTopLeft(iconFinder).dy;
    }

    final neverTop = iconTop(
      const ValueKey('table-chip-never'),
      Icons.inventory_2_outlined,
    );
    final dustyTop = iconTop(
      const ValueKey('table-chip-dusty'),
      Icons.nightlight_outlined,
    );
    final playTop = iconTop(
      const ValueKey('table-chip-play-now'),
      Icons.help_outline_rounded,
    );
    expect((neverTop - dustyTop).abs(), lessThan(0.5));
    expect((neverTop - playTop).abs(), lessThan(0.5));

    // Same height for the three cards and each icon centered on
    // its card, whatever the label length (one vs two lines).
    final chips = <(Key, IconData)>[
      (const ValueKey('table-chip-never'), Icons.inventory_2_outlined),
      (const ValueKey('table-chip-dusty'), Icons.nightlight_outlined),
      (const ValueKey('table-chip-play-now'), Icons.help_outline_rounded),
    ];
    final heights = chips
        .map((c) => tester.getSize(find.byKey(c.$1)).height)
        .toList();
    expect(heights[0], heights[1]);
    expect(heights[0], heights[2]);
    for (final (chip, icon) in chips) {
      final cardCenter = tester.getCenter(find.byKey(chip)).dx;
      final iconCenter = tester
          .getCenter(
            find.descendant(of: find.byKey(chip), matching: find.byIcon(icon)),
          )
          .dx;
      expect((cardCenter - iconCenter).abs(), lessThan(0.5));
    }
  });

  testWidgets(
    'outside games come after Minha coleção; friends stay in their tab',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 6000);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final repo = MockGameRepository();
      await repo.create(_game('1', 'Catan'));
      await repo.create(
        _game('2', 'Wingspan', owned: false, plays: 1, last: DateTime(2026)),
      );
      await repo.create(_game('3', 'Flip 7', owned: false, owner: 'Gabriel'));
      final provider = GameProvider(repository: repo);
      await provider.loadGames();
      await tester.pumpWidget(_app(provider));
      await tester.pumpAndSettle();

      final collectionTitle = find.text('Sua coleção').last;
      final outsideTile = find.byKey(const ValueKey('outside-game-2'));
      expect(collectionTitle, findsOneWidget);
      expect(outsideTile, findsOneWidget);
      expect(
        tester.getTopLeft(outsideTile).dy,
        greaterThan(tester.getTopLeft(collectionTitle).dy),
      );
      // A friend's game is not pushed into the main outside-collection rail.
      expect(find.byKey(const ValueKey('outside-game-3')), findsNothing);
    },
  );
}
