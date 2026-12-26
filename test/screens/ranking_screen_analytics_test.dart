import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/models/play_record.dart';
import 'package:boardpocket/data/repositories/interfaces/game_repository_interface.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/screens/ranking_screen.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:cupertino_ui/cupertino_ui.dart';

Game _game(
  String id,
  String title, {
  String category = 'Strategy',
  int plays = 0,
  int wins = 0,
  int losses = 0,
  bool isOwned = true,
  DateTime? lastPlayed,
}) => Game(
  id: id,
  title: title,
  players: '2-4',
  time: '60m',
  category: category,
  totalPlays: plays,
  wins: wins,
  losses: losses,
  isOwned: isOwned,
  lastPlayed: lastPlayed,
  createdAt: DateTime(2026, 1, 1),
  updatedAt: DateTime(2026, 1, 1),
);

PlayRecord _record(
  String id,
  String gameId,
  DateTime at, {
  bool won = false,
  bool recorded = true,
  int? durationMs,
}) => PlayRecord(
  id: id,
  gameId: gameId,
  won: won,
  playedAt: at,
  durationMs: durationMs,
  outcomeRecorded: recorded,
);

class _AnalyticsRepo implements IGameRepository, BatchPlayHistoryRepository {
  _AnalyticsRepo(this.games, this.records);
  final List<Game> games;
  final List<PlayRecord> records;

  @override
  Future<List<Game>> getAll() async => List.of(games);
  @override
  Future<List<PlayRecord>> getAllPlayHistory() async => List.of(records);
  @override
  Future<List<String>> getCategories() async =>
      games.map((game) => game.category).toSet().toList();
  @override
  Future<Game?> getById(String id) async =>
      games.where((game) => game.id == id).firstOrNull;
  @override
  Future<List<Game>> search(String query) async => List.of(games);
  @override
  Future<List<Game>> getByCategory(String category) async => List.of(games);
  @override
  Future<Game> create(Game game) async => game;
  @override
  Future<void> update(Game game) async {}
  @override
  Future<void> delete(String id) async {}
  @override
  Future<void> recordPlay(String id, bool won, {int? durationMs}) async {}
}

class _SingleHistoryRepo implements IGameRepository, PlayHistoryRepository {
  _SingleHistoryRepo(this.games, this.records);
  final List<Game> games;
  final List<PlayRecord> records;

  @override
  Future<List<Game>> getAll() async => List.of(games);
  @override
  Future<List<PlayRecord>> getPlayHistory(String gameId) async =>
      records.where((record) => record.gameId == gameId).toList();
  @override
  Future<void> deletePlayRecord(String gameId, PlayRecord record) async {}
  @override
  Future<List<String>> getCategories() async => const ['Strategy'];
  @override
  Future<Game?> getById(String id) async =>
      games.where((game) => game.id == id).firstOrNull;
  @override
  Future<List<Game>> search(String query) async => List.of(games);
  @override
  Future<List<Game>> getByCategory(String category) async => List.of(games);
  @override
  Future<Game> create(Game game) async => game;
  @override
  Future<void> update(Game game) async {}
  @override
  Future<void> delete(String id) async {}
  @override
  Future<void> recordPlay(String id, bool won, {int? durationMs}) async {}
}

Widget _app(Widget home, {Locale locale = const Locale('en')}) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: const [Locale('en'), Locale('pt'), Locale('es')],
    home: home,
  );
}

