import 'dart:convert';

import 'package:boardpocket/core/components/app_shell.dart';
import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/data/catalog/catalog_service.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/screens/catalog_search_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../helpers/fake_repositories.dart';
import '../helpers/test_app.dart';

const _catalogJson = r'''
[
  {
    "nome": "10 Days in Europe",
    "slug": "10-days-in-europe",
    "descricao": {"en": "Route game.", "ptbr": "Jogo de rotas."},
    "regras_markdown": {
      "en": "---\nplayer_count: \"2-4\"\nplay_time: \"20-30 min\"\ndesigner: \"Alan R. Moon\"\n---\n\n## Setup\n\nDraw tiles.",
      "ptbr": "---\nplayer_count: \"2-4\"\nplay_time: \"20-30 min\"\n---\n\n## Preparação\n\nCompre peças."
    },
    "link_capa": "",
    "verificacao": "verified"
  },
  {
    "nome": "Ação nas Alturas",
    "slug": "acao-nas-alturas",
    "descricao": {"en": "Climbing.", "ptbr": "Escalada."},
    "regras_markdown": {"en": "## Rules", "ptbr": "## Regras"},
    "link_capa": "",
    "verificacao": "unverified"
  }
]
''';

Widget _app(GameProvider provider, CatalogService service) {
  final router = GoRouter(
    initialLocation: '/add-game',
    routes: [
      GoRoute(
        path: '/add-game',
        builder: (_, _) => CatalogSearchScreen(catalogService: service),
      ),
      GoRoute(
        path: '/add-game/manual',
        builder: (_, _) => const Scaffold(body: Text('manual-form')),
      ),
      GoRoute(
        path: '/',
        builder: (_, _) => const Scaffold(body: Text('home')),
      ),
    ],
  );
  return ChangeNotifierProvider<GameProvider>.value(
    value: provider,
    child: MaterialApp.router(
      routerConfig: router,
      locale: const Locale('pt'),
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

/// The catalog parses via compute(), which needs real async time;
/// pumpAndSettle alone would spin on the loading indicator forever.
Future<void> _pumpCatalog(
  WidgetTester tester,
  GameProvider provider,
  CatalogService service,
) async {
  await tester.runAsync(() => service.load());
  await tester.pumpWidget(_app(provider, service));
  await tester.pump();
}

void main() {
  group('catalog add flow', () {
    testWidgets('searches, adds filled game with rules snapshot', (
      tester,
    ) async {
      final repo = MockGameRepository();
      final provider = GameProvider(repository: repo);
      final service = CatalogService(loader: () async => _catalogJson);
      await _pumpCatalog(tester, provider, service);

      expect(find.text('10 Days in Europe'), findsOneWidget);
      expect(find.textContaining('2-4'), findsWidgets);

      // Tap asks for confirmation first; nothing is written yet.
      await tester.tap(find.text('10 Days in Europe'));
      await tester.pumpAndSettle();
      expect(find.text('Você tem este jogo?'), findsOneWidget);
      expect(await repo.getAll(), isEmpty);

      // Adding decompresses/parses the full base via compute().
      await tester.tap(find.text('Adicionar à coleção'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 500)),
      );
      await tester.pumpAndSettle();

      final games = await repo.getAll();
      expect(games, hasLength(1));
      final game = games.single;
      expect(game.catalogSlug, '10-days-in-europe');
      expect(game.minPlayers, 2);
      expect(game.maxPlayers, 4);
      expect(game.playTime, 25);
      expect(game.localizedDescription('pt'), 'Jogo de rotas.');
      expect(game.localizedDescription('es'), 'Route game.');
      expect(game.localizedRules('pt'), contains('Preparação'));
      expect(game.localizedRules('pt'), isNot(contains('player_count')));
    });

    testWidgets('already-owned catalog game cannot be added twice', (
      tester,
    ) async {
      final repo = MockGameRepository();
      final now = DateTime(2026, 12, 18);
      await repo.create(
        Game(
          id: 'owned',
          title: '10 Days in Europe',
          players: '2-4',
          time: '25m',
          category: 'Family',
          catalogSlug: '10-days-in-europe',
          createdAt: now,
          updatedAt: now,
        ),
      );
      final provider = GameProvider(repository: repo);
      await provider.loadGames();
      final service = CatalogService(loader: () async => _catalogJson);
      await _pumpCatalog(tester, provider, service);

      expect(find.text('Já está na coleção'), findsOneWidget);
      // Adding decompresses/parses the full base via compute().
      await tester.runAsync(() async {
        await tester.tap(find.text('10 Days in Europe'));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      expect(await repo.getAll(), hasLength(1));
    });

    testWidgets('accent-insensitive search and manual fallback', (
      tester,
    ) async {
      final provider = GameProvider(repository: MockGameRepository());
      final service = CatalogService(loader: () async => _catalogJson);
      await _pumpCatalog(tester, provider, service);

      await tester.enterText(find.byType(TextField), 'acao');
      await tester.pumpAndSettle();
      expect(find.text('Ação nas Alturas'), findsOneWidget);
      expect(find.text('10 Days in Europe'), findsNothing);

      await tester.enterText(find.byType(TextField), 'zzzz');
      await tester.pumpAndSettle();
      expect(find.text('Nenhum jogo do catálogo encontrado'), findsOneWidget);

      await tester.tap(find.text('Não achou? Cadastre manualmente'));
      await tester.pumpAndSettle();
      expect(find.text('manual-form'), findsOneWidget);
    });
  });

  group('game localized snapshots', () {
    test('plain text and invalid json fall back gracefully', () {
      final now = DateTime(2026);
      final game = Game(
        id: '1',
        title: 'Manual',
        players: '2',
        time: '30m',
        category: 'Party',
        description: 'Texto simples',
        rulesMarkdown: jsonEncode({'en': 'Rules only'}),
        createdAt: now,
        updatedAt: now,
      );
      expect(game.localizedDescription('pt'), 'Texto simples');
      expect(game.localizedRules('pt'), 'Rules only');
      expect(game.copyWith(catalogSlug: 'x').catalogSlug, 'x');
      expect(game.copyWith(catalogSlug: null).catalogSlug, isNull);
    });
  });

  group('app shell layout', () {
    testWidgets('caps content width on wide screens', (tester) async {
      tester.view.physicalSize = const Size(1600, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          locale: testLocale,
          home: AppShell(child: Scaffold(body: SizedBox.expand())),
        ),
      );
      final size = tester.getSize(find.byType(Scaffold));
      expect(size.width, AppShell.wideContentWidth);
    });
  });
}
