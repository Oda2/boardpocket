import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:boardpocket/data/database/database_helper.dart';
import 'package:boardpocket/data/database/web_database.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/models/score_rule.dart';
import 'package:boardpocket/data/models/score_session.dart';
import 'package:boardpocket/data/repositories/score_repository.dart';
import 'package:boardpocket/data/services/match_reel_encoder.dart';
import 'package:boardpocket/data/services/match_share_service.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/player_provider.dart';
import 'package:boardpocket/presentation/providers/score_provider.dart';
import 'package:boardpocket/presentation/screens/score_screen.dart';
import 'package:boardpocket/presentation/widgets/match_share_card.dart';
import 'package:boardpocket/presentation/widgets/score_share_sheet.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_repositories.dart';
import '../helpers/test_app.dart';

final _pngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAQAAAAECAIAAAAmkwkpAAAAFElEQVR4nGM8EKXHAANMDEgANwcAQaYBUKWuVKwAAAAASUVORK5CYII=',
);

ScoreSessionDetail _detail({
  Map<String, int> totals = const {'p0': 30, 'p1': 20, 'p2': 10},
  int playerCount = 3,
  String? gameId,
}) {
  return ScoreSessionDetail(
    session: ScoreSession(
      id: 's1',
      gameId: gameId,
      gameTitle: 'Catan',
      targetScore: 15,
      scoringRule: ScoreRule.standard,
      status: 'finished',
      startedAt: DateTime(2026, 12, 20, 20),
      finishedAt: DateTime(2026, 12, 20, 23),
    ),
    players: [
      for (var i = 0; i < playerCount; i++)
        ScoreSessionPlayer(
          sessionId: 's1',
          playerId: 'p$i',
          playerName: i < 3 ? ['Ana', 'Beto', 'Caio'][i] : 'Player $i',
          seatOrder: i,
        ),
    ],
    rounds: [
      ScoreRound(
        id: 'r1',
        sessionId: 's1',
        roundNumber: 1,
        createdAt: DateTime(2026),
        entries: {
          for (var i = 0; i < playerCount; i++)
            'p$i': totals['p$i'] ?? (100 - i * 5),
        },
      ),
    ],
  );
}

class _FakeMediaSource implements MatchMediaSource {
  _FakeMediaSource({this.media = const MatchMedia()});
  final MatchMedia media;
  int calls = 0;

  @override
  Future<MatchMedia> load(MatchShareData data, {dynamic game}) async {
    calls++;
    return media;
  }
}

class _FakeGateway implements MatchShareGateway {
  _FakeGateway({this.fail = false});
  final bool fail;
  Uint8List? bytes;
  String? fileName;
  String? mimeType;
  String? text;
  String? subject;
  String? copied;

  @override
  Future<void> shareFile({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
    required String text,
    required String subject,
  }) async {
    if (fail) throw StateError('no sharing');
    this.bytes = bytes;
    this.fileName = fileName;
    this.mimeType = mimeType;
    this.text = text;
    this.subject = subject;
  }

  @override
  Future<void> copyText(String text) async => copied = text;
}

class _FakeEncoder implements MatchReelEncoder {
  int calls = 0;
  int frameCount = 0;
  int width = 0;
  int height = 0;
  int fps = 0;
  Completer<void>? gate;

  @override
  Future<MatchReelOutput> encode({
    required List<Uint8List> pngFrames,
    required int width,
    required int height,
    required int fps,
  }) async {
    calls++;
    frameCount = pngFrames.length;
    this.width = width;
    this.height = height;
    this.fps = fps;
    if (gate != null) await gate!.future;
    return MatchReelOutput(
      bytes: Uint8List.fromList([0, 0, 0, 24, 102, 116, 121, 112]),
      mimeType: 'video/mp4',
      extension: 'mp4',
      isVideo: true,
    );
  }
}

class _Host extends StatelessWidget {
  const _Host({
    required this.detail,
    this.gateway,
    this.mediaSource,
    this.encoder,
    this.capture,
    this.reelFrameCount,
  });

  final ScoreSessionDetail detail;
  final MatchShareGateway? gateway;
  final MatchMediaSource? mediaSource;
  final MatchReelEncoder? encoder;
  final MatchFrameCapture? capture;
  final int? reelFrameCount;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ElevatedButton(
          onPressed: () => showScoreShareSheet(
            context,
            detail: detail,
            gateway: gateway,
            mediaSource: mediaSource,
            reelEncoder: encoder,
            capture: capture,
            reelFrameCount: reelFrameCount,
          ),
          child: const Text('open share'),
        ),
      ),
    );
  }
}

