import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:boardpocket/core/components/components.dart';
import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/data/catalog/catalog_service.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/session_timer_provider.dart';
import 'package:boardpocket/presentation/providers/settings_provider.dart';
import 'package:boardpocket/presentation/providers/wishlist_provider.dart';
import 'package:boardpocket/presentation/screens/catalog_search_screen.dart';
import 'package:boardpocket/presentation/screens/collection_screen.dart';
import 'package:boardpocket/presentation/screens/game_detail_screen.dart';
import 'package:boardpocket/presentation/screens/ranking_screen.dart';
import 'package:boardpocket/presentation/screens/settings_screen.dart';
import 'package:boardpocket/presentation/widgets/bottom_tab_bar.dart';

import 'helpers/fake_repositories.dart';

Game _game(
  String id,
  String title, {
  String category = 'Strategy',
  int plays = 0,
  int wins = 0,
  DateTime? lastPlayed,
  String time = '60-120 minutes',
}) {
  final now = DateTime(2026, 12, 1);
  return Game(
    id: id,
    title: title,
    players: '3-4',
    time: time,
    category: category,
    totalPlays: plays,
    wins: wins,
    losses: plays - wins,
    winRate: plays == 0 ? 0 : wins / plays * 100,
    lastPlayed: lastPlayed,
    createdAt: now,
    updatedAt: now,
  );
}

Widget _routerApp(
  GameProvider provider, {
  Locale locale = const Locale('pt'),
  String initial = '/',
  SettingsProvider? settings,
}) {
  final router = GoRouter(
    initialLocation: initial,
    routes: [
      GoRoute(path: '/', builder: (_, _) => const CollectionScreen()),
      GoRoute(
        path: '/game-detail/:id',
        builder: (_, state) =>
            Scaffold(body: Text('detail-${state.pathParameters['id']}')),
      ),
      GoRoute(
        path: '/randomizer',
        builder: (_, _) => const Scaffold(body: Text('randomizer-page')),
      ),
      GoRoute(
        path: '/score',
        builder: (_, _) => const Scaffold(body: Text('score-page')),
      ),
      GoRoute(
        path: '/wishlist',
        builder: (_, _) => const Scaffold(body: Text('wishlist-page')),
      ),
      GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
      GoRoute(
        path: '/ranking',
        builder: (_, _) => RankingScreen(repository: MockGameRepository()),
      ),
      GoRoute(
        path: '/add-game',
        builder: (_, _) => const Scaffold(body: Text('add-page')),
      ),
    ],
  );
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<GameProvider>.value(value: provider),
      ChangeNotifierProvider<SettingsProvider>.value(
        value:
            settings ?? SettingsProvider(repository: MockSettingsRepository()),
      ),
    ],
    child: MaterialApp.router(
      routerConfig: router,
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('pt'), Locale('es')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    ),
  );
}

Future<GameProvider> _providerWith(List<Game> games) async {
  final repo = MockGameRepository();
  for (final game in games) {
    await repo.create(game);
  }
  final provider = GameProvider(repository: repo);
  await provider.loadGames();
  return provider;
}

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

