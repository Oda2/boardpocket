import 'package:boardpocket/data/database/database_helper.dart';
import 'package:boardpocket/data/database/web_database.dart';
import 'package:boardpocket/data/models/player.dart';
import 'package:boardpocket/data/models/score_rule.dart';
import 'package:boardpocket/data/models/score_session.dart';
import 'package:boardpocket/data/repositories/interfaces/player_repository_interface.dart';
import 'package:boardpocket/data/repositories/score_repository.dart';
import 'package:boardpocket/data/services/card_recognition.dart';
import 'package:boardpocket/data/services/card_text_recognizer.dart';
import 'package:boardpocket/data/services/score_engine.dart';
import 'package:boardpocket/data/services/score_share_server.dart';
import 'package:boardpocket/data/services/score_share_server_types.dart';
import 'package:boardpocket/data/services/score_rules.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/player_provider.dart';
import 'package:boardpocket/presentation/providers/score_provider.dart';
import 'package:boardpocket/presentation/screens/score_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_repositories.dart';
import 'helpers/test_app.dart';

class _FakePlayers implements IPlayerRepository {
  _FakePlayers(this.items);
  final List<Player> items;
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

class _FakeRecognizer implements CardTextRecognizer {
  _FakeRecognizer(this.blocks);
  final List<String> blocks;
  @override
  bool get isSupported => true;
  @override
  Future<List<RecognizedTextBlock>> recognizeBlocks(String imagePath) async => [
    for (final block in blocks) RecognizedTextBlock(block),
  ];
}

Future<ScoreProvider> _seedCardSession({
  ScoreRule scoringRule = ScoreRule.cards,
}) async {
  final repo = ScoreRepository(
    databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
  );
  await repo.createSession(
    ScoreSession(
      id: 's1',
      gameTitle: 'Flip 7',
      targetScore: 200,
      scoringRule: scoringRule,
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
  final provider = ScoreProvider(repository: repo);
  await provider.open('s1');
  return provider;
}

Future<void> _pumpOpenedScore(
  WidgetTester tester, {
  required ScoreProvider scoreProvider,
  CardTextRecognizer? recognizer,
  Future<XFile?> Function(ImageSource source)? picker,
  ScoreShareServer? shareServer,
}) async {
  final players = [
    Player(id: 'a', name: 'Ana', createdAt: DateTime(2026)),
    Player(id: 'b', name: 'Beto', createdAt: DateTime(2026)),
  ];
  await pumpTestApp(
    tester,
    ScoreScreen(
      cardTextRecognizer: recognizer,
      cardImagePicker: picker,
      shareServer: shareServer,
    ),
    providers: (app) => MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => PlayerProvider(repository: _FakePlayers(players)),
        ),
        ChangeNotifierProvider(
          create: (_) => GameProvider(repository: MockGameRepository()),
        ),
        ChangeNotifierProvider<ScoreProvider>.value(value: scoreProvider),
      ],
      child: app,
    ),
  );
  await tester.pumpAndSettle();
}

class _FakeShareServer extends ScoreShareServer {
  ScoreShareSession? _session;
  ScoreSessionDetail? lastDetail;
  int updateCount = 0;

  @override
  bool get isRunning => _session != null;

  @override
  ScoreShareSession? get session => _session;

  @override
  Future<ScoreShareSession?> start({
    required ScoreSessionDetail detail,
    required Map<String, String> labels,
  }) async {
    lastDetail = detail;
    _session = const ScoreShareSession(
      url: 'http://192.168.0.10:8765/s/test-token',
      token: 'test-token',
    );
    return _session;
  }

  @override
  void update(ScoreSessionDetail detail) {
    lastDetail = detail;
    updateCount++;
  }

