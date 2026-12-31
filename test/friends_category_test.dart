import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/screens/collection_screen.dart';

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

  test('owner filter narrows friends games, shelf untouched', () async {
    final repo = MockGameRepository();
    await repo.create(_game('g1', 'Catan'));
    await repo.create(_game('g2', 'Flip 7', owned: false, owner: 'Gabriel'));
    await repo.create(_game('g3', 'Azul', owned: false, owner: 'Cecilia'));
    await repo.create(_game('g4', 'Wingspan', owned: false));
    final provider = GameProvider(repository: repo);
    await provider.loadGames();

    expect(provider.games.length, 1); // shelf count: owned only
    expect(provider.friendOwners, ['Cecilia', 'Gabriel']);

    provider.setCategory(GameProvider.friendsCategory);
    expect(provider.filteredGames.length, 3);
    provider.setFriendOwner('Gabriel');
    expect(provider.filteredGames.map((g) => g.title), ['Flip 7']);
    expect(provider.hasActiveFilter, isTrue);

    // Leaving the category clears the owner filter.
    provider.setCategory(GameProvider.allCategories);
    expect(provider.friendOwner, isNull);
    expect(provider.filteredGames.map((g) => g.title), ['Catan']);
  });

  testWidgets('visible De amigos chip, owner and played badges', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final repo = MockGameRepository();
    await repo.create(_game('g1', 'Catan'));
    await repo.create(
      _game('g2', 'Flip 7', owned: false, owner: 'Gabriel', plays: 2),
    );
    await repo.create(_game('g3', 'Azul', owned: false, owner: 'Cecilia'));
    final provider = GameProvider(repository: repo);
    await provider.loadGames();

    await pumpTestApp(
      tester,
      const CollectionScreen(),
      locale: const Locale('pt'),
      providers: (app) => ChangeNotifierProvider<GameProvider>.value(
        value: provider,
        child: app,
      ),
    );
    await tester.pumpAndSettle();

    // Category is visible without opening the filter sheet.
    expect(find.byKey(const ValueKey('category-chip-friends')), findsOneWidget);
    expect(find.text('De amigos (2)'), findsOneWidget);

    await tester.ensureVisible(
      find.byKey(const ValueKey('category-chip-friends')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('category-chip-friends')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('friends-owner-Gabriel')), findsOneWidget);
    expect(find.text('Do Gabriel'), findsWidgets);
    expect(find.textContaining('Já joguei'), findsWidgets);
    expect(find.text('Nunca joguei'), findsWidgets);
    // Shelf count still counts only owned games.
    expect(find.textContaining('1 jogo na estante'), findsOneWidget);

    await tester.ensureVisible(
      find.byKey(const ValueKey('friends-owner-Gabriel')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('friends-owner-Gabriel')));
    await tester.pumpAndSettle();
    expect(find.text('Flip 7'), findsWidgets);
    expect(find.text('Azul'), findsNothing);
  });
}
