import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/data/models/models.dart';
import 'package:boardpocket/data/repositories/interfaces/game_repository_interface.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/screens/collection_screen.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'helpers/fake_repositories.dart';

class _HistoryRepo extends MockGameRepository implements PlayHistoryRepository {
  final List<PlayRecord> records;
  _HistoryRepo(this.records);

  @override
  Future<List<PlayRecord>> getPlayHistory(String gameId) async =>
      records.where((r) => r.gameId == gameId).toList();

  @override
  Future<void> deletePlayRecord(String gameId, PlayRecord record) async {}
}

Game _game(String id, {DateTime? lastPlayed}) => Game(
  id: id,
  title: 'Game $id',
  players: '2-4',
  time: '60 min',
  category: 'Family',
  lastPlayed: lastPlayed,
  createdAt: DateTime(2026, 1, 1),
  updatedAt: DateTime(2026, 1, 1),
);

PlayRecord _record(String gameId, DateTime at, {bool won = false}) =>
    PlayRecord(
      id: '$gameId-${at.microsecondsSinceEpoch}',
      gameId: gameId,
      won: won,
      playedAt: at,
    );

void main() {
  group('groupRecentByDay', () {
    test('aggregates one entry per game per day with wins', () {
      final games = [_game('a'), _game('b')];
      final today = DateTime(2026, 12, 20, 19);
      final records = [
        _record('a', today, won: true),
        _record('a', today.add(const Duration(hours: 1))),
        _record('a', today.add(const Duration(hours: 2)), won: true),
        _record('b', today.add(const Duration(minutes: 30))),
        _record('a', DateTime(2026, 12, 19, 20), won: true),
      ];
      final groups = groupRecentByDay(games, records);
      expect(groups.length, 2);
      expect(groups.first.day, DateTime(2026, 12, 20));
      final a = groups.first.entries.firstWhere((e) => e.game.id == 'a');
      expect(a.plays, 3);
      expect(a.wins, 2);
      expect(groups.first.entries.length, 2);
      expect(groups.first.totalPlays, 4);
      expect(groups.last.entries.single.plays, 1);
    });

    test('legacy game without records appears once without count', () {
      final legacy = _game('old', lastPlayed: DateTime(2026, 12, 18, 21));
      final groups = groupRecentByDay([legacy], const []);
      expect(groups.single.entries.single.plays, isNull);
      expect(groups.single.day, DateTime(2026, 12, 18));
    });

    test('records for unknown games are ignored, newest day first', () {
      final groups = groupRecentByDay(
        [_game('a')],
        [
          _record('ghost', DateTime(2026, 12, 20)),
          _record('a', DateTime(2026, 12, 17)),
          _record('a', DateTime(2026, 12, 20)),
        ],
      );
      expect(groups.map((g) => g.day.day), [20, 17]);
    });
  });

  test('day aggregate label localized with plurals', () {
    final pt = AppLocalizations(const Locale('pt'));
    expect(pt.dayPlaysLabel(3, 2), '3 partidas, 2 vitórias');
    expect(pt.dayPlaysLabel(1, 1), '1 partida, 1 vitória');
    final en = AppLocalizations(const Locale('en'));
    expect(en.dayPlaysLabel(3, 2), '3 plays, 2 wins');
    final es = AppLocalizations(const Locale('es'));
    expect(es.showMoreDays, 'Mostrar más días');
  });

  testWidgets('coleção agrupa por dia e Ver tudo expande dias', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    // Anchor at local noon so "today" and "one hour earlier" always fall
    // on the same calendar day; using DateTime.now() made the test fail
    // when CI ran between 00:00 and 01:00.
    final clock = DateTime.now();
    final now = DateTime(clock.year, clock.month, clock.day, 12);
    final games = [
      _game('a', lastPlayed: now),
      for (var d = 1; d <= 9; d++)
        _game('g$d', lastPlayed: now.subtract(Duration(days: d))),
    ];
    final records = [
      _record('a', now, won: true),
      _record('a', now.subtract(const Duration(hours: 1))),
      for (var d = 1; d <= 9; d++)
        _record('g$d', now.subtract(Duration(days: d))),
    ];
    final repo = _HistoryRepo(records);
    for (final g in games) {
      await repo.create(g);
    }
    final provider = GameProvider(repository: repo);
    await provider.loadGames();
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const CollectionScreen()),
        GoRoute(
          path: '/game-detail/:id',
          builder: (_, state) =>
              Scaffold(body: Text('detail-${state.pathParameters['id']}')),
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
    await tester.pumpAndSettle();
    // The "Na mesa hoje" hero opens the screen (mockup), so the
    // recent-by-day section starts below the fold: scroll to it.
    await tester.scrollUntilVisible(
      find.text('Jogados recentemente'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    // Compact rail: no day-group headers on the home; the grouped
    // history lives behind Ver tudo.
    expect(find.byKey(const ValueKey('recent-rail')), findsOneWidget);
    expect(find.text('Hoje'), findsNothing);
    expect(find.text('2 partidas, 1 vitória'), findsOneWidget);
    await tester.tap(find.text('Ver tudo').last);
    await tester.pumpAndSettle();
    expect(find.text('Hoje'), findsOneWidget);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Mostrar mais dias'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Mostrar mais dias'), findsOneWidget);
    await tester.tap(find.text('Mostrar mais dias'));
    await tester.pumpAndSettle();
    expect(find.text('Mostrar mais dias'), findsNothing);
  });
}