void main() {
  group('i18n plurals e vazamentos', () {
    test('singular/plural de jogos e partidas nos 3 idiomas', () {
      final pt = AppLocalizations(const Locale('pt'));
      expect(pt.collectionCounter(1, 1), '1 jogo • 1 partida');
      expect(pt.collectionCounter(12, 47), '12 jogos • 47 partidas');
      expect(pt.playsCount(1), '1 partida');
      expect(pt.rankingGameSubtitle(1, 100), '1 partida • 100% de vitórias');
      expect(pt.catalogAddSelected(1), 'Adicionar 1 jogo');
      expect(pt.catalogAddedMany(1), '1 jogo adicionado à sua coleção');
      expect(pt.playerRangeLabel('1'), '1 jogador');
      expect(pt.playerRangeLabel('3-4'), '3-4 jogadores');

      final en = AppLocalizations(const Locale('en'));
      expect(en.collectionCounter(1, 1), '1 game • 1 play');
      expect(en.collectionCounter(2, 3), '2 games • 3 plays');
      expect(en.catalogAddedMany(1), '1 game added to your collection');

      final es = AppLocalizations(const Locale('es'));
      expect(es.collectionCounter(1, 1), '1 juego • 1 partida');
      expect(es.collectionCounter(2, 3), '2 juegos • 3 partidas');
    });

    test('datas localizadas sem Saturday/DEC em pt', () {
      final saturday = DateTime(2026, 12, 19);
      final pt = AppLocalizations(const Locale('pt'));
      expect(pt.weekdayName(saturday), 'Sábado');
      expect(pt.monthAbbreviation(saturday), 'DEZ');
      expect(
        AppLocalizations(const Locale('es')).monthAbbreviation(saturday),
        'DIC',
      );
      expect(
        AppLocalizations(const Locale('en')).weekdayName(saturday),
        'Saturday',
      );
      expect(pt.recordedWin, 'Vitória registrada!');
      expect(pt.recordedLoss, 'Derrota registrada!');
    });

    test('playedAgo localizado com singular/plural', () {
      final pt = AppLocalizations(const Locale('pt'));
      final now = DateTime(2026, 12, 19, 12);
      expect(pt.playedAgo(now, now: now), 'Jogou recentemente');
      expect(
        pt.playedAgo(now.subtract(const Duration(hours: 1)), now: now),
        'Jogou há 1 hora',
      );
      expect(
        pt.playedAgo(now.subtract(const Duration(hours: 3)), now: now),
        'Jogou há 3 horas',
      );
      expect(
        pt.playedAgo(now.subtract(const Duration(days: 1)), now: now),
        'Jogou há 1 dia',
      );
      expect(
        pt.playedAgo(now.subtract(const Duration(days: 5)), now: now),
        'Jogou há 5 dias',
      );
      expect(
        pt.playedAgo(now.subtract(const Duration(days: 40)), now: now),
        'Jogou há 1 mês',
      );
      expect(
        pt.playedAgo(now.subtract(const Duration(days: 90)), now: now),
        'Jogou há 3 meses',
      );
    });

    test('designer Unknown omitido e minutes vira min', () {
      final pt = AppLocalizations(const Locale('pt'));
      expect(pt.displayDesigner('Unknown'), isNull);
      expect(pt.displayDesigner('Uncredited'), isNull);
      expect(pt.displayDesigner('Uncredited (Milton Bradley)'), isNull);
      expect(pt.displayDesigner(''), isNull);
      expect(pt.displayDesigner(null), isNull);
      expect(pt.displayDesigner('Traditional'), 'Tradicional');
      expect(pt.displayDesigner('Klaus Teuber'), 'Klaus Teuber');
      expect(pt.displayPlayTime('30 minutes'), '30 min');
      expect(pt.displayPlayTime('45-60 minutes'), '45-60 min');
      expect(pt.displayPlayTime('60 min'), '60 min');
      expect(pt.displayPlayTime(null), '');
    });

    test('abas curtas localizadas', () {
      final pt = AppLocalizations(const Locale('pt'));
      expect(
        [pt.tabCollection, pt.tabScore, pt.tabRandomizer, pt.tabSettings],
        ['Coleção', 'Placar', 'Sorteador', 'Ajustes'],
      );
      final es = AppLocalizations(const Locale('es'));
      expect(es.tabSettings, 'Ajustes');
      expect(es.tabRandomizer, 'Sorteo');
      expect(pt.gamesAvailableCount(1), '1 jogo disponível');
      expect(pt.gamesAvailableCount(4), '4 jogos disponíveis');
    });
  });

  group('coleção (etapa 3)', () {
    testWidgets('rail 16/10, Ver tudo, chips com ícone, filtro na busca, '
        'card com rodapé e FAB', (tester) async {
      _phone(tester);
      final provider = await _providerWith([
        _game(
          '1',
          'Catan',
          plays: 8,
          wins: 3,
          lastPlayed: DateTime(2026, 12, 19),
        ),
        _game(
          '2',
          'Azul',
          category: 'Family',
          plays: 15,
          wins: 8,
          lastPlayed: DateTime(2026, 12, 18),
          time: '30-45 min',
        ),
        _game('3', 'Wingspan', plays: 1, wins: 1),
      ]);
      await tester.pumpWidget(_routerApp(provider));
      await tester.pumpAndSettle();

      // Contador com plural; "Na mesa hoje" abre a tela (mockup) e
      // o rail de recentes vem depois, rolando.
      expect(find.text('3 jogos • 24 partidas'), findsOneWidget);
      expect(find.text('Na mesa hoje'), findsOneWidget);
      expect(find.byKey(const ValueKey('table-today-hero')), findsOneWidget);

      // Chips: Todos + categorias presentes, com ícone.
      expect(find.text('Todos'), findsOneWidget);
      expect(find.text('Estratégia'), findsOneWidget);
      await tester.drag(find.byType(ChipSelector), const Offset(-200, 0));
      await tester.pumpAndSettle();
      expect(find.text('Família'), findsOneWidget);
      expect(find.byIcon(Icons.grid_view_rounded), findsWidgets);
      expect(find.byIcon(Icons.psychology_outlined), findsOneWidget);
      expect(find.byIcon(Icons.groups_outlined), findsOneWidget);

      // Botão de filtro dentro da busca abre ordenação/categoria.
      expect(
        find.byKey(const ValueKey('search-filter-button')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('search-filter-button')));
      await tester.pumpAndSettle();
      expect(find.text('Filtros'), findsOneWidget);
      expect(find.text('Ordenar por'), findsOneWidget);
      expect(find.text('Mais jogados'), findsOneWidget);
      await tester.tap(find.text('Mais jogados'));
      await tester.pumpAndSettle();
      expect(provider.sort, GameSort.mostPlayed);
      await tester.tap(find.text('Limpar filtros'));
      await tester.pumpAndSettle();
      expect(find.text('Filtros'), findsNothing);

      await tester.scrollUntilVisible(
        find.text('Jogados recentemente'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Jogados recentemente'), findsOneWidget);
      expect(find.text('Ver tudo'), findsOneWidget);

      // Capas do rail em 16/10.
      final railCovers = find.byType(AspectRatio);
      expect(railCovers, findsWidgets);
      final ratio = tester.widget<AspectRatio>(railCovers.first).aspectRatio;
      expect(ratio, closeTo(16 / 10, 0.001));

      // Ver tudo lista os jogados e abre o detalhe.
      await tester.tap(find.text('Ver tudo'));
      await tester.pumpAndSettle();
      expect(find.text('Catan'), findsWidgets);
      await tester.tap(find.text('Azul').last);
      await tester.pumpAndSettle();
      expect(find.text('detail-2'), findsOneWidget);
    });

    testWidgets('sem partidas recentes não há rail nem Ver tudo', (
      tester,
    ) async {
      _phone(tester);
      final provider = await _providerWith([_game('1', 'Catan')]);
      await tester.pumpWidget(_routerApp(provider));
      await tester.pumpAndSettle();
      expect(find.text('Jogados recentemente'), findsNothing);
      expect(find.text('Ver tudo'), findsNothing);
      expect(find.text('1 jogo • 0 partidas'), findsOneWidget);
    });

    testWidgets('card com capa 16/10 e rodapé partidas/vitórias com troféu; '
        'FAB menor no canto', (tester) async {
      _phone(tester);
      final provider = await _providerWith([
        _game('1', 'Catan', plays: 8, wins: 3),
      ]);
      await tester.pumpWidget(_routerApp(provider));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('8 partidas'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(find.text('8 partidas'), findsOneWidget);
      expect(find.text('38% vitórias'), findsOneWidget);
      expect(find.byIcon(Icons.emoji_events), findsOneWidget);
      expect(find.text('3-4 jogadores'), findsOneWidget);
      expect(find.text('60-120 min'), findsOneWidget);

      final cardCover = find.descendant(
        of: find.byType(GameCard),
        matching: find.byType(AspectRatio),
      );
      expect(
        tester.widget<AspectRatio>(cardCover.first).aspectRatio,
        closeTo(16 / 10, 0.001),
      );

      final fab = find.byKey(const ValueKey('add-game-fab'));
      expect(fab, findsOneWidget);
      expect(find.text('Adicionar jogo'), findsOneWidget);
      // Ancorado à direita, acima da bottom bar.
      final fabRect = tester.getRect(fab);
      final barRect = tester.getRect(find.byType(BottomTabBar));
      expect(fabRect.right, greaterThan(300));
      expect(fabRect.bottom, lessThanOrEqualTo(barRect.top + 1));
      expect(fabRect.height, lessThan(56));
    });

    testWidgets('sheet de filtros lista todas as categorias com ícone e '
        'filtra', (tester) async {
      _phone(tester);
      final provider = await _providerWith([
        _game('1', 'Brass', category: 'Euro'),
        _game('2', 'Final Girl', category: 'Solo'),
        _game('3', 'Pandemic', category: 'Co-op'),
        _game('4', 'Azul', category: 'Abstract'),
        _game('5', 'Codenames', category: 'Party'),
      ]);
      await tester.pumpWidget(_routerApp(provider));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('search-filter-button')));
      await tester.pumpAndSettle();
      for (final label in [
        'Euro',
        'Solo',
        'Cooperativo',
        'Abstrato',
        'Festa',
      ]) {
        expect(find.text(label), findsWidgets);
      }
      await tester.tap(find.text('Euro').last);
      await tester.pumpAndSettle();
      expect(provider.selectedCategory, 'Euro');
      expect(provider.filteredGames.map((g) => g.title), ['Brass']);
    });

    testWidgets('toque no tile do rail abre o detalhe', (tester) async {
      _phone(tester);
      final provider = await _providerWith([
        _game('7', 'Catan', plays: 2, lastPlayed: DateTime(2026, 12, 19)),
      ]);
      await tester.pumpWidget(_routerApp(provider));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Catan').first);
      await tester.pumpAndSettle();
      expect(find.text('detail-7'), findsOneWidget);
    });

    testWidgets('jogos fora da coleção ficam fora do grid e aparecem na '
        'seção própria', (tester) async {
      _phone(tester);
      final owned = _game('1', 'Catan', category: 'Strategy');
      final outside = _game(
        '2',
        'Wingspan',
        category: '',
        plays: 3,
        lastPlayed: DateTime(2026, 12, 19),
      ).copyWith(isOwned: false);
      final provider = await _providerWith([owned, outside]);
      await tester.pumpWidget(_routerApp(provider));
      await tester.pumpAndSettle();

      expect(provider.games.map((g) => g.title), ['Catan']);
      expect(provider.allGames.length, 2);
      expect(provider.filteredGames.map((g) => g.title), ['Catan']);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('recent-outside-badge-2')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('recent-outside-badge-2')),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('outside-game-2')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Jogados fora da coleção', skipOffstage: false),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('outside-game-2')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(GameCard),
          matching: find.text('Wingspan'),
        ),
        findsNothing,
      );
    });

    testWidgets('coleção vazia ainda mostra jogos fora da coleção', (
      tester,
    ) async {
      _phone(tester);
      final outside = _game(
        '2',
        'Wingspan',
        category: '',
        plays: 1,
        lastPlayed: DateTime(2026, 12, 19),
      ).copyWith(isOwned: false);
      final provider = await _providerWith([outside]);
      await tester.pumpWidget(_routerApp(provider));
      await tester.pumpAndSettle();

      expect(find.byType(GameCard), findsNothing);
      expect(find.text('Jogados fora da coleção'), findsOneWidget);
      expect(find.byKey(const ValueKey('outside-game-2')), findsOneWidget);
      expect(find.text('Adicionar jogo'), findsWidgets);
    });
  });

  group('navegação (etapa 4)', () {
    testWidgets('bottom bar com 4 abas, pill na ativa, sem Ranking', (
      tester,
    ) async {
      _phone(tester);
      final provider = await _providerWith([_game('1', 'Catan')]);
      await tester.pumpWidget(_routerApp(provider));
      await tester.pumpAndSettle();

      final bar = find.byType(BottomTabBar);
      for (final label in ['Coleção', 'Placar', 'Sorteador', 'Ajustes']) {
        expect(
          find.descendant(of: bar, matching: find.text(label)),
          findsOneWidget,
        );
      }
      expect(
        find.descendant(of: bar, matching: find.text('Ranking')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('active-tab-pill')), findsOneWidget);

      await tester.tap(find.descendant(of: bar, matching: find.text('Placar')));
      await tester.pumpAndSettle();
      expect(find.text('score-page'), findsOneWidget);
    });

    testWidgets('Ranking acessível pelo topo de Ajustes', (tester) async {
      _phone(tester);
      final provider = await _providerWith([_game('1', 'Catan')]);
      await tester.pumpWidget(_routerApp(provider, initial: '/settings'));
      await tester.pumpAndSettle();

      expect(find.text('Ranking de Jogos'), findsOneWidget);
      expect(find.byIcon(Icons.emoji_events_rounded), findsOneWidget);
      await tester.tap(find.text('Ranking de Jogos'));
      await tester.pumpAndSettle();
      expect(find.text('Ranking'), findsWidgets);
      // Aba Ajustes destacada na tela de Ranking + botão voltar.
      expect(find.byKey(const ValueKey('active-tab-pill')), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back_ios_new), findsOneWidget);
    });
  });

  group('catálogo e detalhe', () {
    testWidgets('botões do catálogo empilhados sem truncar; designer '
        'Unknown omitido e minutes vira min', (tester) async {
      _phone(tester);
      const indexJson = '''
[
  {"nome":"Jogo Misterioso","slug":"misterioso","jogadores":"2-4",
   "tempo":"30 minutes","designer":"Unknown"},
  {"nome":"Catan","slug":"catan","jogadores":"3-4",
   "tempo":"60-120 minutes","designer":"Klaus Teuber"}
]
''';
      final service = CatalogService(loader: () async => indexJson);
      await tester.runAsync(() => service.load());
      final provider = await _providerWith([]);
      await tester.pumpWidget(
        ChangeNotifierProvider<GameProvider>.value(
          value: provider,
          child: MaterialApp(
            locale: const Locale('pt'),
            supportedLocales: const [Locale('en'), Locale('pt')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: CatalogSearchScreen(catalogService: service),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Unknown'), findsNothing);
      expect(find.textContaining('minutes'), findsNothing);
      expect(find.textContaining('30 min'), findsOneWidget);
      expect(find.textContaining('Klaus Teuber'), findsOneWidget);

      final selectRect = tester.getRect(find.text('Selecionar vários'));
      final manualRect = tester.getRect(
        find.text('Não achou? Cadastre manualmente'),
      );
      // Empilhados: manual abaixo de selecionar, largura cheia.
      expect(manualRect.top, greaterThan(selectRect.bottom));
      expect(manualRect.width, greaterThan(200));
      expect(tester.takeException(), isNull);
    });

    testWidgets('detalhe em pt: sábado/DEZ, jogou há, snackbar localizado', (
      tester,
    ) async {
      _phone(tester);
      final repo = MockGameRepository();
      await repo.create(
        _game(
          '1',
          'Catan',
          plays: 8,
          wins: 3,
          lastPlayed: DateTime(2026, 12, 19),
        ),
      );
      final provider = GameProvider(repository: repo);
      await provider.loadGames();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<GameProvider>.value(value: provider),
            ChangeNotifierProvider<SessionTimerProvider>.value(
              value: SessionTimerProvider(),
            ),
            ChangeNotifierProvider<WishlistProvider>.value(
              value: WishlistProvider(repository: MockWishlistRepository()),
            ),
          ],
          child: MaterialApp(
            locale: const Locale('pt'),
            supportedLocales: const [Locale('en'), Locale('pt')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: const GameDetailScreen(gameId: '1'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Sábado'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Sábado'), findsOneWidget);
      expect(find.text('DEZ'), findsOneWidget);
      expect(find.text('Saturday'), findsNothing);
      expect(find.text('DEC'), findsNothing);
      expect(find.textContaining('Played'), findsNothing);
      expect(find.textContaining('Jogou'), findsOneWidget);

      await tester.drag(find.byType(NestedScrollView), const Offset(0, 600));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Partidas'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Ganhou'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ganhou'));
      await tester.pumpAndSettle();
      expect(find.text('Vitória registrada!'), findsOneWidget);
      expect(find.text('Recorded win!'), findsNothing);
    });
  });
}
