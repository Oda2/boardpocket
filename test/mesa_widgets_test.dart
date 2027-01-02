import 'dart:io';

import 'package:boardpocket/data/database/database_helper.dart';
import 'package:boardpocket/data/database/web_database.dart';
import 'package:boardpocket/data/models/models.dart';
import 'package:boardpocket/data/repositories/mesa_repository.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/player_provider.dart';
import 'package:boardpocket/presentation/providers/score_provider.dart';
import 'package:boardpocket/presentation/screens/scheduled_matches_screen.dart';
import 'package:boardpocket/presentation/widgets/game_loan_section.dart';
import 'package:boardpocket/presentation/widgets/match_photos.dart';
import 'package:boardpocket/presentation/widgets/turn_timer.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_repositories.dart';
import 'helpers/test_app.dart';

MesaRepository _repo() =>
    MesaRepository(db: DatabaseHelper.withInterface(WebDatabase()));

Game _game({bool owned = true, bool former = false}) => Game(
  id: 'g1',
  title: 'Azul',
  players: '2-4',
  time: '45 min',
  category: 'Family',
  isOwned: owned,
  isFormer: former,
  createdAt: DateTime(2027),
  updatedAt: DateTime(2027),
);

Widget _app(
  Widget child, {
  List<ChangeNotifierProvider> providers = const [],
  bool isScreen = false,
}) {
  final app = MaterialApp(
    localizationsDelegates: testLocalizationsDelegates,
    supportedLocales: testSupportedLocales,
    locale: const Locale('pt'),
    home: isScreen
        ? child
        : Scaffold(body: SingleChildScrollView(child: child)),
  );
  return providers.isEmpty
      ? app
      : MultiProvider(providers: providers, child: app);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('scheduled screen lists, creates and deletes', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final repo = _repo();
    await repo.addScheduledMatch(
      ScheduledMatch(
        id: 's1',
        gameTitle: 'Catan',
        scheduledAt: DateTime(2027, 2, 1, 19),
        location: 'Casa',
        playerIds: const ['p1'],
        playerNames: const ['Ana'],
        createdAt: DateTime.now(),
      ),
    );
    final gameRepo = MockGameRepository();
    await gameRepo.create(_game());
    final playerRepo = MockPlayerRepository();
    await playerRepo.create(
      Player(id: 'p1', name: 'Ana', createdAt: DateTime(2027)),
    );
    await tester.pumpWidget(
      _app(
        ScheduledMatchesScreen(repository: repo),
        isScreen: true,
        providers: [
          ChangeNotifierProvider<GameProvider>(
            create: (_) => GameProvider(repository: gameRepo),
          ),
          ChangeNotifierProvider<PlayerProvider>(
            create: (_) => PlayerProvider(repository: playerRepo),
          ),
          ChangeNotifierProvider<ScoreProvider>(create: (_) => ScoreProvider()),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Catan'), findsOneWidget);
    expect(find.textContaining('Ana'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('schedule-new')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('schedule-save')), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('schedule-location-field')),
      'Casa do Beto',
    );
    await tester.enterText(
      find.byKey(const ValueKey('schedule-duration-field')),
      '90',
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('schedule-save')));
    await tester.tap(find.byKey(const ValueKey('schedule-save')));
    await tester.pumpAndSettle();
    final created = (await repo.scheduledMatches()).firstWhere(
      (m) => m.id != 's1',
    );
    expect(created.durationMinutes, 90);
    expect((await repo.scheduledMatches()).length, 2);

    await tester.tap(find.byKey(const ValueKey('scheduled-s1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('schedule-delete-s1')));
    await tester.pumpAndSettle();
    expect((await repo.scheduledMatches()).any((m) => m.id == 's1'), isFalse);
  });

  testWidgets('loan section lends, returns, exits and comes back', (
    tester,
  ) async {
    final repo = _repo();
    final gameRepo = MockGameRepository();
    await gameRepo.create(_game());
    final playerRepo = MockPlayerRepository();
    await playerRepo.create(
      Player(id: 'p1', name: 'Ana', createdAt: DateTime(2027)),
    );
    final gameProvider = GameProvider(repository: gameRepo);
    final playerProvider = PlayerProvider(repository: playerRepo);
    await playerProvider.loadPlayers();

    Future<void> pump(Game game) async {
      await tester.pumpWidget(
        _app(
          GameLoanSection(game: game, repository: repo),
          providers: [
            ChangeNotifierProvider<GameProvider>.value(value: gameProvider),
            ChangeNotifierProvider<PlayerProvider>.value(value: playerProvider),
          ],
        ),
      );
      await tester.pumpAndSettle();
    }

    await pump(_game());
    await tester.tap(find.byKey(const ValueKey('loan-lend')));
    await tester.pumpAndSettle();
    // Save button fully inside the sheet/viewport, not clipped at
    // the bottom edge (print 1 Jan 2027).
    final saveRect = tester.getRect(find.byKey(const ValueKey('loan-save')));
    expect(saveRect.bottom, lessThanOrEqualTo(600));
    expect(saveRect.height, greaterThanOrEqualTo(40));
    // Person picker opens a searchable modal (like categories).
    await tester.tap(find.byKey(const ValueKey('loan-borrower-field')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('loan-borrower-search')),
      'An',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('loan-borrower-p1')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('loan-borrower-selected')),
      findsOneWidget,
    );
    await tester.enterText(
      find.byKey(const ValueKey('loan-description-field')),
      'com expansão',
    );
    await tester.tap(find.byKey(const ValueKey('loan-save')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('loan-return')), findsOneWidget);
    expect((await repo.activeLoans()).single.borrowerName, 'Ana');

    await tester.tap(find.byKey(const ValueKey('loan-return')));
    await tester.pumpAndSettle();
    expect(await repo.activeLoans(), isEmpty);
    expect(find.textContaining('Devolvido'), findsWidgets);
    // History sits on a solid card, not bare over the illustrated bg.
    expect(find.byType(Card), findsWidgets);
    expect(
      find.ancestor(
        of: find.textContaining('Devolvido').first,
        matching: find.byType(Card),
      ),
      findsWidgets,
    );

    await tester.tap(find.byKey(const ValueKey('former-register')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('former-kind-donated')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('former-amount-field')),
      '0',
    );
    await tester.ensureVisible(find.byKey(const ValueKey('former-save')));
    await tester.tap(find.byKey(const ValueKey('former-save')));
    await tester.pumpAndSettle();
    final stored = await gameRepo.getById('g1');
    expect(stored!.isFormer, isTrue);
    expect(stored.isOwned, isFalse);
    expect((await repo.exits(gameId: 'g1')).single.kind, 'donated');

    await pump(stored);
    expect(find.byKey(const ValueKey('former-back')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('former-back')));
    await tester.pumpAndSettle();
    final back = await gameRepo.getById('g1');
    expect(back!.isFormer, isFalse);
    expect(back.isOwned, isTrue);
    expect((await repo.exits(gameId: 'g1')).single.isActive, isFalse);
  });

  testWidgets('match photos add from picker and delete', (tester) async {
    final repo = _repo();
    late Directory dir;
    late File source;
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('mesa-photo');
      source = File('${dir.path}/table.jpg');
      await source.writeAsBytes([
        0x89,
        0x50,
        0x4E,
        0x47,
        0x0D,
        0x0A,
        0x1A,
        0x0A,
      ]);
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => dir.path,
        );
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            null,
          ),
    );
    await tester.pumpWidget(
      _app(
        MatchPhotos(
          sessionId: 'session-1',
          repository: repo,
          picker: (ImageSource _) async => XFile(source.path),
          documentsPath: dir.path,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Nenhuma foto'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('match-photo-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('match-photo-gallery')));
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
      if ((await repo.photos('session-1')).isNotEmpty) break;
    }
    final photos = await repo.photos('session-1');
    expect(photos.length, 1);
    expect(photos.single.filePath, contains('match_photos/session-1/'));

    await tester.tap(
      find.byKey(ValueKey('match-photo-delete-${photos.single.id}')),
    );
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
      if ((await repo.photos('session-1')).isEmpty) break;
    }
    expect(await repo.photos('session-1'), isEmpty);
  });

  testWidgets('turn timer pauses and alerts on overtime', (tester) async {
    await tester.pumpWidget(
      _app(
        const TurnTimer(
          players: [
            ScoreSessionPlayer(
              sessionId: 's',
              playerId: 'p1',
              playerName: 'Ana',
              seatOrder: 0,
            ),
          ],
          budgetSeconds: 2,
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('turn-timer-pause')));
    await tester.pump(const Duration(seconds: 3));
    expect(find.textContaining('Tempo esgotado'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('turn-timer-pause')));
    await tester.pump(const Duration(seconds: 3));
    expect(find.textContaining('Tempo esgotado'), findsOneWidget);
  });
}