void main() {
  testWidgets('photo card shows winner photo, game, score and standings', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final data = MatchShareData.fromDetail(
      _detail(),
      avatarsById: const {'p0': 'avatars/ana.png', 'p1': '🐱'},
    );
    final media = MatchMedia(
      avatarBytes: {'p0': _pngBytes},
      coverBytes: _pngBytes,
    );
    await pumpTestApp(tester, MatchShareCard(data: data, media: media));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('match-share-card-winner')))
          .data,
      'Ana',
    );
    expect(find.text('CHAMPION'), findsOneWidget);
    expect(find.text('30'), findsWidgets);
    expect(find.text('pts'), findsOneWidget);
    expect(find.text('Catan'), findsOneWidget);
    expect(find.text('1 round · won by 10 points'), findsOneWidget);
    expect(find.text('FINAL SCORE'), findsOneWidget);
    expect(find.text('Beto'), findsOneWidget);
    expect(find.text('Caio'), findsOneWidget);
    expect(find.text('Tracked with BoardPocket'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('match-share-avatar-photo')),
      findsWidgets,
    );
    expect(
      find.byKey(const ValueKey('match-share-game-cover')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('tie card labels champions and overflow players count', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final data = MatchShareData.fromDetail(
      _detail(
        playerCount: 5,
        totals: const {'p0': 12, 'p1': 12, 'p2': 10, 'p3': 8, 'p4': 4},
      ),
    );
    await pumpTestApp(
      tester,
      MatchShareCard(data: data, media: const MatchMedia()),
    );
    await tester.pumpAndSettle();

    expect(find.text('CHAMPIONS'), findsOneWidget);
    expect(find.text('Ana, Beto'), findsOneWidget);
    expect(find.text('+1 players'), findsOneWidget);
    expect(find.text('Player 4'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reel frame animates count-up and reaches final CTA', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final data = MatchShareData.fromDetail(
      _detail(),
      avatarsById: const {'p0': 'avatars/ana.png'},
    );
    final media = MatchMedia(
      avatarBytes: {'p0': _pngBytes},
      coverBytes: _pngBytes,
    );
    await pumpTestApp(
      tester,
      MatchReelFrame(data: data, media: media, progress: 0),
    );
    await tester.pump();
    expect(find.text('MATCH OVER'), findsWidgets);
    expect(find.text('Tracked with BoardPocket'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      wrapTestApp(MatchReelFrame(data: data, media: media, progress: 0.5)),
    );
    await tester.pump();
    expect(find.text('Catan'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      wrapTestApp(MatchReelFrame(data: data, media: media, progress: 1)),
    );
    await tester.pump();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('match-reel-score')),
        matching: find.text('30'),
      ),
      findsOneWidget,
    );
    expect(find.text('30'), findsWidgets);
    expect(find.text('Score your game night with BoardPocket'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sheet shares the photo PNG and caption', (tester) async {
    tester.view.physicalSize = const Size(400, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final gateway = _FakeGateway();
    final media = _FakeMediaSource(
      media: MatchMedia(avatarBytes: {'p0': _pngBytes}),
    );
    await pumpTestApp(
      tester,
      _Host(
        detail: _detail(),
        gateway: gateway,
        mediaSource: media,
        capture: (boundary, ratio) async {
          expect(boundary, isA<RenderRepaintBoundary>());
          expect(ratio, 3.0);
          return _pngBytes;
        },
      ),
      scaffold: true,
    );
    await tester.tap(find.text('open share'));
    await tester.pumpAndSettle();
    expect(find.text('Share match'), findsOneWidget);
    expect(media.calls, 1);

    await tester.tap(find.byKey(const ValueKey('score-share-photo-button')));
    await tester.pumpAndSettle();

    expect(gateway.bytes, _pngBytes);
    expect(gateway.fileName, 'boardpocket_match.png');
    expect(gateway.mimeType, 'image/png');
    expect(gateway.subject, 'Share result');
    expect(gateway.text, '🏆 Ana won Catan with 30 points! #BoardPocket 🎲');
    expect(find.text('Share match'), findsNothing);
  });

  testWidgets('photo share failure copies caption and explains', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final gateway = _FakeGateway(fail: true);
    await pumpTestApp(
      tester,
      _Host(
        detail: _detail(),
        gateway: gateway,
        mediaSource: _FakeMediaSource(),
        capture: (boundary, ratio) async => _pngBytes,
      ),
      scaffold: true,
    );
    await tester.tap(find.text('open share'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('score-share-photo-button')));
    await tester.pumpAndSettle();

    expect(gateway.copied, '🏆 Ana won Catan with 30 points! #BoardPocket 🎲');
    expect(
      find.text(
        'Sharing is not available here, so we copied the text for you.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('sheet renders the reel and exports frames as video', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final gateway = _FakeGateway();
    final encoder = _FakeEncoder();
    var captures = 0;
    await pumpTestApp(
      tester,
      _Host(
        detail: _detail(),
        gateway: gateway,
        mediaSource: _FakeMediaSource(),
        encoder: encoder,
        reelFrameCount: 3,
        capture: (boundary, ratio) async {
          captures++;
          expect(ratio, 2.0);
          return _pngBytes;
        },
      ),
      scaffold: true,
    );
    await tester.tap(find.text('open share'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('score-share-tab-video')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('score-share-replay')), findsOneWidget);
    expect(find.text('Catan'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('score-share-video-button')));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    await tester.pumpAndSettle();

    expect(captures, 3);
    expect(encoder.calls, 1);
    expect(encoder.frameCount, 3);
    expect(encoder.width, 720);
    expect(encoder.height, 1280);
    expect(encoder.fps, MatchReelTimeline.fps);
    expect(gateway.fileName, 'boardpocket_match_reel.mp4');
    expect(gateway.mimeType, 'video/mp4');
    expect(gateway.bytes, isNotNull);
    expect(find.text('Share match'), findsNothing);
  });

  testWidgets('reel shows finalizing state while the encoder finishes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final gateway = _FakeGateway();
    final encoder = _FakeEncoder()..gate = Completer<void>();
    await pumpTestApp(
      tester,
      _Host(
        detail: _detail(),
        gateway: gateway,
        mediaSource: _FakeMediaSource(),
        encoder: encoder,
        reelFrameCount: 2,
        capture: (boundary, ratio) async => _pngBytes,
      ),
      scaffold: true,
    );
    await tester.tap(find.text('open share'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('score-share-tab-video')));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byKey(const ValueKey('score-share-video-button')));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    expect(
      find.byKey(const ValueKey('score-share-finalizing')),
      findsOneWidget,
    );
    expect(find.text('Finalizing video...'), findsWidgets);
    expect(gateway.bytes, isNull);

    encoder.gate!.complete();
    await tester.pumpAndSettle();
    expect(gateway.fileName, 'boardpocket_match_reel.mp4');
    expect(find.text('Finalizing video...'), findsNothing);
  });

  testWidgets('finished score board exposes the share result button', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final scoreProvider = ScoreProvider(
      repository: ScoreRepository(
        databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
      ),
    )..detail = _detail();
    await pumpTestApp(
      tester,
      const ScoreScreen(),
      providers: (app) => MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) => PlayerProvider(repository: MockPlayerRepository()),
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
    expect(find.byKey(const ValueKey('score-share-result')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('score-share-result')));
    await tester.pumpAndSettle();
    expect(find.text('Share match'), findsOneWidget);
    expect(find.byKey(const ValueKey('score-share-tabs')), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Share match'), findsNothing);
  });

  testWidgets('share result renders the linked game cover in photo and video', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final gameRepo = MockGameRepository();
    final coverUri = 'data:image/png;base64,${base64Encode(_pngBytes)}';
    await gameRepo.create(
      Game(
        id: 'g1',
        title: 'Catan',
        imagePath: coverUri,
        catalogSlug: 'catan',
        players: '2-4',
        time: '60 min',
        category: 'Strategy',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      ),
    );
    final gameProvider = GameProvider(repository: gameRepo);
    await gameProvider.loadGames();
    final scoreProvider = ScoreProvider(
      repository: ScoreRepository(
        databaseHelper: DatabaseHelper.withInterface(WebDatabase()),
      ),
    )..detail = _detail(gameId: 'g1');
    await pumpTestApp(
      tester,
      const ScoreScreen(),
      providers: (app) => MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) => PlayerProvider(repository: MockPlayerRepository()),
          ),
          ChangeNotifierProvider<GameProvider>.value(value: gameProvider),
          ChangeNotifierProvider<ScoreProvider>.value(value: scoreProvider),
        ],
        child: app,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('score-share-result')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('match-share-game-cover')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('score-share-tab-video')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('match-share-game-cover')),
      findsOneWidget,
    );
  });

  testWidgets('replay button restarts reel animation in sheet', (tester) async {
    tester.view.physicalSize = const Size(400, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpTestApp(
      tester,
      _Host(
        detail: _detail(),
        gateway: _FakeGateway(),
        mediaSource: _FakeMediaSource(),
        capture: (boundary, ratio) async => _pngBytes,
      ),
      scaffold: true,
    );
    await tester.tap(find.text('open share'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('score-share-tab-video')));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byKey(const ValueKey('score-share-replay')));
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.takeException(), isNull);
  });
}
