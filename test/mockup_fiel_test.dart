import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/models/wishlist_item.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/settings_provider.dart';
import 'package:boardpocket/presentation/providers/wishlist_provider.dart';
import 'package:boardpocket/presentation/screens/collection_screen.dart';
import 'package:boardpocket/presentation/screens/wishlist_screen.dart';

import 'helpers/fake_repositories.dart';
import 'helpers/test_app.dart';

Game _game(
  String id,
  String title, {
  int plays = 0,
  DateTime? last,
  int min = 2,
  int max = 4,
  int minutes = 45,
  double complexity = 2.0,
}) => Game(
  id: id,
  title: title,
  players: '$min-$max',
  time: '${minutes}m',
  category: 'Family',
  minPlayers: min,
  maxPlayers: max,
  playTime: minutes,
  complexity: complexity,
  totalPlays: plays,
  lastPlayed: last,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

Widget _app(Widget home, List<ChangeNotifierProvider> providers) =>
    MultiProvider(
      providers: providers,
      child: MaterialApp(
        locale: const Locale('pt'),
        supportedLocales: testSupportedLocales,
        localizationsDelegates: testLocalizationsDelegates,
        home: home,
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('mockup i18n keys exist in en/pt/es', () {
    for (final locale in ['en', 'pt', 'es']) {
      final l10n = AppLocalizations(Locale(locale));
      expect(l10n.greetingEvening, isNotEmpty);
      expect(l10n.yourCollection, isNotEmpty);
      expect(l10n.gamesOnShelf(128), contains('128'));
      expect(l10n.gamesOnShelf(1), contains('1'));
      expect(l10n.neverPlayedLabel, isNotEmpty);
      expect(l10n.dustyLabel, contains('3+'));
      expect(l10n.playNowTip(3, 60, 18), contains('18'));
      expect(l10n.showGames, isNotEmpty);
      expect(l10n.wishlistSaved(7), contains('7'));
      expect(l10n.wishlistTotal, isNotEmpty);
      expect(l10n.wishlistTotalIn(7), contains('7'));
    }
    expect(AppLocalizations(const Locale('pt')).greetingEvening, 'Boa noite,');
  });

  testWidgets('collection matches mockup: greeting, hero, badges, grid', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final repo = MockGameRepository();
    await repo.create(_game('1', 'Wingspan'));
    await repo.create(_game('2', 'Azul'));
    await repo.create(_game('3', 'Catan', plays: 2, last: DateTime(2025, 1)));
    final provider = GameProvider(repository: repo);
    await provider.loadGames();
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const CollectionScreen()),
        GoRoute(
          path: '/score',
          builder: (_, _) => const Scaffold(body: Text('score-page')),
        ),
        GoRoute(
          path: '/wishlist',
          builder: (_, _) => const Scaffold(body: Text('wishlist-page')),
        ),
        GoRoute(
          path: '/add-game',
          builder: (_, _) => const Scaffold(body: Text('add-page')),
        ),
        GoRoute(
          path: '/game-detail/:id',
          builder: (_, _) => const Scaffold(body: Text('detail-page')),
        ),
      ],
    );
    await tester.pumpWidget(
      MultiProvider(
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
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sua coleção'), findsWidgets);
    expect(find.text('3 jogos na estante'), findsOneWidget);
    expect(find.text('Na mesa hoje'), findsOneWidget);
    expect(find.text('Ver tudo'), findsWidgets);
    expect(find.byKey(const ValueKey('table-today-hero')), findsOneWidget);
    expect(find.text('Jogar agora'), findsOneWidget);
    expect(find.text('Nunca jogados'), findsOneWidget);
    expect(find.textContaining('Empoeirados'), findsOneWidget);
    // Badge counts: 2 never played, 1 dusty.
    expect(find.text('2'), findsWidgets);
    expect(find.text('1'), findsWidgets);

    // Play-now sheet: stepper/slider/cards/toggles/count/button.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('table-chip-play-now')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('table-chip-play-now')));
    await tester.pumpAndSettle();
    expect(find.text('O que jogar agora?'), findsWidgets);
    expect(find.text('Jogadores na mesa'), findsOneWidget);
    expect(find.byKey(const ValueKey('play-now-minutes')), findsOneWidget);
    expect(find.text('Leve'), findsOneWidget);
    expect(find.text('Moderado'), findsOneWidget);
    expect(find.text('Desafiador'), findsOneWidget);
    expect(find.text('Não jogado há 3 meses'), findsOneWidget);
    expect(find.text('Somente jogos que eu já tenho'), findsOneWidget);
    expect(find.textContaining('Dica:'), findsOneWidget);
    expect(find.text('Mostrar jogos'), findsOneWidget);
    expect(find.textContaining('jogos'), findsWidgets);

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
    expect(provider.maxMinutes, 60);
    expect(provider.maxComplexity, 3.0);
    // Back/clear path from #74 still restores home.
    expect(find.byKey(const ValueKey('clear-active-filters')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('clear-active-filters')));
    await tester.pumpAndSettle();
    expect(provider.hasActiveFilter, isFalse);
  });

  testWidgets('wishlist matches mockup: chips, seal, total footer', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final repo = MockWishlistRepository();
    await repo.create(
      WishlistItem(
        id: '1',
        title: 'Ark Nova',
        players: '1-4',
        time: '90-150 min',
        category: 'Strategy',
        purchaseUrl: 'https://www.amazon.com.br/dp/x',
        currentPriceCents: 34990,
        priority: 1,
        createdAt: DateTime(2026, 12, 2),
      ),
    );
    await repo.create(
      WishlistItem(
        id: '2',
        title: 'Everdell',
        players: '1-4',
        time: '40-80 min',
        category: 'Family',
        currentPriceCents: 15000,
        createdAt: DateTime(2026, 12, 1),
      ),
    );
    final provider = WishlistProvider(repository: repo);
    await tester.pumpWidget(
      _app(const WishlistScreen(), [
        ChangeNotifierProvider<WishlistProvider>.value(value: provider),
        ChangeNotifierProvider<SettingsProvider>.value(
          value: SettingsProvider(repository: MockSettingsRepository()),
        ),
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.text('Lista de Desejos'), findsOneWidget);
    expect(find.text('2 jogos salvos para comprar'), findsOneWidget);
    expect(find.text('Todos'), findsOneWidget);
    expect(find.text('Prioridade alta'), findsWidgets);
    expect(find.text('Até R\$ 200'), findsOneWidget);
    expect(find.text('Mais recentes'), findsOneWidget);
    expect(find.text('Ark Nova'), findsOneWidget);
    expect(find.text('Amazon'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('wishlist-priority-seal-1')),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('wishlist-total')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Total da lista'), findsOneWidget);
    expect(find.text('R\$ 499,90'), findsOneWidget);
    expect(find.text('em 2 jogos'), findsOneWidget);

    // Up-to-200 chip keeps only Everdell.
    await tester.scrollUntilVisible(
      find.text('Até R\$ 200'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Até R\$ 200'));
    await tester.pumpAndSettle();
    expect(find.text('Everdell'), findsOneWidget);
    expect(find.text('Ark Nova'), findsNothing);
  });
}
