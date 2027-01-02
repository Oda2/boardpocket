import 'package:boardpocket/data/database/database_helper.dart';
import 'package:boardpocket/data/database/web_database.dart';
import 'package:boardpocket/data/models/player.dart';
import 'package:boardpocket/data/models/score_rule.dart';
import 'package:boardpocket/data/models/score_session.dart';
import 'package:boardpocket/data/repositories/interfaces/player_repository_interface.dart';
import 'package:boardpocket/data/repositories/score_repository.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/player_provider.dart';
import 'package:boardpocket/presentation/providers/score_provider.dart';
import 'package:boardpocket/presentation/screens/score_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_repositories.dart';
import 'helpers/test_app.dart';

class _FakePlayers implements IPlayerRepository {
  final List<Player> items;
  _FakePlayers(this.items);
  @override
  Future<Player> create(Player player) async {
    items.add(player);
    return player;
  }

  @override
  Future<List<Player>> getAll() async => items;
  @override
  Future<void> delete(String id) async => items.removeWhere((p) => p.id == id);
}

void _narrowPhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(320, 568);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = 1.3;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<ScoreRepository> _seedSession({
  required ScoreRule rule,
  List<Map<String, int>> rounds = const [],
}) async {
  final repo = ScoreRepository(
    databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
  );
  await repo.createSession(
    ScoreSession(
      id: 's1',
      gameTitle: 'Catan',
      targetScore: 200,
      scoringRule: rule,
      startedAt: DateTime(2026),
    ),
    const [
      ScoreSessionPlayer(
        sessionId: 's1',
        playerId: 'a',
        playerName: 'Ana',
        seatOrder: 0,
      ),
      ScoreSessionPlayer(
        sessionId: 's1',
        playerId: 'b',
        playerName: 'Beto',
        seatOrder: 1,
      ),
    ],
  );
  for (final round in rounds) {
    await repo.addRound('s1', round);
  }
  return repo;
}

