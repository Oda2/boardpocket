import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/data/catalog/catalog_service.dart';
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

const _indexJson = '''
[
  {"nome":"Catan","slug":"catan","capa":"https://example.com/c.jpg",
   "jogadores":"3-4","tempo":"60 min","designer":"Klaus Teuber","bgg_id":13},
  {"nome":"Dixit","slug":"dixit","jogadores":"3-6","tempo":"30 min"}
]
''';

const _fullJson = '''
[
  {"nome":"Catan","slug":"catan",
   "descricao":{"en":"Trade.","ptbr":"Negocie."},
   "regras_markdown":{"en":"## Setup","ptbr":"## Preparação"},
   "link_capa":"https://example.com/c.jpg"},
  {"nome":"Dixit","slug":"dixit",
   "descricao":{"en":"Dream.","ptbr":"Sonhe."},
   "regras_markdown":{"en":"## Rules","ptbr":"## Regras"}}
]
''';

String _compressed(String raw) =>
    base64Encode(GZipEncoder().encode(utf8.encode(raw)));

void main() {
  group('light index', () {
    test('parses index rows without description/rules', () async {
      final service = CatalogService(loader: () async => _indexJson);
      final games = await service.load();
      expect(games, hasLength(2));
      final catan = service.bySlug('catan')!;
      expect(catan.minPlayers, 3);
      expect(catan.maxPlayers, 4);
      expect(catan.playTimeMinutes, 60);
      expect(catan.designer, 'Klaus Teuber');
      expect(catan.coverUrl, 'https://example.com/c.jpg');
      expect(catan.descriptionEn, isEmpty);
      expect(service.search('dix').single.slug, 'dixit');
    });
  });

  group('compressed full base', () {
    test('parseCompressedCatalog round-trips gzip+base64', () {
      final games = parseCompressedCatalog(_compressed(_fullJson));
      expect(games, hasLength(2));
      expect(games.first.rulesPt, contains('Preparação'));
    });

    test('invalid compressed content yields empty list', () {
      expect(parseCompressedCatalog('not base64!!'), isEmpty);
      expect(parseCompressedCatalog(base64Encode([1, 2, 3])), isEmpty);
    });

    test('fullGame decompresses on demand and caches', () async {
      var fullLoads = 0;
      final service = CatalogService(
        loader: () async => _indexJson,
        fullLoader: () async {
          fullLoads++;
          // Injected loaders serve plain JSON in tests.
          return _fullJson;
        },
      );
      await service.load();
      expect(fullLoads, 0);
      final catan = await service.fullGame('catan');
      expect(catan!.descriptionPt, 'Negocie.');
      expect(catan.rulesEn, contains('Setup'));
      await service.fullGame('dixit');
      expect(fullLoads, 1);
    });

    test('fullGame falls back to index entry when base fails', () async {
      final service = CatalogService(
        loader: () async => _indexJson,
        fullLoader: () async => throw StateError('missing'),
      );
      await service.load();
      final catan = await service.fullGame('catan');
      expect(catan!.name, 'Catan');
      expect(await service.fullGame('unknown'), isNull);
    });
  });

  group('multi-select add', () {
    testWidgets('marks several and adds all, skipping owned', (tester) async {
      // Phone viewport: stacked footer buttons need the height.
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final repo = MockGameRepository();
      final provider = GameProvider(repository: repo);
      final service = CatalogService(
        loader: () async => _indexJson,
        fullLoader: () async => _fullJson,
      );
      await tester.runAsync(() => service.load());
      final router = GoRouter(
        initialLocation: '/add-game',
        routes: [
          GoRoute(
            path: '/add-game',
            builder: (_, _) => CatalogSearchScreen(catalogService: service),
          ),
          GoRoute(
            path: '/',
            builder: (_, _) => const Scaffold(body: Text('home')),
          ),
        ],
      );
      await tester.pumpWidget(
        ChangeNotifierProvider<GameProvider>.value(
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
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Selecionar vários'));
      await tester.pump();
      await tester.tap(find.text('Catan'));
      await tester.pump();
      // Stacked footer buttons shrink the list viewport; scroll the
      // second tile fully into view before tapping it.
      await tester.scrollUntilVisible(
        find.text('Dixit'),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Dixit'));
      await tester.pump();
      expect(find.text('Adicionar 2 jogos'), findsOneWidget);

      await tester.runAsync(() async {
        await tester.tap(find.text('Adicionar 2 jogos'));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pump();

      expect(provider.games.map((g) => g.catalogSlug), ['catan', 'dixit']);
      expect(provider.games.first.description, contains('Negocie'));
      expect(provider.games.first.rulesMarkdown, contains('Preparação'));
    });
  });
}
