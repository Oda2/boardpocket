import 'dart:convert';

import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/data/catalog/catalog_service.dart';
import 'package:boardpocket/data/repositories/settings_repository.dart';
import 'package:boardpocket/data/services/ludopedia_service.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/settings_provider.dart';
import 'package:boardpocket/presentation/screens/catalog_search_screen.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_repositories.dart';

class _FakeClient extends http.BaseClient {
  _FakeClient(this.handler);

  final http.Response Function(http.BaseRequest request) handler;
  final List<http.BaseRequest> requests = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests.add(request);
    final response = handler(request);
    return http.StreamedResponse(
      Stream.value(utf8.encode(response.body)),
      response.statusCode,
      headers: {'content-type': 'application/json'},
    );
  }
}

class _BrokenClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      throw Exception('network down');
}

const _searchBody = '''
{"jogos":[{"id_jogo":397,"nm_jogo":"Catan o Jogo",
"nm_original":"The Settlers of Catan",
"thumb":"https://storage.googleapis.com/ludopedia-capas/397_t.jpg",
"link":"https://www.ludopedia.com.br/jogo/the-settlers-of-catan"}],
"total":1}
''';

void main() {
  group('LudopediaService.search', () {
    test('sends bearer token and documented query params', () async {
      final client = _FakeClient((_) => http.Response(_searchBody, 200));
      final service = LudopediaService(client: client);

      final result = await service.search('tok-123', 'catan', type: 'b');

      expect(result.isOk, isTrue);
      expect(result.total, 1);
      final game = result.games.single;
      expect(game.id, 397);
      expect(game.name, 'Catan o Jogo');
      expect(game.originalName, 'The Settlers of Catan');
      expect(game.thumbUrl, contains('397_t.jpg'));
      expect(game.link, contains('the-settlers-of-catan'));

      final request = client.requests.single;
      expect(request.url.scheme, 'https');
      expect(request.url.host, 'ludopedia.com.br');
      expect(request.url.path, '/api/v1/jogos');
      expect(request.url.queryParameters['search'], 'catan');
      expect(request.url.queryParameters['tp_jogo'], 'b');
      expect(request.url.queryParameters['page'], '1');
      expect(request.headers['Authorization'], 'Bearer tok-123');
    });

    test('401 and 403 are reported distinctly', () async {
      final unauthorized = LudopediaService(
        client: _FakeClient((_) => http.Response('{}', 401)),
      );
      expect(
        (await unauthorized.search('x', 'catan')).status,
        LudopediaStatus.unauthorized,
      );
      final forbidden = LudopediaService(
        client: _FakeClient((_) => http.Response('{}', 403)),
      );
      expect(
        (await forbidden.search('x', 'catan')).status,
        LudopediaStatus.forbidden,
      );
    });

    test('network failure and bad JSON never throw', () async {
      final broken = LudopediaService(client: _BrokenClient());
      expect(
        (await broken.search('x', 'catan')).status,
        LudopediaStatus.networkError,
      );
      final bad = LudopediaService(
        client: _FakeClient((_) => http.Response('not json', 200)),
      );
      expect(
        (await bad.search('x', 'catan')).status,
        LudopediaStatus.badResponse,
      );
    });

    test('empty token short-circuits without a request', () async {
      final client = _FakeClient((_) => http.Response(_searchBody, 200));
      final service = LudopediaService(client: client);
      final result = await service.search('  ', 'catan');
      expect(result.status, LudopediaStatus.unauthorized);
      expect(client.requests, isEmpty);
    });
  });

  group('LudopediaService.detail', () {
    test('parses tolerant detail fields', () async {
      final client = _FakeClient(
        (_) => http.Response(
          jsonEncode({
            'jogo': {
              'id_jogo': 397,
              'nm_jogo': 'Catan o Jogo',
              'descricao': 'Troque recursos e construa.',
              'qt_jogadores_min': 3,
              'qt_jogadores_max': '4',
              'tempo_jogo': '60-90 min',
              'ano_lancamento': 1995,
              'idade_min': 10,
              'designer': 'Klaus Teuber',
              'editora': 'Galápagos',
              'categoria': ['Estratégia'],
            },
          }),
          200,
        ),
      );
      final service = LudopediaService(client: client);
      final result = await service.detail('tok', 397);
      expect(result.isOk, isTrue);
      final game = result.game!;
      expect(game.minPlayers, 3);
      expect(game.maxPlayers, 4);
      expect(game.playTimeMinutes, 90);
      expect(game.year, 1995);
      expect(game.designer, 'Klaus Teuber');
      expect(game.category, 'Estratégia');
      expect(client.requests.single.url.path, '/api/v1/jogos/397');
    });
  });

  group('LudopediaService.detail (documented schema)', () {
    test('parses cover, community complexity and documented lists', () async {
      final client = _FakeClient(
        (_) => http.Response(
          jsonEncode({
            'id_jogo': 404,
            'nm_jogo': 'Terra Mystica',
            'nm_original': 'Terra Mystica',
            'thumb': 'http://storage.googleapis.com/ludopedia-capas/404_t.jpg',
            'link': 'https://ludopedia.com.br/jogo/terra-mystica',
            'ano_publicacao': 2012,
            'qt_jogadores_min': 2,
            'qt_jogadores_max': 5,
            'vl_tempo_jogo': 100,
            'idade_minima': 12,
            'categorias': [
              {'id_categoria': 1, 'nm_categoria': 'Estratégia'},
              {'id_categoria': 2, 'nm_categoria': 'Família'},
            ],
            'designers': [
              {'id_profissional': 7, 'nm_profissional': 'Jens Drögemüller'},
            ],
            'comunidade': {'vl_complexidade': '3.60'},
          }),
          200,
        ),
      );
      final service = LudopediaService(client: client);
      final result = await service.detail('tok', 404);
      expect(result.isOk, isTrue);
      final game = result.game!;
      expect(game.minPlayers, 2);
      expect(game.maxPlayers, 5);
      expect(game.playTimeMinutes, 100);
      expect(game.year, 2012);
      expect(game.minAge, 12);
      expect(game.designer, contains('Jens Drögemüller'));
      expect(game.category, contains('Estratégia'));
      expect(game.category, contains('Família'));
      expect(game.complexity, 3.6);
      expect(game.thumbUrl, startsWith('http://'));
    });

    test('parses numeric or missing players/time/description safely', () {
      final parsed = LudopediaService.parseGame({
        'id_jogo': 1,
        'nm_jogo': 'Sol',
        'qt_jogadores_min': '2',
        'qt_jogadores_max': null,
        'descricao': '  ',
      })!;
      expect(parsed.minPlayers, 2);
      expect(parsed.maxPlayers, isNull);
      expect(parsed.description, isNull);
      expect(parsed.complexity, isNull);
      expect(parsed.year, isNull);
      expect(parsed.minAge, isNull);
    });
  });

  group('LudopediaService.me', () {
    test('GET /me parses id, name and thumb with bearer token', () async {
      final client = _FakeClient(
        (_) => http.Response(
          '{"id_usuario":1,"usuario":"Vegeta","thumb":"https://x/v.png"}',
          200,
        ),
      );
      final service = LudopediaService(client: client);
      final result = await service.me('tok');

      expect(result.isOk, isTrue);
      expect(result.user!.id, 1);
      expect(result.user!.name, 'Vegeta');
      expect(result.user!.thumbUrl, 'https://x/v.png');
      final request = client.requests.single;
      expect(request.url.path, '/api/v1/me');
      expect(request.headers['Authorization'], 'Bearer tok');
    });

    test('accepts nested user shape and maps error statuses', () async {
      final nested = LudopediaService(
        client: _FakeClient(
          (_) => http.Response('{"user":{"id":9,"nome":"Goku"}}', 200),
        ),
      );
      final ok = await nested.me('tok');
      expect(ok.user!.id, 9);
      expect(ok.user!.name, 'Goku');
      expect(ok.user!.thumbUrl, isNull);

      expect(
        (await LudopediaService(
          client: _FakeClient((_) => http.Response('{}', 401)),
        ).me('x')).status,
        LudopediaStatus.unauthorized,
      );
      expect(
        (await LudopediaService(
          client: _FakeClient((_) => http.Response('{}', 403)),
        ).me('x')).status,
        LudopediaStatus.forbidden,
      );
      expect(
        (await LudopediaService(
          client: _FakeClient((_) => http.Response('not json', 200)),
        ).me('x')).status,
        LudopediaStatus.badResponse,
      );
      expect(
        (await LudopediaService(
          client: _FakeClient((_) => http.Response('{"id_usuario":1}', 200)),
        ).me('x')).status,
        LudopediaStatus.badResponse,
      );
      expect(
        (await LudopediaService(client: _BrokenClient()).me('x')).status,
        LudopediaStatus.networkError,
      );
      final client = _FakeClient((_) => http.Response('{}', 200));
      expect(
        (await LudopediaService(client: client).me(' ')).status,
        LudopediaStatus.unauthorized,
      );
      expect(client.requests, isEmpty);
    });
  });

  group('LudopediaService.createPlay', () {
    test('POST /partidas sends bearer JSON and parses created id', () async {
      final client = _FakeClient(
        (_) => http.Response('{"id_partida":88,"jogo":{"id_jogo":397}}', 200),
      );
      final service = LudopediaService(client: client);
      final result = await service.createPlay('tok-9', {
        'id_partida': 0,
        'dt_partida': '2026-01-02',
      });

      expect(result.isOk, isTrue);
      expect(result.id, 88);
      final request = client.requests.single;
      expect(request.method, 'POST');
      expect(request.url.path, '/api/v1/partidas');
      expect(request.headers['Authorization'], 'Bearer tok-9');
      expect(request.headers['Content-Type'], contains('application/json'));
      expect(jsonDecode((request as http.Request).body), {
        'id_partida': 0,
        'dt_partida': '2026-01-02',
      });
    });

    test('accepts nested, empty and 201 successful responses', () async {
      final nested = LudopediaService(
        client: _FakeClient(
          (_) => http.Response('{"partida":{"id_partida":44}}', 200),
        ),
      );
      expect((await nested.createPlay('tok', {})).id, 44);

      final empty = LudopediaService(
        client: _FakeClient((_) => http.Response('', 200)),
      );
      final emptyResult = await empty.createPlay('tok', {});
      expect(emptyResult.isOk, isTrue);
      expect(emptyResult.id, isNull);

      final created = LudopediaService(
        client: _FakeClient((_) => http.Response('{"id":12}', 201)),
      );
      expect((await created.createPlay('tok', {})).id, 12);
    });

    test('maps error statuses and never throws', () async {
      for (final (code, expected) in [
        (401, LudopediaStatus.unauthorized),
        (403, LudopediaStatus.forbidden),
        (500, LudopediaStatus.networkError),
      ]) {
        final service = LudopediaService(
          client: _FakeClient((_) => http.Response('{}', code)),
        );
        expect((await service.createPlay('tok', {})).status, expected);
      }

      final badJson = LudopediaService(
        client: _FakeClient((_) => http.Response('not json', 200)),
      );
      expect(
        (await badJson.createPlay('tok', {})).status,
        LudopediaStatus.badResponse,
      );

      final listJson = LudopediaService(
        client: _FakeClient((_) => http.Response('[1,2]', 200)),
      );
      expect(
        (await listJson.createPlay('tok', {})).status,
        LudopediaStatus.badResponse,
      );

      final broken = LudopediaService(client: _BrokenClient());
      expect(
        (await broken.createPlay('tok', {})).status,
        LudopediaStatus.networkError,
      );

      final client = _FakeClient((_) => http.Response('{}', 200));
      final noToken = await LudopediaService(client: client)
          .createPlay(' ', {'id_partida': 0});
      expect(noToken.status, LudopediaStatus.unauthorized);
      expect(client.requests, isEmpty);
    });
  });

  group('token storage', () {
    test('repository round-trips and clears the token', () async {
      SharedPreferences.setMockInitialValues({});
      final repo = SettingsRepository();
      expect(await repo.getLudopediaToken(), '');
      await repo.setLudopediaToken('  tok-abc  ');
      expect(await repo.getLudopediaToken(), 'tok-abc');
      await repo.setLudopediaToken('');
      expect(await repo.getLudopediaToken(), '');
    });

    test('provider exposes and clears the token', () async {
      SharedPreferences.setMockInitialValues({
        'ludopedia_access_token': 'tok-xyz',
      });
      final provider = SettingsProvider(repository: SettingsRepository());
      await provider.loadSettings();
      expect(provider.hasLudopediaToken, isTrue);
      await provider.setLudopediaToken('');
      expect(provider.hasLudopediaToken, isFalse);
    });
  });

  group('catalog search with Ludopedia', () {
    Widget app(
      GameProvider provider,
      CatalogService catalog,
      LudopediaService ludopedia,
      String token, {
      bool? integrationsSupported,
    }) {
      final router = GoRouter(
        initialLocation: '/add-game',
        routes: [
          GoRoute(
            path: '/add-game',
            builder: (_, _) => CatalogSearchScreen(
              catalogService: catalog,
              ludopediaService: ludopedia,
              ludopediaToken: token,
              integrationsSupported: integrationsSupported,
            ),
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

    testWidgets('with token, results show and selecting adds the game', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final repo = MockGameRepository();
      final provider = GameProvider(repository: repo);
      final catalog = CatalogService(loader: () async => '[]');
      final client = _FakeClient((request) {
        if (request.url.path.endsWith('/jogos/397')) {
          return http.Response(
            jsonEncode({
              'id_jogo': 397,
              'nm_jogo': 'Catan o Jogo',
              'qt_jogadores_min': 3,
              'qt_jogadores_max': 4,
              'tempo_jogo': 90,
            }),
            200,
          );
        }
        return http.Response(_searchBody, 200);
      });
      await tester.runAsync(() => catalog.load());
      await tester.pumpWidget(
        app(provider, catalog, LudopediaService(client: client), 'tok'),
      );
      await tester.pump();

      await tester.enterText(find.byType(TextField).first, 'catan');
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump();
      await tester.pump();

      expect(client.requests, isNotEmpty, reason: 'ludopedia request');
      await tester.scrollUntilVisible(
        find.text('Na Ludopedia'),
        120,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Na Ludopedia'), findsOneWidget);
      expect(find.text('Catan o Jogo'), findsOneWidget);

      await tester.tap(find.text('Catan o Jogo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Adicionar à coleção'));
      await tester.pumpAndSettle();

      final games = await repo.getAll();
      expect(games, hasLength(1));
      expect(games.single.title, 'Catan o Jogo');
      expect(games.single.ludopediaId, 397);
      expect(games.single.minPlayers, 3);
      expect(games.single.maxPlayers, 4);
      expect(games.single.playTime, 90);
      expect(games.single.imagePath, contains('397_t.jpg'));
    });

    testWidgets('web never searches Ludopedia even with a saved token', (
      tester,
    ) async {
      final repo = MockGameRepository();
      final provider = GameProvider(repository: repo);
      final catalog = CatalogService(loader: () async => '[]');
      final client = _FakeClient((_) => http.Response(_searchBody, 200));
      await tester.runAsync(() => catalog.load());
      await tester.pumpWidget(
        app(
          provider,
          catalog,
          LudopediaService(client: client),
          'tok',
          integrationsSupported: false,
        ),
      );
      await tester.pump();
      await tester.enterText(find.byType(TextField).first, 'catan');
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump();
      expect(find.text('Na Ludopedia'), findsNothing);
      expect(client.requests, isEmpty);
    });

    testWidgets('without token, no Ludopedia section or request', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final repo = MockGameRepository();
      final provider = GameProvider(repository: repo);
      final catalog = CatalogService(loader: () async => '[]');
      final client = _FakeClient((_) => http.Response(_searchBody, 200));
      await tester.runAsync(() => catalog.load());
      await tester.pumpWidget(
        app(provider, catalog, LudopediaService(client: client), ''),
      );
      await tester.pump();
      await tester.enterText(find.byType(TextField).first, 'catan');
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump();
      expect(find.text('Na Ludopedia'), findsNothing);
      expect(client.requests, isEmpty);
    });

    testWidgets('401 shows an honest error', (tester) async {
      final repo = MockGameRepository();
      final provider = GameProvider(repository: repo);
      final catalog = CatalogService(loader: () async => '[]');
      final client = _FakeClient((_) => http.Response('{}', 401));
      await tester.runAsync(() => catalog.load());
      await tester.pumpWidget(
        app(provider, catalog, LudopediaService(client: client), 'bad'),
      );
      await tester.pump();
      await tester.enterText(find.byType(TextField).first, 'catan');
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump();
      await tester.pump();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('ludopedia-error')),
        120,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.byKey(const ValueKey('ludopedia-error')), findsOneWidget);
      expect(find.textContaining('401'), findsOneWidget);
    });
  });
}