  @override
  Future<void> stop() async {
    _session = null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CardRecognitionParser', () {
    test('maps Flip 7 cards without double-counting number + word', () {
      final result = CardRecognitionParser.parse([
        '3 THREE',
        '5 FIVE',
        '12 TWELVE',
        '+ 4 THE SUM OF YOUR NUMBER CARDS',
        '× 2',
      ]);
      expect(result.cards.map((card) => card.token), [
        '3',
        '5',
        '12',
        '+4',
        'x2',
      ]);
      expect(result.declaration, '3, 5, 12, +4, x2');
      expect(result.score!.points, 44);
      expect(result.cards[1].points, 5);
      expect(result.cards[3].points, 4);
      expect(result.cards[4].points, isNull);
    });

    test('ignores FLIP 7 title, reads localized words and detects bust', () {
      final title = CardRecognitionParser.parse(['FLIP 7', 'TRÊS', 'sete']);
      expect(title.cards.map((card) => card.value), [3, 7]);
      expect(title.score!.points, 10);

      final bust = CardRecognitionParser.parse(['3 THREE', '3 THREE']);
      expect(bust.cards, hasLength(2));
      expect(bust.score!.bust, isTrue);
      expect(bust.score!.points, 0);

      final bonus = CardRecognitionParser.parse([
        '0 ZERO',
        '1 ONE',
        '3 THREE',
        '5 FIVE',
        '7 SEVEN',
        '9 NINE',
        '12 TWELVE',
      ]);
      expect(bonus.score!.flipSeven, isTrue);
      expect(bonus.score!.points, 52);

      expect(CardRecognitionParser.parseText('nothing here').isEmpty, isTrue);
    });

    test('generic games recognize beyond Flip 7 (0-100)', () {
      final result = CardRecognitionParser.parse([
        '0',
        '13 THIRTEEN',
        '27',
        '100',
        '101',
      ], flipSeven: false);
      expect(result.cards.map((card) => card.value), [0, 13, 27, 100]);
      expect(result.simplePoints, 140);
      // Flip 7 scoring rejects numbers above 13 outright.
      expect(result.score, isNull);
      expect(ScoreRules.scoreCards('14'), isNull);
      expect(ScoreRules.simpleCardSum('27, 100'), 127);
      expect(CardRecognitionParser.parseText('TREZE').cards.single.value, 13);
    });

    test('photo: inverted 12/3, duplicate 8 and Lucky 13 = 81', () {
      // Renato's table: 12 and 3 upside down (words read EZOD/SERT,
      // digits misread as 39 and a second 8), 11, 8, 9, the SORTUDO
      // 13 and 10. Seven cards: 66 + 15 Flip 7 bonus.
      final result = CardRecognitionParser.parse([
        '39 EZOD',
        '11 ONZE',
        '8 OITO',
        '9 NOVE',
        '13 SORTUDO VOCE PODE TER OUTRO TREZE',
        '10 DEZ',
        '8 SERT',
      ]);
      expect(result.cards.map((card) => card.token), [
        '12',
        '11',
        '8',
        '9',
        '13!',
        '10',
        '3',
      ]);
      expect(result.score!.bust, isFalse);
      expect(result.score!.flipSeven, isTrue);
      expect(result.score!.luckyThirteen, isTrue);
      expect(result.score!.points, 81);
    });

    test('Flip 7 ceiling: 39 dropped, upside-down 21 recovered as 12', () {
      expect(CardRecognitionParser.parseText('39').isEmpty, isTrue);
      expect(CardRecognitionParser.parseText('14').isEmpty, isTrue);
      expect(CardRecognitionParser.parseText('21').cards.single.value, 12);
      // The written word beats misread digits in the same block.
      expect(CardRecognitionParser.parseText('8 SERT').cards.single.value, 3);
      expect(CardRecognitionParser.parseText('39 DOZE').cards.single.value, 12);
    });

    test('Lucky 13 sits beside a plain 13 without busting', () {
      final result = CardRecognitionParser.parse(['13 TREZE', '13 SORTUDO']);
      expect(result.cards.map((card) => card.token), ['13', '13!']);
      expect(result.score!.bust, isFalse);
      expect(result.score!.points, 26);

      expect(ScoreRules.scoreCards('13, 13!')!.points, 26);
      expect(ScoreRules.scoreCards('13, 13')!.bust, isTrue);
      expect(ScoreRules.scoreCards('13!, 13!'), isNull);
      expect(ScoreRules.scoreCards('12!'), isNull);
      // Six unique + Lucky twin still flips seven.
      final seven = ScoreRules.scoreCards('3, 5, 7, 9, 11, 13, 13!')!;
      expect(seven.flipSeven, isTrue);
      expect(seven.points, 76);
    });

    test('reads red negative modifiers (photo: -8, 2, 13 = 7)', () {
      final result = CardRecognitionParser.parse([
        '- 8 JOGUE EM QUALQUER JOGADOR',
        '2 DOIS',
        '13 TREZE',
      ]);
      expect(result.cards.map((card) => card.token), ['-8', '2', '13']);
      expect(result.cards.first.kind, RecognizedCardKind.modifier);
      expect(result.cards.first.points, -8);
      expect(result.declaration, '-8, 2, 13');
      expect(result.score!.points, 7);
      expect(result.simplePoints, 7);

      // Card upside down: OCR sees the sign after the number.
      final upsideDown = CardRecognitionParser.parse([
        '8 -',
        '2 DOIS',
        '13 TREZE',
      ]);
      expect(upsideDown.cards.map((card) => card.token), ['-8', '2', '13']);
      expect(upsideDown.score!.points, 7);

      // Unicode minus / en dash from OCR.
      expect(
        CardRecognitionParser.parseText('\u22128').cards.single.token,
        '-8',
      );
      expect(
        CardRecognitionParser.parseText('\u2013 10').cards.single.token,
        '-10',
      );

      // A range is not a negative modifier, and -3 is a valid card now.
      expect(
        CardRecognitionParser.parseText('2 - 13').cards.map((c) => c.token),
        ['2', '13'],
      );
      expect(CardRecognitionParser.parseText('-3').cards.single.token, '-3');
      expect(CardRecognitionParser.parseText('-999').isEmpty, isTrue);
    });

    test('scoreCards applies negative modifiers after x2', () {
      expect(ScoreRules.scoreCards('2, 13, -8')!.points, 7);
      expect(ScoreRules.scoreCards('2, 13, x2, -8')!.points, 22);
      expect(ScoreRules.scoreCards('2, 13, -8')!.modifierPoints, -8);
      expect(ScoreRules.simpleCardSum('2, 13, -8'), 7);
      expect(ScoreRules.scoreCards('3, -3')!.points, 0);
      expect(ScoreRules.scoreCards('3, -999'), isNull);
    });

    test('default recognizer is unsupported outside Android/iOS tests', () {
      expect(createCardTextRecognizer().isSupported, isFalse);
    });
  });

  group('card photo scoring flow', () {
    testWidgets('recognizes cards, shows mapping and applies suggestion', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final provider = await _seedCardSession();
      final recognizer = _FakeRecognizer([
        '3 THREE',
        '5 FIVE',
        '12 TWELVE',
        '+4 THE SUM OF YOUR NUMBER CARDS',
        'x2',
      ]);
      await _pumpOpenedScore(
        tester,
        scoreProvider: provider,
        recognizer: recognizer,
        picker: (source) async => XFile('/tmp/cards.jpg'),
      );
      await tester.tap(find.text('Add round'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('score-scan-a')));
      await tester.pumpAndSettle();
      expect(find.text('Take photo'), findsOneWidget);
      expect(find.text('Choose from gallery'), findsOneWidget);
      await tester.tap(find.text('Take photo'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('card-scan-result')), findsOneWidget);
      expect(find.text('3 = 3 pts'), findsOneWidget);
      expect(find.text('12 = 12 pts'), findsOneWidget);
      expect(find.text('+4 = 4 pts'), findsOneWidget);
      expect(find.text('×2 multiplies the number cards'), findsOneWidget);
      expect(find.text('Suggested points: 44'), findsOneWidget);

      await tester.tap(find.text('Use suggestion'));
      await tester.pumpAndSettle();
      final field = tester.widget<TextField>(
        find.byKey(const ValueKey('score-cards-a')),
      );
      expect(field.controller!.text, '3, 5, 12, +4, x2');
      expect(find.text('This round: 44'), findsOneWidget);

      await tester.ensureVisible(find.text('Add round').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add round').last);
      await tester.pumpAndSettle();
      expect(ScoreEngine.totals(provider.detail!), {'a': 44, 'b': 0});
    });

    testWidgets('explains when card recognition is unavailable', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final provider = await _seedCardSession();
      await _pumpOpenedScore(
        tester,
        scoreProvider: provider,
        recognizer: const UnsupportedCardTextRecognizer(),
      );
      await tester.tap(find.text('Add round'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('score-scan-a')));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('available on Android and iOS'),
        findsOneWidget,
      );
    });

    testWidgets('standard point entry also offers card photo scan', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final provider = await _seedCardSession(scoringRule: ScoreRule.standard);
      await _pumpOpenedScore(
        tester,
        scoreProvider: provider,
        recognizer: _FakeRecognizer(['3 THREE', '5 FIVE', '12 TWELVE']),
        picker: (source) async => XFile('/tmp/cards.jpg'),
      );
      await tester.tap(find.text('Add round'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('score-scan-a')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Take photo'));
      await tester.pumpAndSettle();
      expect(find.text('Suggested points: 20'), findsOneWidget);
      await tester.tap(find.text('Use suggestion'));
      await tester.pumpAndSettle();
      final field = tester.widget<TextField>(find.byType(TextField).first);
      expect(field.controller!.text, '20');
      await tester.enterText(find.byType(TextField).last, '10');
      await tester.ensureVisible(find.text('Add round').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add round').last);
      await tester.pumpAndSettle();
      expect(ScoreEngine.totals(provider.detail!), {'a': 20, 'b': 10});
    });

    testWidgets('explains when the photo has no recognizable cards', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final provider = await _seedCardSession();
      await _pumpOpenedScore(
        tester,
        scoreProvider: provider,
        recognizer: _FakeRecognizer(['some random text']),
        picker: (source) async => XFile('/tmp/cards.jpg'),
      );
      await tester.tap(find.text('Add round'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('score-scan-b')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose from gallery'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('No numbered cards recognized'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('card-scan-result')), findsNothing);
    });

    testWidgets('custom formula can be edited before applying', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final provider = await _seedCardSession();
      await _pumpOpenedScore(
        tester,
        scoreProvider: provider,
        recognizer: _FakeRecognizer(['13 TREZE', '12 DOZE', '÷ 2']),
        picker: (source) async => XFile('/tmp/cards.jpg'),
      );
      await tester.tap(find.text('Add round'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('score-scan-a')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Take photo'));
      await tester.pumpAndSettle();
      final formulaField = find.byKey(
        const ValueKey('card-scan-formula-field'),
      );
      expect(formulaField, findsOneWidget);
      expect(
        tester.widget<TextField>(formulaField).controller!.text,
        '(13+12) ÷ 2',
      );
      await tester.enterText(formulaField, '(13+12)÷2+10');
      await tester.pumpAndSettle();
      expect(find.text('Suggested points: 23'), findsOneWidget);
      await tester.tap(find.text('Use suggestion'));
      await tester.pumpAndSettle();
      final field = tester.widget<TextField>(
        find.byKey(const ValueKey('score-cards-a')),
      );
      expect(field.controller!.text, '13, 12, /2 #=(13+12)÷2+10');
      expect(find.text('This round: 23'), findsOneWidget);
    });
  });
  group('live score sharing', () {
    testWidgets('opens QR dialog, pushes live updates and stops', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final server = _FakeShareServer();
      final provider = await _seedCardSession(scoringRule: ScoreRule.standard);
      await _pumpOpenedScore(
        tester,
        scoreProvider: provider,
        shareServer: server,
      );
      await tester.tap(find.byKey(const ValueKey('score-share-live')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('score-share-live-dialog')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('score-share-qr')), findsOneWidget);
      expect(server.isRunning, isTrue);
      final url = server.session!.url;
      expect(find.text(url), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('score-share-live-dialog')),
        findsNothing,
      );
      expect(server.isRunning, isTrue);

      await provider.addRound({'a': 5, 'b': 2});
      await tester.pump();
      expect(server.lastDetail!.rounds, hasLength(1));
      expect(server.updateCount, greaterThanOrEqualTo(1));

      await tester.tap(find.byKey(const ValueKey('score-share-live')));
      await tester.pumpAndSettle();
      expect(find.text(url), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('score-share-stop')));
      await tester.pumpAndSettle();
      expect(server.isRunning, isFalse);
      expect(
        find.byKey(const ValueKey('score-share-live-dialog')),
        findsNothing,
      );
    });
  });

  group('division card and formula choice', () {
    test('photo: 13, 12, ÷2, 10 offers formulas, not 45', () {
      final result = CardRecognitionParser.parse([
        '13 TREZE',
        '12 DOZE',
        'JOGUE EM QUALQUER JOGADOR ÷2 +2 A SOMA DAS SUAS CARTAS DE NÚMERO',
        '10 DEZ',
      ]);
      expect(result.declaration, '13, 12, /2, 10');
      final options = result.formulaOptions();
      // (13+12+10) ÷ 2 = 17.5 -> 18 up / 17 down, per preset.
      expect(options.map((o) => o.points), containsAll([18, 17]));
      expect(options.first.expression, '(13+12+10) ÷ 2');
      expect(result.score!.points, 18);
    });

    test('÷2 mangled as stray 10 is recovered from its phrase', () {
      final result = CardRecognitionParser.parse([
        '13 TREZE',
        '12 DOZE',
        'JOGUE EM QUALQUER JOGADOR 10 +2 A SOMA DAS SUAS CARTAS DE NÚMERO',
        '10 DEZ',
      ]);
      expect(result.declaration, '13, 12, /2, 10');
    });

    test('formula presets collapse duplicates and order modifiers', () {
      final options = ScoreRules.formulaOptions('10, 12, -8, /2')!;
      // standard: 22/2-8 = 3; modifiers-first/everything: 14/2 = 7,
      // and the two presets with the same expression collapse to one.
      expect(options, hasLength(2));
      expect(options[0].formula, CardFormula.standard);
      expect(options[0].points, 3);
      expect(options[0].expression, '(10+12) ÷ 2-8');
      expect(options[1].formula, CardFormula.modifiersFirst);
      expect(options[1].points, 7);
      expect(options[1].expression, '(10+12-8) ÷ 2');
      expect(ScoreRules.scoreCards('10, 12, -8, /2')!.points, 3);
      expect(ScoreRules.scoreCards('10, 12, -8, /2 #2')!.points, 7);
      expect(ScoreRules.scoreCards('13, 12, 10, /2 #1d')!.points, 17);
      expect(ScoreRules.scoreCards('10, /2, /2'), isNull);
    });

    test('division-only options keep only rounding variants', () {
      final options = ScoreRules.formulaOptions('13, 12, 10, /2')!;
      expect(options, hasLength(2));
      expect(options.map((o) => o.expression).toSet(), {'(13+12+10) ÷ 2'});
      expect(options[0].roundDown, isFalse);
      expect(options[0].points, 18);
      expect(options[1].roundDown, isTrue);
      expect(options[1].points, 17);
    });

    test('accepts arbitrary operator values on cards and declarations', () {
      expect(ScoreRules.scoreCards('3, +15')!.points, 18);
      expect(ScoreRules.scoreCards('10, 2, -7')!.points, 5);
      expect(ScoreRules.scoreCards('12, ÷3')!.points, 4);
      expect(ScoreRules.scoreCards('4, 3, x3')!.points, 21);
      expect(ScoreRules.simpleCardSum('27, 3, ÷3, +7, -2'), 15);
      expect(ScoreRules.scoreCards('3, +101'), isNull);
      expect(ScoreRules.scoreCards('3, ÷1'), isNull);
      expect(ScoreRules.scoreCards('3, x1'), isNull);

      final recognized = CardRecognitionParser.parse([
        '3 THREE',
        '5 FIVE',
        '+15 THE SUM OF YOUR NUMBER CARDS',
        '-7 JOGUE EM QUALQUER JOGADOR',
        '÷ 3',
      ]);
      expect(recognized.declaration, '3, 5, +15, -7, /3');
      expect(recognized.hasOperators, isTrue);
      expect(
        recognized.formulaOptions().map((o) => o.expression),
        containsAll(['(3+5) ÷ 3+8', '(3+5+8) ÷ 3']),
      );
      expect(
        recognized.formulaOptions().map((o) => o.points),
        containsAll([11, 10, 5]),
      );
      expect(CardRecognitionParser.parse(['9', '4 ×']).declaration, '9, x4');
    });

    test('custom formula override evaluates with safe arithmetic', () {
      expect(ScoreRules.evaluateFormula('(13+12+10) ÷ 2'), 18);
      expect(ScoreRules.evaluateFormula('(13+12+10) ÷ 2', roundDown: true), 17);
      expect(ScoreRules.evaluateFormula('(3+5)×2-4'), 12);
      expect(ScoreRules.evaluateFormula('-3/2'), -2);
      expect(ScoreRules.evaluateFormula('(3+5'), isNull);
      expect(ScoreRules.evaluateFormula('3+abc'), isNull);
      expect(ScoreRules.evaluateFormula('3/0'), isNull);
      expect(ScoreRules.evaluateFormula(''), isNull);
      expect(ScoreRules.evaluateFormula('3+5)'), isNull);

      expect(ScoreRules.scoreCards('10, 12, -8, /2 #=(10+12-8)÷2')!.points, 7);
      expect(
        ScoreRules.scoreCards('13, 12, 10, /2 #d=(13+12+10)÷2')!.points,
        17,
      );
      expect(ScoreRules.scoreCards('3, 5, x2 #=(3+5)×2+1')!.points, 17);
      expect(ScoreRules.scoreCards('3, 5, x2 #=(3+5'), isNull);
    });
  });
}
