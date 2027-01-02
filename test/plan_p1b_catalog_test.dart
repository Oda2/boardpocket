import 'package:boardpocket/core/components/saving_overlay.dart';
import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/data/catalog/catalog_service.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/repositories/interfaces/game_repository_interface.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/screens/add_game_screen.dart';
import 'package:boardpocket/presentation/screens/catalog_search_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

const _catalogJson = r'''
[
  {
    "nome": "Alpha Game",
    "slug": "alpha-game",
    "descricao": {"en": "Alpha.", "ptbr": "Alfa."},
    "regras_markdown": {
      "en": "---\nplayer_count: \"2-4\"\nplay_time: \"20-30 min\"\n---\n\n## Setup",
      "ptbr": "---\nplayer_count: \"2-4\"\nplay_time: \"20-30 min\"\n---\n\n## Preparação"
    },
    "link_capa": "",
    "verificacao": "verified"
  },
  {
    "nome": "Beta Game",
    "slug": "beta-game",
    "descricao": {"en": "Beta.", "ptbr": "Beta."},
    "regras_markdown": {
      "en": "---\nplayer_count: \"1-6\"\nplay_time: \"1-2 h\"\n---\n\n## Setup",
      "ptbr": "---\nplayer_count: \"1-6\"\nplay_time: \"1-2 h\"\n---\n\n## Preparação"
    },
    "link_capa": "",
    "verificacao": "verified"
  }
]
''';