void _narrowPhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(320, 568);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = 1.3;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets('shows complete ranking analytics with dated history', (
    tester,
  ) async {
    final now = DateTime.now();
    final games = [
      _game(
        'g1',
        'Catan',
        plays: 5,
        wins: 3,
        losses: 1,
        lastPlayed: now.subtract(const Duration(hours: 2)),
      ),
      _game(
        'g2',
        'Wingspan',
        category: '',
        plays: 3,
        wins: 1,
        losses: 1,
        isOwned: false,
        lastPlayed: now.subtract(const Duration(days: 1)),
      ),
    ];
    final records = [
      _record(
        'r1',
        'g1',
        now.subtract(const Duration(days: 1, hours: 1)),
        won: true,
        durationMs: 3600000,
      ),
      _record(
        'r2',
        'g1',
        now.subtract(const Duration(days: 2)),
        durationMs: 1800000,
      ),
      _record('r3', 'g1', now.subtract(const Duration(days: 3)), won: true),
      _record(
        'r4',
        'g1',
        now.subtract(const Duration(hours: 3)),
        recorded: false,
        durationMs: 600000,
      ),
      _record(
        'r5',
        'g2',
        now.subtract(const Duration(days: 1)),
        won: true,
        durationMs: 900000,
      ),
    ];

    await tester.pumpWidget(
      _app(RankingScreen(repository: _AnalyticsRepo(games, records))),
    );
    await tester.pumpAndSettle();

    expect(find.text('Performance'), findsOneWidget);
    expect(find.text('Highlights'), findsOneWidget);
    expect(find.text('Statistics'), findsOneWidget);
    expect(find.text('Activity'), findsOneWidget);
    expect(find.text('By category'), findsOneWidget);
    expect(find.text('Best win rate (3+ games)'), findsOneWidget);
    expect(find.text('Neutral plays'), findsWidgets);
    expect(find.text('No category'), findsOneWidget);
    expect(find.textContaining('Outside collection'), findsWidgets);
    expect(find.textContaining('in the last 14 days'), findsOneWidget);
    expect(find.byType(PieChart), findsOneWidget);
    expect(find.byType(BarChart), findsOneWidget);
    expect(find.text('Catan'), findsWidgets);
    expect(find.text('Wingspan'), findsWidgets);

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('ranking-game-g2')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Last played'), findsWidgets);
    expect(find.textContaining('Outside collection'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('analytics fits a narrow phone with large text', (tester) async {
    _narrowPhone(tester);
    final now = DateTime.now();
    final games = [
      _game('owned', 'Catan', plays: 12, wins: 7, losses: 4, lastPlayed: now),
      _game(
        'outside',
        'Wingspan',
        category: '',
        plays: 8,
        wins: 3,
        losses: 3,
        isOwned: false,
        lastPlayed: now.subtract(const Duration(days: 1)),
      ),
      _game('zero', 'Azul', category: 'Family'),
    ];
    final records = [
      for (var i = 0; i < 12; i++)
        _record(
          'r$i',
          'owned',
          now.subtract(Duration(days: i % 5, hours: i)),
          won: i.isEven,
          durationMs: 1200000 + i * 60000,
        ),
      for (var i = 0; i < 8; i++)
        _record(
          'o$i',
          'outside',
          now.subtract(Duration(days: 1, hours: i)),
          won: i < 3,
        ),
    ];

    await tester.pumpWidget(
      _app(
        RankingScreen(repository: _AnalyticsRepo(games, records)),
        locale: const Locale('pt'),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.scrollUntilVisible(
      find.text('Ranking de Jogos'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('ranking-game-zero')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('ranking-game-zero')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('loads records from a single-history repository and refreshes', (
    tester,
  ) async {
    final now = DateTime.now();
    final repo = _SingleHistoryRepo(
      [_game('g1', 'Azul', plays: 2, wins: 1, losses: 1, lastPlayed: now)],
      [
        _record('r1', 'g1', now, won: true),
        _record('r2', 'g1', now.subtract(const Duration(hours: 1))),
      ],
    );

    await tester.pumpWidget(_app(RankingScreen(repository: repo)));
    await tester.pumpAndSettle();

    expect(find.byType(BarChart), findsOneWidget);
    expect(find.text('Current streak'), findsOneWidget);
    expect(find.text('1 win'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byIcon(Icons.refresh));
    await tester.pumpAndSettle();
    expect(find.byType(BarChart), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('provider path includes outside-collection games and records', (
    tester,
  ) async {
    final now = DateTime.now();
    final repo = _AnalyticsRepo(
      [
        _game(
          'outside',
          'Wingspan',
          category: '',
          plays: 1,
          isOwned: false,
          lastPlayed: now,
        ),
      ],
      [_record('r1', 'outside', now, recorded: false)],
    );

    await tester.pumpWidget(
      _app(
        ChangeNotifierProvider<GameProvider>(
          create: (_) => GameProvider(repository: repo),
          child: const RankingScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No games yet'), findsNothing);
    expect(find.textContaining('Outside collection'), findsWidgets);
    expect(find.byType(BarChart), findsOneWidget);
    final chart = tester.widget<PieChart>(find.byType(PieChart));
    expect(chart.data.sections, hasLength(1));
    expect(chart.data.sections.single.value, 1);
    expect(tester.takeException(), isNull);
  });
}
