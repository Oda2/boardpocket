import 'dart:async';

import 'package:boardpocket/core/components/animations/animated_components.dart';
import 'package:boardpocket/core/components/profile_avatar.dart';
import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/models/player.dart';
import 'package:boardpocket/data/repositories/interfaces/game_repository_interface.dart';
import 'package:boardpocket/data/repositories/interfaces/player_repository_interface.dart';
import 'package:boardpocket/data/services/cover_search_service.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/player_provider.dart';
import 'package:boardpocket/presentation/screens/challenge_screen.dart';
import 'package:boardpocket/presentation/screens/cover_search_screen.dart';
import 'package:boardpocket/presentation/screens/finger_picker_screen.dart';
import 'package:boardpocket/presentation/screens/name_draw_screen.dart';
import 'package:boardpocket/presentation/screens/random_game_picker_screen.dart';
import 'package:boardpocket/presentation/screens/ranking_screen.dart';
import 'package:boardpocket/presentation/widgets/bottom_tab_bar.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'helpers/test_app.dart';

Game _game(
  String id, {
  int plays = 0,
  int wins = 0,
  int losses = 0,
  String? title,
}) => Game(
  id: id,
  title: title ?? 'Game $id',
  players: '2-4',
  time: '60m',
  category: 'Strategy',
  totalPlays: plays,
  wins: wins,
  losses: losses,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

class _GameRepo implements IGameRepository {
  _GameRepo(this.games, {this.fail = false});
  final List<Game> games;
  final bool fail;
  int getAllCalls = 0;

  @override
  Future<List<Game>> getAll() async {
    getAllCalls++;
    if (fail) throw Exception('db down');
    return List.of(games);
  }

  @override
  Future<Game> create(Game game) async => game;
  @override
  Future<List<Game>> search(String query) async => games;
  @override
  Future<List<Game>> getByCategory(String category) async => games;
  @override
  Future<List<String>> getCategories() async => ['Strategy'];
  @override
  Future<Game?> getById(String id) async => null;
  @override
  Future<void> update(Game game) async {}
  @override
  Future<void> delete(String id) async {}
  @override
  Future<void> recordPlay(String id, bool won, {int? durationMs}) async {}
}

class _PlayerRepo implements IPlayerRepository {
  _PlayerRepo(this.players);
  final List<Player> players;

  @override
  Future<List<Player>> getAll() async => List.of(players);
  @override
  Future<Player> create(Player player) async => player;
  @override
  Future<void> delete(String id) async {}
}

/// Search whose response the test releases manually, to reproduce a
/// late answer arriving after the user cleared the field.
class _PendingCoverService extends CoverSearchService {
  final completer = Completer<CoverSearchResult>();
  final queries = <String>[];

  @override
  Future<CoverSearchResult> search(String query, {int limit = 24}) {
    queries.add(query);
    return completer.future;
  }

  @override
  void dispose() {}
}

Widget _app(Widget home, {List<ChangeNotifierProvider> providers = const []}) {
  final app = MaterialApp(
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: const [Locale('en')],
    home: home,
  );
  if (providers.isEmpty) return app;
  return MultiProvider(providers: providers, child: app);
}

void _smallScreen(WidgetTester tester, {Size size = const Size(320, 480)}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

void main() {
  group('P1-24 RankingScreen', () {
    testWidgets('reads GameProvider, tab bar in bottomNavigationBar, '
        'lazy sliver list, no zero pie section', (tester) async {
      final games = [
        _game('top', plays: 50, wins: 50, losses: 0, title: 'Top Game'),
        for (var i = 0; i < 49; i++)
          _game('$i', plays: 49 - i, wins: 1, title: 'Filler $i'),
      ];
      final repo = _GameRepo(games);
      await tester.pumpWidget(
        _app(
          const RankingScreen(),
          providers: [
            ChangeNotifierProvider<GameProvider>(
              create: (_) => GameProvider(repository: repo),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(repo.getAllCalls, greaterThan(0));
      expect(find.text('Statistics'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // BottomTabBar is the Scaffold's bottomNavigationBar, not body.
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(scaffold.bottomNavigationBar, isA<BottomTabBar>());

      // Lazy list: slivers, and the last-ranked row is not built yet.
      expect(find.byType(CustomScrollView), findsOneWidget);
      expect(find.text('Filler 48'), findsNothing);

      // Wins-only collection: exactly one pie section, no "0%".
      final chart = tester.widget<PieChart>(find.byType(PieChart));
      expect(chart.data.sections, hasLength(1));
      expect(chart.data.sections.single.value, greaterThan(0));
      expect(find.text('0%'), findsNothing);
    });

    testWidgets('provider empty collection shows empty state', (tester) async {
      await tester.pumpWidget(
        _app(
          const RankingScreen(),
          providers: [
            ChangeNotifierProvider<GameProvider>(
              create: (_) => GameProvider(repository: _GameRepo([])),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('No games yet'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('provider failure shows error with retry', (tester) async {
      await tester.pumpWidget(
        _app(
          const RankingScreen(),
          providers: [
            ChangeNotifierProvider<GameProvider>(
              create: (_) =>
                  GameProvider(repository: _GameRepo([], fail: true)),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Something went wrong while loading.'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });

    testWidgets('both sides zero shows no pie chart', (tester) async {
      await tester.pumpWidget(
        _app(
          const RankingScreen(),
          providers: [
            ChangeNotifierProvider<GameProvider>(
              create: (_) => GameProvider(repository: _GameRepo([_game('1')])),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(PieChart), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('P1-26 CoverSearchScreen', () {
    testWidgets('clearing the field invalidates the in-flight search', (
      tester,
    ) async {
      final service = _PendingCoverService();
      await tester.pumpWidget(
        _app(CoverSearchScreen(initialQuery: 'catan', service: service)),
      );
      await tester.pump();
      expect(service.queries, ['catan']);

      // Erase the query while the response is still pending.
      await tester.enterText(find.byType(TextField), '');
      await tester.pump();
      expect(find.text('Search for a cover'), findsOneWidget);

      // The late response must not repopulate the cleared screen.
      service.completer.complete(
        const CoverSearchResult([
          CoverImageResult(
            thumbnailUrl: 'https://images.example/stale.jpg',
            imageUrl: 'https://images.example/stale.jpg',
            title: 'Stale cover',
            source: 'Openverse',
          ),
        ], usedQuery: 'catan'),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('Stale cover'), findsNothing);
      expect(find.text('Search for a cover'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('P1-28 ProfileAvatar', () {
    testWidgets('exposes name semantics and tap action', (tester) async {
      final handle = tester.ensureSemantics();
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          locale: testLocale,
          home: Scaffold(
            body: ProfileAvatar(name: 'Renato', onTap: () => tapped = true),
          ),
        ),
      );
      final semantics = tester.getSemantics(find.byType(ProfileAvatar));
      expect(semantics.label, contains('Renato'));
      await tester.tap(find.byType(ProfileAvatar));
      expect(tapped, isTrue);
      handle.dispose();
    });

    testWidgets('missing local file falls back to the initial', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          locale: testLocale,
          home: Scaffold(
            body: ProfileAvatar(
              name: 'Renato',
              imagePath: '/nonexistent/avatar.png',
            ),
          ),
        ),
      );
      await tester.pump();
      // File IO completes on the real event loop, not fake async.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump();
      expect(find.text('R'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('empty path and emoji name render a sane initial', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          locale: testLocale,
          home: Scaffold(
            body: ProfileAvatar(name: '🎲 Dice', imagePath: '  '),
          ),
        ),
      );
      expect(find.text('🎲'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('P1-27 small screens', () {
    testWidgets('ChallengeScreen scrolls instead of overflowing', (
      tester,
    ) async {
      _smallScreen(tester);
      await tester.pumpWidget(_app(const ChallengeScreen()));
      await tester.pumpAndSettle();
      expect(find.byType(SingleChildScrollView), findsOneWidget);
      expect(find.text('New Challenge'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('NameDrawScreen fits 320x480 with players', (tester) async {
      _smallScreen(tester);
      final players = [
        for (var i = 0; i < 6; i++)
          Player(id: '$i', name: 'Player $i', createdAt: DateTime(2026)),
      ];
      await tester.pumpWidget(
        _app(
          const NameDrawScreen(),
          providers: [
            ChangeNotifierProvider<PlayerProvider>(
              create: (_) => PlayerProvider(repository: _PlayerRepo(players)),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('DRAW WINNER'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('FingerPickerScreen fits portrait and landscape', (
      tester,
    ) async {
      _smallScreen(tester);
      await tester.pumpWidget(_app(const FingerPickerScreen()));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Start'), findsOneWidget);
      expect(tester.takeException(), isNull);

      tester.view.physicalSize = const Size(480, 320);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Start'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('RandomGamePickerScreen initial and result fit 320dp', (
      tester,
    ) async {
      _smallScreen(tester);
      await tester.pumpWidget(
        _app(
          const RandomGamePickerScreen(),
          providers: [
            ChangeNotifierProvider<GameProvider>(
              create: (_) => GameProvider(
                repository: _GameRepo([_game('1', title: 'Catan')]),
              ),
            ),
          ],
        ),
      );
      // PulsingCircle repeats forever: pumpAndSettle would time out.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('PICK RANDOM GAME'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('PICK RANDOM GAME'));
      // Draw animation: 20 iterations, delays 50ms..430ms (~4.8s).
      await tester.pump(const Duration(seconds: 6));
      await tester.pump();
      final card = find.byType(AnimatedResultCard);
      expect(card, findsOneWidget);
      expect(tester.getSize(card).width, lessThanOrEqualTo(272));
      expect(tester.takeException(), isNull);
    });
  });
}