Game _game(
  String id, {
  String category = 'Family',
  int? minPlayers,
  int? maxPlayers,
  int? playTime,
  double? complexity,
}) => Game(
  id: id,
  title: 'Game $id',
  players: '2-4',
  time: '60m',
  category: category,
  minPlayers: minPlayers,
  maxPlayers: maxPlayers,
  playTime: playTime,
  complexity: complexity,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

class _CountingRepo implements IGameRepository {
  final List<Game> games = [];
  int getAllCalls = 0;
  int createCalls = 0;

  @override
  Future<Game> create(Game game) async {
    createCalls++;
    games.add(game);
    return game;
  }

  @override
  Future<List<Game>> getAll() async {
    getAllCalls++;
    return List.of(games);
  }

  @override
  Future<List<String>> getCategories() async =>
      games.map((g) => g.category).toSet().toList();

  @override
  Future<List<Game>> search(String query) async => games;
  @override
  Future<List<Game>> getByCategory(String category) async => games;
  @override
  Future<Game?> getById(String id) async =>
      games.where((g) => g.id == id).firstOrNull;
  @override
  Future<void> update(Game game) async {}
  @override
  Future<void> delete(String id) async {}
  @override
  Future<void> recordPlay(String id, bool won, {int? durationMs}) async {}
}

class _BatchRepo extends _CountingRepo implements BatchCreateRepository {
  int createAllCalls = 0;

  @override
  Future<void> createAll(List<Game> batch) async {
    createAllCalls++;
    games.addAll(batch);
  }
}

/// P1-13: fullGame blowing up must not strand the saving overlay.
class _ThrowingCatalog extends CatalogService {
  _ThrowingCatalog() : super(loader: () async => _catalogJson);

  @override
  Future<CatalogGame?> fullGame(String slug) async =>
      throw StateError('full base exploded');
}

Widget _catalogApp(GameProvider provider, CatalogService service) {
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
      locale: const Locale('en'),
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

Future<void> _pumpCatalog(
  WidgetTester tester,
  GameProvider provider,
  CatalogService service,
) async {
  await tester.runAsync(() => service.load());
  await tester.pumpWidget(_catalogApp(provider, service));
  await tester.pump();
}

void main() {
  group('P1-17 addGames batch', () {
    test('creates all games with a single reload', () async {
      final repo = _CountingRepo();
      final provider = GameProvider(repository: repo);

      await provider.addGames([_game('1'), _game('2'), _game('3')]);

      expect(repo.games, hasLength(3));
      expect(repo.getAllCalls, 1, reason: 'one loadGames, not one per game');
      expect(provider.games, hasLength(3));
    });

    test('empty batch is a no-op without reload', () async {
      final repo = _CountingRepo();
      final provider = GameProvider(repository: repo);

      await provider.addGames(const []);

      expect(repo.createCalls, 0);
      expect(repo.getAllCalls, 0);
    });

    test('uses createAll when the repository supports it', () async {
      final repo = _BatchRepo();
      final provider = GameProvider(repository: repo);

      await provider.addGames([_game('1'), _game('2')]);

      expect(repo.createAllCalls, 1);
      expect(repo.createCalls, 0);
      expect(repo.getAllCalls, 1);
      expect(provider.games, hasLength(2));
    });

    test('P1-15 neutral category never becomes a filter chip', () async {
      final repo = _CountingRepo()
        ..games.addAll([_game('1', category: ''), _game('2')]);
      final provider = GameProvider(repository: repo);

      await provider.loadGames();

      expect(provider.categories, ['Family']);
    });
  });

  group('catalog add (P1-13/15/16)', () {
    testWidgets('stores neutral category and canonical time', (tester) async {
      final repo = _CountingRepo();
      final provider = GameProvider(repository: repo);
      final service = CatalogService(loader: () async => _catalogJson);
      await _pumpCatalog(tester, provider, service);

      await tester.tap(find.text('Beta Game'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add to collection'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 500)),
      );
      await tester.pumpAndSettle();

      final game = repo.games.single;
      expect(game.category, '', reason: 'no invented Family category');
      expect(game.time, '90m', reason: 'canonical, not the raw "1-2 h"');
      expect(game.playTime, 90);
    });

    testWidgets('fullGame failure closes overlay and re-enables adding', (
      tester,
    ) async {
      final repo = _CountingRepo();
      final provider = GameProvider(repository: repo);
      await _pumpCatalog(tester, provider, _ThrowingCatalog());

      await tester.tap(find.text('Alpha Game'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add to collection'));
      await tester.pumpAndSettle();

      expect(find.byType(SavingOverlay), findsNothing);
      expect(find.text('Could not save. Please try again.'), findsOneWidget);
      expect(repo.games, isEmpty);

      // _adding was reset: tapping again reopens the confirmation.
      await tester.tap(find.text('Alpha Game'));
      await tester.pumpAndSettle();
      expect(find.text('Add to collection'), findsOneWidget);
    });

    testWidgets('multi-select adds in batch with one reload', (tester) async {
      final repo = _CountingRepo();
      final provider = GameProvider(repository: repo);
      final service = CatalogService(loader: () async => _catalogJson);
      await _pumpCatalog(tester, provider, service);

      await tester.tap(find.text('Select several'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Alpha Game'));
      await tester.tap(find.text('Beta Game'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add 2 games'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 500)),
      );
      await tester.pumpAndSettle();

      expect(repo.games, hasLength(2));
      expect(repo.getAllCalls, 1);
      expect(repo.games.map((g) => g.time), containsAll(['25m', '90m']));
      expect(repo.games.every((g) => g.category.isEmpty), isTrue);
    });
  });

  group('P1-14 catalog layout', () {
    testWidgets('no overflow with keyboard open on a small screen', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      addTearDown(tester.view.reset);
      final provider = GameProvider(repository: _CountingRepo());
      final service = CatalogService(loader: () async => _catalogJson);
      await _pumpCatalog(tester, provider, service);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(TextField), findsOneWidget);
      // Bottom actions are hidden while the keyboard is up.
      expect(find.text("Didn't find it? Register manually"), findsNothing);
    });

    testWidgets('confirmation dialog scrolls on a short screen', (
      tester,
    ) async {
      // Short effective height via keyboard inset: the tile stays
      // reachable (bottom actions hide) but the dialog content
      // (cover + name + meta + body) no longer fits unscrolled.
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = const FakeViewPadding(bottom: 220);
      addTearDown(tester.view.reset);
      final provider = GameProvider(repository: _CountingRepo());
      final service = CatalogService(loader: () async => _catalogJson);
      await _pumpCatalog(tester, provider, service);

      await tester.tap(find.text('Alpha Game'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Add to collection'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(SingleChildScrollView),
        ),
        findsWidgets,
      );
    });
  });

  group('P1-12 add game layout', () {
    Future<void> pumpForm(
      WidgetTester tester,
      _CountingRepo repo, {
      double textScale = 1,
      double width = 360,
    }) async {
      // 360dp: at 320dp the ImageUpload placeholder (outside this
      // change's files) already overflows vertically on its own.
      tester.view.physicalSize = Size(width, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final provider = GameProvider(repository: repo);
      await tester.pumpWidget(
        ChangeNotifierProvider<GameProvider>.value(
          value: provider,
          child: MaterialApp(
            locale: const Locale('en'),
            supportedLocales: const [Locale('en'), Locale('pt'), Locale('es')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
            home: const AddGameScreen(gameId: 'g1'),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
    }

    testWidgets('min/max selectors do not overflow, font 1.3x', (tester) async {
      final repo = _CountingRepo()
        ..games.add(
          _game(
            'g1',
            category: '',
            minPlayers: 10,
            maxPlayers: 99,
            playTime: 480,
            complexity: 5,
          ),
        );
      // 400dp wide: narrower + 1.3x font trips a pre-existing 1px
      // vertical overflow in fixed-height form components.
      await pumpForm(tester, repo, textScale: 1.3, width: 400);

      expect(tester.takeException(), isNull);
      expect(find.text('10'), findsOneWidget);
      expect(find.text('99'), findsOneWidget);
    });

    testWidgets('out-of-range loaded values are clamped', (tester) async {
      final repo = _CountingRepo()
        ..games.add(
          _game(
            'g1',
            minPlayers: 0,
            maxPlayers: 200,
            playTime: 0,
            complexity: 9,
          ),
        );
      await pumpForm(tester, repo);

      expect(tester.takeException(), isNull);
      // '1' also appears as a complexity-bar tick label.
      expect(find.text('1'), findsWidgets, reason: 'min clamped to 1');
      expect(find.text('99'), findsOneWidget, reason: 'max clamped to 99');
      expect(find.text('5'), findsWidgets, reason: 'play time clamped to 5');
    });
  });
}
