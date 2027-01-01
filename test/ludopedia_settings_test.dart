import 'dart:convert';

import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/services/ludopedia_service.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/settings_provider.dart';
import 'package:boardpocket/presentation/screens/settings_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_repositories.dart';
import 'helpers/test_app.dart';

class _FakeClient extends http.BaseClient {
  _FakeClient(this.handler, {this.delay});

  http.Response Function(http.BaseRequest request) handler;
  final Duration? delay;
  final List<http.BaseRequest> requests = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests.add(request);
    if (delay != null) await Future<void>.delayed(delay!);
    final response = handler(request);
    return http.StreamedResponse(
      Stream.value(utf8.encode(response.body)),
      response.statusCode,
      headers: {'content-type': 'application/json'},
    );
  }
}

class _SettingsRepo extends MockSettingsRepository {
  bool failToken = false;
  bool failName = false;
  bool failPlaySync = false;

  @override
  Future<void> setLudopediaToken(String value) async {
    if (failToken) throw StateError('token');
    await super.setLudopediaToken(value);
  }

  @override
  Future<void> setLudopediaPlaySyncEnabled(bool value) async {
    if (failPlaySync) throw StateError('play sync');
    await super.setLudopediaPlaySyncEnabled(value);
  }

  @override
  Future<void> setUserName(String value) async {
    if (failName) throw StateError('name');
    await super.setUserName(value);
  }
}

class _ThrowingGameRepo extends MockGameRepository {
  @override
  Future<List<Game>> getAll() async => throw StateError('db');
}

Game _game({String title = 'Catan'}) {
  final now = DateTime(2020, 1, 1);
  return Game(
    id: 'g1',
    title: title,
    players: '1',
    time: '10m',
    category: '',
    createdAt: now,
    updatedAt: now,
  );
}