Future<void> _pumpScoreScreen(
  WidgetTester tester, {
  ScoreProvider? scoreProvider,
}) async {
  final players = [
    Player(id: 'a', name: 'Ana', createdAt: DateTime(2026)),
    Player(id: 'b', name: 'Beto', createdAt: DateTime(2026)),
  ];
  await pumpTestApp(
    tester,
    const ScoreScreen(),
    locale: const Locale('pt'),
    providers: (app) => MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => PlayerProvider(repository: _FakePlayers(players)),
        ),
        ChangeNotifierProvider(
          create: (_) => GameProvider(repository: MockGameRepository()),
        ),
        if (scoreProvider != null)
          ChangeNotifierProvider<ScoreProvider>.value(value: scoreProvider)
        else
          ChangeNotifierProvider(
            create: (_) => ScoreProvider(
              repository: ScoreRepository(
                databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
              ),
            ),
          ),
      ],
      child: app,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('narrow setup screen and catan rule selector do not overflow', (
    tester,
  ) async {
    _narrowPhone(tester);
    await _pumpScoreScreen(tester);
    expect(tester.takeException(), isNull);

    // Wizard: pick both people, then the game/mode step holds the
    // scoring-rule selector.
    await tester.scrollUntilVisible(
      find.text('Ana'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Ana'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ana'));
    await tester.scrollUntilVisible(
      find.text('Beto'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Beto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Beto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // The Catan rule chip only appears once the game is Catan.
    final gameField = find.byType(TextField, skipOffstage: false).first;
    await tester.ensureVisible(gameField);
    await tester.pumpAndSettle();
    await tester.enterText(gameField, 'Catan');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('score-personalized-card')),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('score-personalized-card')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.drag(find.byType(ListView).first, const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.text('Continuar'), findsOneWidget);
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('score-rule-catan')),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    expect(find.text('Começar'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Ordem da mesa'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Ordem da mesa'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'narrow board, analysis toggle, round entry and target dialog fit',
    (tester) async {
      _narrowPhone(tester);
      final repo = await _seedSession(
        rule: ScoreRule.standard,
        rounds: const [
          {'a': 120, 'b': 80},
        ],
      );
      final scoreProvider = ScoreProvider(repository: repo);
      await scoreProvider.open('s1');
      await _pumpScoreScreen(tester, scoreProvider: scoreProvider);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Análise por rodada'));
      await tester.pumpAndSettle();
      expect(find.text('Análise por rodada'), findsWidgets);
      expect(tester.takeException(), isNull);

      await tester.tap(
        find.descendant(
          of: find.byType(SegmentedButton<bool>),
          matching: find.text('Placar'),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Lançar rodada'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.enterText(find.byType(TextField).first, '90');
      await tester.enterText(find.byType(TextField).last, '130');
      await tester.ensureVisible(find.text('Lançar rodada').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lançar rodada').last);
      await tester.pumpAndSettle();

      // Both players hit 210: the tie dialog offers the three choices
      // and still fits a narrow phone without overflow.
      expect(find.text('Empate no objetivo!'), findsOneWidget);
      expect(find.byKey(const ValueKey('score-tie-random')), findsOneWidget);
      expect(find.byKey(const ValueKey('score-tie-continue')), findsOneWidget);
      expect(find.byKey(const ValueKey('score-tie-end')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const ValueKey('score-tie-end')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Ana', findRichText: true), findsWidgets);
    },
  );

  testWidgets('narrow round entry calculator, percentage hint and help fit', (
    tester,
  ) async {
    _narrowPhone(tester);
    final repo = await _seedSession(rule: ScoreRule.standard);
    final scoreProvider = ScoreProvider(repository: repo);
    await scoreProvider.open('s1');
    await _pumpScoreScreen(tester, scoreProvider: scoreProvider);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Lançar rodada'));
    await tester.pumpAndSettle();
    final toggle = find.byKey(const ValueKey('score-calculator-toggle-a'));
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('score-calculator-panel-a')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    final advanced = find.byKey(const ValueKey('score-calculator-advanced-a'));
    await tester.ensureVisible(advanced);
    await tester.pumpAndSettle();
    await tester.tap(advanced);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final expression = find.byKey(
      const ValueKey('score-calculator-expression-a'),
    );
    await tester.ensureVisible(expression);
    await tester.pumpAndSettle();
    await tester.enterText(expression, '30%');
    await tester.pump();
    expect(
      find.byKey(const ValueKey('score-calculator-result-a')),
      findsOneWidget,
    );
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('score-calculator-result-a')))
          .data,
      'Use um valor base: 100×30% = 30',
    );
    expect(tester.takeException(), isNull);

    final help = find.byKey(const ValueKey('score-calculator-help-a'));
    await tester.ensureVisible(help);
    await tester.pumpAndSettle();
    await tester.tap(help);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('score-calculator-help-dialog')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const ValueKey('score-calculator-help-close')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('score-calculator-help-dialog')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('narrow catan category round entry sheet fits and saves', (
    tester,
  ) async {
    _narrowPhone(tester);
    final repo = await _seedSession(rule: ScoreRule.catan);
    final scoreProvider = ScoreProvider(repository: repo);
    await scoreProvider.open('s1');
    await _pumpScoreScreen(tester, scoreProvider: scoreProvider);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Lançar rodada'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(
      find.byKey(const ValueKey('score-cat-a-settlement')),
    );
    await tester.tap(find.byKey(const ValueKey('score-cat-add-a-settlement')));
    await tester.tap(find.byKey(const ValueKey('score-cat-add-a-city')));
    await tester.pump();
    expect(find.text('Nesta rodada: 3'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('Lançar rodada').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lançar rodada').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final detail = await repo.getSession('s1');
    expect(detail!.rounds.length, 1);
    expect(detail.rounds.single.entries['a'], 3);
    expect(detail.rounds.single.entries['b'], 0);
  });
}
