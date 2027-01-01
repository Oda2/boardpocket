import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/data/database/database_helper.dart';
import 'package:boardpocket/data/models/models.dart';
import 'package:boardpocket/data/repositories/mesa_repository.dart';
import 'package:boardpocket/data/repositories/score_repository.dart';
import 'package:boardpocket/data/services/calendar_invite_service.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/widgets/loan_ribbon.dart';
import 'package:boardpocket/presentation/widgets/turn_timer.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'helpers/fake_repositories.dart';
import 'helpers/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('mesa models', () {
    test('scheduled match round-trips with guests', () {
      final match = ScheduledMatch(
        id: 's1',
        gameId: 'g1',
        gameTitle: 'The White Castle',
        scheduledAt: DateTime(2027, 1, 10, 19),
        durationMinutes: 150,
        location: 'Casa',
        playerIds: const ['p1', 'p2'],
        playerNames: const ['Ana', 'Beto'],
        createdAt: DateTime(2027),
      );
      final back = ScheduledMatch.fromMap(match.toMap());
      expect(back.gameTitle, 'The White Castle');
      expect(back.endsAt, DateTime(2027, 1, 10, 21, 30));
      expect(back.playerNames, ['Ana', 'Beto']);
      expect(back.status, 'scheduled');
    });

    test('loan active/returned and exit round-trip', () {
      final loan = GameLoan(
        id: 'l1',
        gameId: 'g1',
        borrowerName: 'Ana',
        loanedAt: DateTime(2027, 1, 1),
        description: 'com expansão',
        createdAt: DateTime(2027),
      );
      expect(loan.isActive, isTrue);
      final returned = GameLoan.fromMap(
        loan.copyWith(returnedAt: DateTime(2027, 1, 5)).toMap(),
      );
      expect(returned.isActive, isFalse);
      expect(returned.description, 'com expansão');

      final exit = GameExit(
        id: 'e1',
        gameId: 'g1',
        kind: 'sold',
        exitedAt: DateTime(2027, 1, 2),
        amountCents: 15000,
        createdAt: DateTime(2027),
      );
      final back = GameExit.fromMap(exit.toMap());
      expect(back.kind, 'sold');
      expect(back.amountCents, 15000);
      expect(back.isActive, isTrue);
    });

    test('game isFormer round-trips and defaults false', () {
      final game = Game(
        id: 'g1',
        title: 'Azul',
        players: '2-4',
        time: '45 min',
        category: 'Family',
        isOwned: false,
        isFormer: true,
        createdAt: DateTime(2027),
        updatedAt: DateTime(2027),
      );
      expect(Game.fromMap(game.toMap()).isFormer, isTrue);
      final legacy = Map<String, dynamic>.from(game.toMap())
        ..remove('is_former');
      expect(Game.fromMap(legacy).isFormer, isFalse);
    });

    test('timer mode legacy parse and average turn', () {
      expect(
        MatchTimerModeX.parse(null, trackTime: true),
        MatchTimerMode.total,
      );
      expect(
        MatchTimerModeX.parse(null, trackTime: false),
        MatchTimerMode.none,
      );
      expect(MatchTimerModeX.parse('turn'), MatchTimerMode.turn);
      const player = ScoreSessionPlayer(
        sessionId: 's',
        playerId: 'p',
        playerName: 'Ana',
        seatOrder: 0,
        turnTotalMs: 180000,
        turnCount: 2,
      );
      expect(player.averageTurn, const Duration(seconds: 90));
      expect(ScoreSessionPlayer.fromMap(player.toMap()).turnCount, 2);
    });
  });

  group('calendar invite', () {
    final match = ScheduledMatch(
      id: 'sched-1',
      gameTitle: 'Catan, o Jogo',
      scheduledAt: DateTime.utc(2027, 1, 10, 22),
      durationMinutes: 120,
      location: 'Casa; fundos',
      playerNames: const ['Ana', 'Beto'],
      createdAt: DateTime.utc(2027),
    );

    test('ics has CRLF, UTC times, escaped text and alarm', () {
      const service = CalendarInviteService();
      final ics = service.buildIcs(
        match,
        title: 'Noite de jogo: Catan, o Jogo',
        description: 'Quem: Ana, Beto',
        stamp: DateTime.utc(2027, 1, 1, 12),
      );
      expect(ics, contains('BEGIN:VCALENDAR\r\n'));
      expect(ics, contains('DTSTART:20270110T220000Z'));
      expect(ics, contains('DTEND:20270111T000000Z'));
      expect(ics, contains('SUMMARY:Noite de jogo: Catan\\, o Jogo'));
      expect(ics, contains('LOCATION:Casa\\; fundos'));
      expect(ics, contains('TRIGGER:-PT1H'));
      expect(ics.endsWith('END:VCALENDAR\r\n'), isTrue);
      expect(service.icsFileName(match), 'boardpocket-catan-o-jogo.ics');
    });

    test('share text carries when/where/who', () {
      const service = CalendarInviteService();
      final text = service.buildShareText(
        match,
        title: 'Noite de jogo: Catan',
        whenLabel: 'Quando',
        whenText: '10/01 · 19:00',
        whereLabel: 'Onde',
        whoLabel: 'Quem',
      );
      expect(text, contains('Quando: 10/01 · 19:00'));
      expect(text, contains('Onde: Casa; fundos'));
      expect(text, contains('Quem: Ana, Beto'));
    });
  });

  group('mesa repository over real database', () {
    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });

    test('schedule, loan, photo, exit and turn stats persist', () async {
      final repo = MesaRepository();
      final suffix = DateTime.now().microsecondsSinceEpoch;
      final gameId = 'mesa-game-$suffix';
      await repo.addScheduledMatch(
        ScheduledMatch(
          id: 'sched-$suffix',
          gameId: gameId,
          gameTitle: 'Azul',
          scheduledAt: DateTime(2027, 2, 1, 19),
          playerIds: const ['p1'],
          playerNames: const ['Ana'],
          createdAt: DateTime.now(),
        ),
      );
      expect(
        (await repo.scheduledMatches()).any((m) => m.id == 'sched-$suffix'),
        isTrue,
      );

      await repo.addLoan(
        GameLoan(
          id: 'loan-$suffix',
          gameId: gameId,
          borrowerName: 'Ana',
          loanedAt: DateTime.now(),
          createdAt: DateTime.now(),
        ),
      );
      expect(await repo.loanedGameIds(), contains(gameId));
      final loan = (await repo.loans(gameId: gameId)).single;
      await repo.returnLoan(loan);
      expect(await repo.loanedGameIds(), isNot(contains(gameId)));
      expect((await repo.loans(gameId: gameId)).single.isActive, isFalse);

      await repo.addPhoto(
        MatchPhoto(
          id: 'photo-$suffix',
          sessionId: 'session-$suffix',
          filePath: '/tmp/mesa.jpg',
          createdAt: DateTime.now(),
        ),
      );
      expect((await repo.photos('session-$suffix')).length, 1);
      await repo.deletePhoto('photo-$suffix');
      expect(await repo.photos('session-$suffix'), isEmpty);

      await repo.addExit(
        GameExit(
          id: 'exit-$suffix',
          gameId: gameId,
          kind: 'donated',
          exitedAt: DateTime.now(),
          createdAt: DateTime.now(),
        ),
      );
      final exit = (await repo.exits(gameId: gameId)).single;
      await repo.markExitReturned(exit);
      expect((await repo.exits(gameId: gameId)).single.isActive, isFalse);

      // Turn stats accumulate on the session player.
      final scoreRepo = ScoreRepository();
      final sessionId = 'mesa-session-$suffix';
      await scoreRepo.createSession(
        ScoreSession(
          id: sessionId,
          gameTitle: 'Azul',
          timerMode: MatchTimerMode.turn,
          turnSeconds: 90,
          startedAt: DateTime.now(),
        ),
        [
          ScoreSessionPlayer(
            sessionId: sessionId,
            playerId: 'p1',
            playerName: 'Ana',
            seatOrder: 0,
          ),
        ],
      );
      await scoreRepo.recordTurn(sessionId, 'p1', const Duration(seconds: 60));
      await scoreRepo.recordTurn(sessionId, 'p1', const Duration(seconds: 120));
      final detail = await scoreRepo.getSession(sessionId);
      expect(detail!.session.timerMode, MatchTimerMode.turn);
      expect(detail.session.turnSeconds, 90);
      expect(detail.players.single.averageTurn, const Duration(seconds: 90));

      // Backup carries the new tables.
      final exported = await DatabaseHelper.instance.exportAllData();
      expect(exported.keys, contains('scheduled_matches'));
      expect(exported.keys, contains('game_loans'));
      expect(exported.keys, contains('match_photos'));
      expect(exported.keys, contains('game_exits'));
    });
  });

  group('collection categories', () {
    test('loaned and former filter outside the shelf rules', () async {
      final now = DateTime.now();
      Game game(String id, {bool owned = true, bool former = false}) => Game(
        id: id,
        title: id,
        players: '2-4',
        time: '45 min',
        category: 'Family',
        isOwned: owned,
        isFormer: former,
        createdAt: now,
        updatedAt: now,
      );
      final fake = MockGameRepository();
      for (final item in [
        game('owned'),
        game('loaned'),
        game('former', owned: false, former: true),
        game('friend', owned: false),
      ]) {
        await fake.create(item);
      }
      final provider = GameProvider(repository: fake);
      await provider.loadGames();
      // Shelf excludes former and friends.
      expect(provider.games.map((g) => g.id), containsAll(['owned', 'loaned']));
      expect(provider.games.map((g) => g.id), isNot(contains('former')));
      expect(provider.formerGames.map((g) => g.id), ['former']);
      expect(
        provider.outsideCollectionGames.map((g) => g.id),
        isNot(contains('former')),
      );
      provider.setCategory(GameProvider.formerCategory);
      expect(provider.filteredGames.map((g) => g.id), ['former']);
      provider.setCategory(GameProvider.loanedCategory);
      // No active loans in the fake environment: empty, not an error.
      expect(provider.filteredGames, isEmpty);
    });
  });

  group('widgets', () {
    testWidgets('loan ribbon shows the label', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 160,
              height: 160,
              child: Stack(children: [LoanRibbon(label: 'EMPRESTADO')]),
            ),
          ),
        ),
      );
      expect(find.text('EMPRESTADO'), findsOneWidget);
      expect(find.byKey(const ValueKey('loan-ribbon')), findsOneWidget);
    });

    testWidgets('turn timer passes turn and reports duration', (tester) async {
      final finished = <(String, Duration)>[];
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          locale: const Locale('pt'),
          home: Scaffold(
            body: TurnTimer(
              players: const [
                ScoreSessionPlayer(
                  sessionId: 's',
                  playerId: 'p1',
                  playerName: 'Ana',
                  seatOrder: 0,
                ),
                ScoreSessionPlayer(
                  sessionId: 's',
                  playerId: 'p2',
                  playerName: 'Beto',
                  seatOrder: 1,
                ),
              ],
              budgetSeconds: 90,
              onTurnFinished: (id, turn) => finished.add((id, turn)),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Vez de Ana'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.tap(find.byKey(const ValueKey('turn-timer-pass')));
      await tester.pump();
      expect(find.text('Vez de Beto'), findsOneWidget);
      expect(finished.single.$1, 'p1');
      expect(finished.single.$2.inSeconds, greaterThanOrEqualTo(2));
    });
  });

  test('i18n parity for mesa keys', () {
    final en = AppLocalizations.availableKeys(const Locale('en'));
    final pt = AppLocalizations.availableKeys(const Locale('pt'));
    final es = AppLocalizations.availableKeys(const Locale('es'));
    expect(pt, en);
    expect(es, en);
    expect(en, contains('schedule_title'));
    expect(en, contains('loan_category'));
    expect(en, contains('former_category'));
    expect(en, contains('timer_mode_turn'));
    expect(en, contains('photos_title'));
  });
}