Widget _app({
  required SettingsProvider settings,
  required GameProvider games,
  required LudopediaService ludopedia,
  bool? integrationsSupported,
}) {
  return wrapTestApp(
    SettingsScreen(
      key: UniqueKey(),
      ludopediaService: ludopedia,
      integrationsSupported: integrationsSupported,
    ),
    providers: (app) => MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsProvider>.value(value: settings),
        ChangeNotifierProvider<GameProvider>.value(value: games),
      ],
      child: app,
    ),
  );
}

Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  // Ludopedia options live on their own page now: Settings only has
  // the entry tile, so open it first when the target is not built.
  if (finder.evaluate().isEmpty) {
    final entry = find.byKey(const ValueKey('ludopedia-entry-tile'));
    if (entry.evaluate().isNotEmpty) {
      await tester.scrollUntilVisible(
        entry,
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(entry);
      await tester.pumpAndSettle();
    }
  }
  await tester.scrollUntilVisible(
    finder,
    240,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

ListTile _tile(WidgetTester tester, String key) {
  return tester.widget<ListTile>(
    find.descendant(
      of: find.byKey(ValueKey(key)),
      matching: find.byType(ListTile),
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('settings shows Integrations section and disables it on web', (
    tester,
  ) async {
    final repo = _SettingsRepo()..ludopediaToken = 'tok';
    final settings = SettingsProvider(repository: repo);
    await settings.loadSettings();
    final games = GameProvider(repository: MockGameRepository());
    await games.loadGames();
    final client = _FakeClient((_) => http.Response('{}', 200));

    await tester.pumpWidget(
      _app(
        settings: settings,
        games: games,
        ludopedia: LudopediaService(client: client),
        integrationsSupported: false,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Integrations'), findsOneWidget);
    await _scrollTo(tester, find.byKey(const ValueKey('ludopedia-entry-tile')));
    // Settings shows only the Ludopedia entry; options are on its page.
    expect(find.text('Not available on the web version'), findsOneWidget);
    expect(_tile(tester, 'ludopedia-entry-tile').onTap, isNull);
    expect(find.byKey(const ValueKey('ludopedia-sync-tile')), findsNothing);
    expect(
      find.byKey(const ValueKey('ludopedia-play-sync-tile')),
      findsNothing,
    );
    expect(find.byIcon(Icons.block_outlined), findsOneWidget);
    expect(repo.ludopediaPlaySyncEnabled, isFalse);

    await tester.tap(find.byKey(const ValueKey('ludopedia-entry-tile')));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(LudopediaSettingsScreen), findsNothing);
    expect(repo.ludopediaPlaySyncEnabled, isFalse);
    expect(client.requests, isEmpty);
  });

  testWidgets('web list tile has no tap and no request despite token', (
    tester,
  ) async {
    // Duplicate assertion at the widget level keeps the disabled state
    // explicit if the visual copy changes.
    final repo = _SettingsRepo()..ludopediaToken = 'tok';
    final settings = SettingsProvider(repository: repo);
    await settings.loadSettings();
    final games = GameProvider(repository: MockGameRepository());
    final client = _FakeClient((_) => http.Response('{}', 200));
    await tester.pumpWidget(
      _app(
        settings: settings,
        games: games,
        ludopedia: LudopediaService(client: client),
        integrationsSupported: false,
      ),
    );
    await tester.pumpAndSettle();
    expect(_tile(tester, 'ludopedia-entry-tile').enabled, isTrue);
    expect(_tile(tester, 'ludopedia-entry-tile').onTap, isNull);
  });

  testWidgets('sync is disabled until a token is connected', (tester) async {
    final repo = _SettingsRepo();
    final settings = SettingsProvider(repository: repo);
    await settings.loadSettings();
    final games = GameProvider(repository: MockGameRepository());
    final client = _FakeClient((_) => http.Response('{}', 200));
    await tester.pumpWidget(
      _app(
        settings: settings,
        games: games,
        ludopedia: LudopediaService(client: client),
        integrationsSupported: true,
      ),
    );
    await tester.pumpAndSettle();
    await _scrollTo(tester, find.byKey(const ValueKey('ludopedia-sync-tile')));
    expect(find.text('Connect Ludopedia to sync your games'), findsOneWidget);
    expect(_tile(tester, 'ludopedia-sync-tile').onTap, isNull);
    expect(_tile(tester, 'ludopedia-settings-tile').onTap, isNotNull);
    await _scrollTo(
      tester,
      find.byKey(const ValueKey('ludopedia-play-sync-tile')),
    );
    expect(find.text('Connect Ludopedia to share your plays'), findsOneWidget);
    expect(_tile(tester, 'ludopedia-play-sync-tile').onTap, isNull);
    expect(
      find.byKey(const ValueKey('ludopedia-play-sync-switch')),
      findsNothing,
    );
  });

  testWidgets('saving token validates via /me and fills blank user name', (
    tester,
  ) async {
    final repo = _SettingsRepo();
    final settings = SettingsProvider(repository: repo);
    await settings.loadSettings();
    final games = GameProvider(repository: MockGameRepository());
    final client = _FakeClient((request) {
      if (request.url.path == '/api/v1/me') {
        return http.Response(
          '{"id_usuario":1,"usuario":"Vegeta","thumb":"https://x/v.png"}',
          200,
        );
      }
      return http.Response('{}', 404);
    });

    await tester.pumpWidget(
      _app(
        settings: settings,
        games: games,
        ludopedia: LudopediaService(client: client),
        integrationsSupported: true,
      ),
    );
    await tester.pumpAndSettle();
    await _scrollTo(
      tester,
      find.byKey(const ValueKey('ludopedia-settings-tile')),
    );
    await tester.tap(find.byKey(const ValueKey('ludopedia-settings-tile')));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('ludopedia-token-field')),
      ' new-token ',
    );
    await tester.tap(find.byKey(const ValueKey('ludopedia-token-save')));
    await tester.pumpAndSettle();

    expect(repo.ludopediaToken, 'new-token');
    expect(repo.userName, 'Vegeta');
    expect(settings.userName, 'Vegeta');
    expect(find.byType(AlertDialog), findsNothing);
    expect(
      find.text('Connected — search also checks Ludopedia'),
      findsOneWidget,
    );
    expect(client.requests.single.url.path, '/api/v1/me');
  });

  testWidgets('saving token keeps an existing non-blank user name', (
    tester,
  ) async {
    final repo = _SettingsRepo()..userName = 'Ana';
    final settings = SettingsProvider(repository: repo);
    await settings.loadSettings();
    final games = GameProvider(repository: MockGameRepository());
    final client = _FakeClient(
      (_) => http.Response('{"id_usuario":1,"usuario":"Vegeta"}', 200),
    );
    await tester.pumpWidget(
      _app(
        settings: settings,
        games: games,
        ludopedia: LudopediaService(client: client),
        integrationsSupported: true,
      ),
    );
    await tester.pumpAndSettle();
    await _scrollTo(
      tester,
      find.byKey(const ValueKey('ludopedia-settings-tile')),
    );
    await tester.tap(find.byKey(const ValueKey('ludopedia-settings-tile')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('ludopedia-token-field')),
      'new-token',
    );
    await tester.tap(find.byKey(const ValueKey('ludopedia-token-save')));
    await tester.pumpAndSettle();
    expect(repo.ludopediaToken, 'new-token');
    expect(repo.userName, 'Ana');
  });

  testWidgets(
    'unauthorized/forbidden token shows inline error and is not saved',
    (tester) async {
      final repo = _SettingsRepo();
      final settings = SettingsProvider(repository: repo);
      await settings.loadSettings();
      final games = GameProvider(repository: MockGameRepository());
      var status = 401;
      final client = _FakeClient((_) => http.Response('{}', status));
      await tester.pumpWidget(
        _app(
          settings: settings,
          games: games,
          ludopedia: LudopediaService(client: client),
          integrationsSupported: true,
        ),
      );
      await tester.pumpAndSettle();
      await _scrollTo(
        tester,
        find.byKey(const ValueKey('ludopedia-settings-tile')),
      );
      await tester.tap(find.byKey(const ValueKey('ludopedia-settings-tile')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('ludopedia-token-field')),
        'bad',
      );
      await tester.tap(find.byKey(const ValueKey('ludopedia-token-save')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('ludopedia-token-error')),
        findsOneWidget,
      );
      expect(find.textContaining('401'), findsOneWidget);
      expect(repo.ludopediaToken, '');
      expect(find.byType(AlertDialog), findsOneWidget);

      status = 403;
      await tester.tap(find.byKey(const ValueKey('ludopedia-token-save')));
      await tester.pumpAndSettle();
      expect(find.textContaining('403'), findsOneWidget);
      expect(repo.ludopediaToken, '');
      expect(find.byType(AlertDialog), findsOneWidget);
    },
  );

  testWidgets('network failure still saves token but does not fill name', (
    tester,
  ) async {
    final repo = _SettingsRepo();
    final settings = SettingsProvider(repository: repo);
    await settings.loadSettings();
    final games = GameProvider(repository: MockGameRepository());
    final client = _FakeClient((_) => throw Exception('offline'));
    await tester.pumpWidget(
      _app(
        settings: settings,
        games: games,
        ludopedia: LudopediaService(client: client),
        integrationsSupported: true,
      ),
    );
    await tester.pumpAndSettle();
    await _scrollTo(
      tester,
      find.byKey(const ValueKey('ludopedia-settings-tile')),
    );
    await tester.tap(find.byKey(const ValueKey('ludopedia-settings-tile')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('ludopedia-token-field')),
      'tok',
    );
    await tester.tap(find.byKey(const ValueKey('ludopedia-token-save')));
    await tester.pumpAndSettle();
    expect(repo.ludopediaToken, 'tok');
    expect(repo.userName, '');
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('clearing token removes it without calling /me', (tester) async {
    final repo = _SettingsRepo()
      ..ludopediaToken = 'old'
      ..ludopediaPlaySyncEnabled = true;
    final settings = SettingsProvider(repository: repo);
    await settings.loadSettings();
    final games = GameProvider(repository: MockGameRepository());
    final client = _FakeClient((_) => http.Response('{}', 200));
    await tester.pumpWidget(
      _app(
        settings: settings,
        games: games,
        ludopedia: LudopediaService(client: client),
        integrationsSupported: true,
      ),
    );
    await tester.pumpAndSettle();
    await _scrollTo(
      tester,
      find.byKey(const ValueKey('ludopedia-settings-tile')),
    );
    await tester.tap(find.byKey(const ValueKey('ludopedia-settings-tile')));
    await tester.pumpAndSettle();
    // Saving with an empty field keeps the existing token and closes.
    await tester.tap(find.byKey(const ValueKey('ludopedia-token-save')));
    await tester.pumpAndSettle();
    expect(repo.ludopediaToken, 'old');
    expect(find.byType(AlertDialog), findsNothing);

    await tester.tap(find.byKey(const ValueKey('ludopedia-settings-tile')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('ludopedia-token-clear')));
    await tester.pumpAndSettle();
    expect(repo.ludopediaToken, '');
    expect(repo.ludopediaPlaySyncEnabled, isFalse);
    expect(settings.ludopediaPlaySyncEnabled, isFalse);
    expect(client.requests, isEmpty);
    expect(
      find.text('Not connected — tap to paste your access token'),
      findsOneWidget,
    );
  });

  testWidgets('saving token failure shows inline save error', (tester) async {
    final repo = _SettingsRepo()..failToken = true;
    final settings = SettingsProvider(repository: repo);
    await settings.loadSettings();
    final games = GameProvider(repository: MockGameRepository());
    final client = _FakeClient(
      (_) => http.Response('{"id_usuario":1,"usuario":"Vegeta"}', 200),
    );
    await tester.pumpWidget(
      _app(
        settings: settings,
        games: games,
        ludopedia: LudopediaService(client: client),
        integrationsSupported: true,
      ),
    );
    await tester.pumpAndSettle();
    await _scrollTo(
      tester,
      find.byKey(const ValueKey('ludopedia-settings-tile')),
    );
    await tester.tap(find.byKey(const ValueKey('ludopedia-settings-tile')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('ludopedia-token-field')),
      'tok',
    );
    await tester.tap(find.byKey(const ValueKey('ludopedia-token-save')));
    await tester.pumpAndSettle();
    expect(find.text('Could not save. Please try again.'), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);
  });

  testWidgets('syncing updates existing games and reports the summary', (
    tester,
  ) async {
    final repo = _SettingsRepo()..ludopediaToken = 'tok';
    final settings = SettingsProvider(repository: repo);
    await settings.loadSettings();
    final gameRepo = MockGameRepository();
    await gameRepo.create(_game());
    final games = GameProvider(repository: gameRepo);
    await games.loadGames();
    final client = _FakeClient((request) {
      if (request.url.path == '/api/v1/jogos') {
        return http.Response(
          jsonEncode({
            'jogos': [
              {'id_jogo': 397, 'nm_jogo': 'Catan'},
            ],
            'total': 1,
          }),
          200,
        );
      }
      return http.Response(
        jsonEncode({
          'id_jogo': 397,
          'nm_jogo': 'Catan',
          'thumb': 'https://img/397.jpg',
          'qt_jogadores_min': 3,
          'qt_jogadores_max': 4,
          'vl_tempo_jogo': 90,
          'comunidade': {'vl_complexidade': '3.00'},
        }),
        200,
      );
    }, delay: const Duration(milliseconds: 50));
    await tester.pumpWidget(
      _app(
        settings: settings,
        games: games,
        ludopedia: LudopediaService(client: client),
        integrationsSupported: true,
      ),
    );
    await tester.pumpAndSettle();
    await _scrollTo(tester, find.byKey(const ValueKey('ludopedia-sync-tile')));
    expect(
      find.text(
        'Update covers, player count, play time and complexity of your games',
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('ludopedia-sync-tile')));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pumpAndSettle();

    expect(find.textContaining('1 updated'), findsOneWidget);
    final updated = (await gameRepo.getAll()).single;
    expect(updated.imagePath, 'https://img/397.jpg');
    expect(updated.players, '3-4');
    expect(updated.time, '90m');
    expect(updated.complexity, 3.0);
    expect(updated.difficulty, 3);
  });

  testWidgets('sync error statuses show honest messages', (tester) async {
    final scenarios = <(http.Response Function(http.BaseRequest), String)>[
      ((_) => http.Response('{}', 401), '401'),
      ((_) => http.Response('{}', 403), '403'),
      ((_) => http.Response('{}', 500), 'Could not reach Ludopedia'),
      ((_) => http.Response('not json', 200), 'unexpected format'),
    ];
    for (final (handler, expected) in scenarios) {
      // Fresh navigator per scenario (Ludopedia page is pushed).
      await tester.pumpWidget(const SizedBox());
      final repo = _SettingsRepo()..ludopediaToken = 'tok';
      final settings = SettingsProvider(repository: repo);
      await settings.loadSettings();
      final gameRepo = MockGameRepository();
      await gameRepo.create(_game());
      final games = GameProvider(repository: gameRepo);
      await games.loadGames();
      final client = _FakeClient(handler);
      await tester.pumpWidget(
        _app(
          settings: settings,
          games: games,
          ludopedia: LudopediaService(client: client),
          integrationsSupported: true,
        ),
      );
      await tester.pumpAndSettle();
      await _scrollTo(
        tester,
        find.byKey(const ValueKey('ludopedia-sync-tile')),
      );
      await tester.tap(find.byKey(const ValueKey('ludopedia-sync-tile')));
      await tester.pumpAndSettle();
      expect(find.textContaining(expected), findsOneWidget);
      // Dismiss the snackbar before the next scenario.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('sync persistence failure shows save error snackbar', (
    tester,
  ) async {
    final repo = _SettingsRepo()..ludopediaToken = 'tok';
    final settings = SettingsProvider(repository: repo);
    await settings.loadSettings();
    final games = GameProvider(repository: _ThrowingGameRepo());
    final client = _FakeClient((_) => http.Response('{}', 200));
    await tester.pumpWidget(
      _app(
        settings: settings,
        games: games,
        ludopedia: LudopediaService(client: client),
        integrationsSupported: true,
      ),
    );
    await tester.pumpAndSettle();
    await _scrollTo(tester, find.byKey(const ValueKey('ludopedia-sync-tile')));
    await tester.tap(find.byKey(const ValueKey('ludopedia-sync-tile')));
    await tester.pumpAndSettle();
    expect(find.text('Could not save. Please try again.'), findsOneWidget);
  });

  testWidgets('play sharing is opt-in and toggles only on explicit action', (
    tester,
  ) async {
    final repo = _SettingsRepo()..ludopediaToken = 'tok';
    final settings = SettingsProvider(repository: repo);
    await settings.loadSettings();
    final games = GameProvider(repository: MockGameRepository());
    final client = _FakeClient((_) => http.Response('{}', 200));
    await tester.pumpWidget(
      _app(
        settings: settings,
        games: games,
        ludopedia: LudopediaService(client: client),
        integrationsSupported: true,
      ),
    );
    await tester.pumpAndSettle();
    await _scrollTo(
      tester,
      find.byKey(const ValueKey('ludopedia-play-sync-tile')),
    );

    expect(
      find.text('Send recorded plays to Ludopedia automatically'),
      findsOneWidget,
    );
    expect(_tile(tester, 'ludopedia-play-sync-tile').onTap, isNotNull);
    var toggle = tester.widget<Switch>(
      find.byKey(const ValueKey('ludopedia-play-sync-switch')),
    );
    expect(toggle.value, isFalse);
    expect(repo.ludopediaPlaySyncEnabled, isFalse);

    await tester.tap(find.byKey(const ValueKey('ludopedia-play-sync-switch')));
    await tester.pumpAndSettle();
    expect(repo.ludopediaPlaySyncEnabled, isTrue);
    expect(settings.ludopediaPlaySyncEnabled, isTrue);
    toggle = tester.widget<Switch>(
      find.byKey(const ValueKey('ludopedia-play-sync-switch')),
    );
    expect(toggle.value, isTrue);

    await tester.tap(find.byKey(const ValueKey('ludopedia-play-sync-tile')));
    await tester.pumpAndSettle();
    expect(repo.ludopediaPlaySyncEnabled, isFalse);
    expect(settings.ludopediaPlaySyncEnabled, isFalse);
    expect(client.requests, isEmpty);
  });

  testWidgets('play sharing toggle failure reverts and shows save error', (
    tester,
  ) async {
    final repo = _SettingsRepo()
      ..ludopediaToken = 'tok'
      ..failPlaySync = true;
    final settings = SettingsProvider(repository: repo);
    await settings.loadSettings();
    final games = GameProvider(repository: MockGameRepository());
    final client = _FakeClient((_) => http.Response('{}', 200));
    await tester.pumpWidget(
      _app(
        settings: settings,
        games: games,
        ludopedia: LudopediaService(client: client),
        integrationsSupported: true,
      ),
    );
    await tester.pumpAndSettle();
    await _scrollTo(
      tester,
      find.byKey(const ValueKey('ludopedia-play-sync-tile')),
    );
    await tester.tap(find.byKey(const ValueKey('ludopedia-play-sync-switch')));
    await tester.pumpAndSettle();

    expect(repo.ludopediaPlaySyncEnabled, isFalse);
    expect(settings.ludopediaPlaySyncEnabled, isFalse);
    final toggle = tester.widget<Switch>(
      find.byKey(const ValueKey('ludopedia-play-sync-switch')),
    );
    expect(toggle.value, isFalse);
    expect(find.text('Could not save. Please try again.'), findsOneWidget);
  });
}
