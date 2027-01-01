import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Locale;

import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/models/score_session.dart';
import 'package:boardpocket/data/services/cover_storage_service.dart';
import 'package:boardpocket/data/services/match_reel_encoder.dart';
import 'package:boardpocket/presentation/widgets/match_share_card.dart';
import 'package:boardpocket/data/services/match_share_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:share_plus_platform_interface/share_plus_platform_interface.dart'
    show SharePlatform;

final _pngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAQAAAAECAIAAAAmkwkpAAAAFElEQVR4nGM8EKXHAANMDEgANwcAQaYBUKWuVKwAAAAASUVORK5CYII=',
);

ScoreSessionDetail _detail({
  String status = 'finished',
  Map<String, int>? totals,
  Map<String, int>? groups,
}) {
  final sessionsPlayers = ['Ana', 'Beto', 'Caio'];
  return ScoreSessionDetail(
    session: ScoreSession(
      id: 's1',
      gameId: 'g1',
      gameTitle: 'Catan',
      targetScore: 15,
      status: status,
      startedAt: DateTime(2026, 12, 20, 20),
      finishedAt: DateTime(2026, 12, 20, 23),
    ),
    players: [
      for (var i = 0; i < sessionsPlayers.length; i++)
        ScoreSessionPlayer(
          sessionId: 's1',
          playerId: 'p$i',
          playerName: sessionsPlayers[i],
          seatOrder: i,
          groupIndex: groups?['p$i'],
        ),
    ],
    rounds: [
      ScoreRound(
        id: 'r1',
        sessionId: 's1',
        roundNumber: 1,
        createdAt: DateTime(2026),
        entries: {
          'p0': totals?['p0'] ?? 30,
          'p1': totals?['p1'] ?? 20,
          'p2': totals?['p2'] ?? 10,
        },
      ),
    ],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('MatchShareData', () {
    test('builds winner, margin, standings and game link', () {
      final game = Game(
        id: 'g1',
        title: 'Catan',
        imagePath: 'covers/catan.jpg',
        catalogSlug: 'catan',
        players: '2-4',
        time: '60 min',
        category: 'Strategy',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      final data = MatchShareData.fromDetail(
        _detail(),
        avatarsById: const {'p0': 'avatars/ana.jpg', 'p1': '🐱'},
        game: game,
      );
      expect(data.gameTitle, 'Catan');
      expect(data.gameId, 'g1');
      expect(data.gameImagePath, 'covers/catan.jpg');
      expect(data.catalogSlug, 'catan');
      expect(data.playedAt, DateTime(2026, 12, 20, 23));
      expect(data.roundCount, 1);
      expect(data.winnerName, 'Ana');
      expect(data.isTie, isFalse);
      expect(data.topScore, 30);
      expect(data.margin, 10);
      expect(data.standings.map((e) => e.name), ['Ana', 'Beto', 'Caio']);
      expect(data.standings.first.isWinner, isTrue);
      expect(data.standings.first.firstPlayerId, 'p0');
      expect(data.avatars['p0'], 'avatars/ana.jpg');
      expect(data.avatars['p1'], '🐱');
    });

    test('handles ties and negative/lower scores in standings order', () {
      final data = MatchShareData.fromDetail(
        _detail(totals: const {'p0': 12, 'p1': 12, 'p2': 4}),
      );
      expect(data.isTie, isTrue);
      expect(data.winners.map((e) => e.name), ['Ana', 'Beto']);
      expect(data.winnerName, 'Ana, Beto');
      expect(data.margin, isNull);
      expect(data.topScore, 12);
    });

    test('collapses groups into a single team entry', () {
      final data = MatchShareData.fromDetail(
        _detail(
          totals: const {'p0': 10, 'p1': 15, 'p2': 5},
          groups: const {'p0': 1, 'p1': 1, 'p2': 2},
        ),
      );
      expect(data.standings, hasLength(2));
      expect(data.standings.first.name, 'Ana & Beto');
      expect(data.standings.first.score, 25);
      expect(data.standings.first.playerIds, ['p0', 'p1']);
      expect(data.winnerName, 'Ana & Beto');
    });

    test('falls back to final totals and generic title', () {
      final detail = ScoreSessionDetail(
        session: ScoreSession(
          id: 's2',
          gameTitle: '  ',
          status: 'finished',
          startedAt: DateTime(2026),
        ),
        players: const [
          ScoreSessionPlayer(
            sessionId: 's2',
            playerId: 'a',
            playerName: 'Ana',
            seatOrder: 0,
            finalTotal: 8,
          ),
          ScoreSessionPlayer(
            sessionId: 's2',
            playerId: 'b',
            playerName: 'Bia',
            seatOrder: 1,
            finalTotal: 5,
          ),
        ],
        rounds: const [],
      );
      final data = MatchShareData.fromDetail(detail);
      expect(data.gameTitle, 'Board game');
      expect(data.topScore, 8);
      expect(data.margin, 3);
      expect(data.standings.first.score, 8);
    });

    test('localized captions in en/pt/es', () {
      final normal = MatchShareData.fromDetail(_detail());
      expect(
        normal.shareText(AppLocalizations(const Locale('en'))),
        '🏆 Ana won Catan with 30 points! #BoardPocket 🎲',
      );
      expect(
        normal.shareText(AppLocalizations(const Locale('pt'))),
        '🏆 Ana venceu Catan com 30 pontos! #BoardPocket 🎲',
      );
      expect(
        normal.shareText(AppLocalizations(const Locale('es'))),
        '🏆 Ana ganó Catan con 30 puntos! #BoardPocket 🎲',
      );
      final tie = MatchShareData.fromDetail(
        _detail(totals: const {'p0': 12, 'p1': 12, 'p2': 4}),
      );
      expect(
        tie.shareText(AppLocalizations(const Locale('en'))),
        '🏆 Tie at the top: Ana, Beto with 12 points in Catan! #BoardPocket 🎲',
      );
    });
  });

  group('isEmojiAvatarValue', () {
    test('accepts short emoji and rejects paths/urls', () {
      expect(isEmojiAvatarValue('🐱'), isTrue);
      expect(isEmojiAvatarValue(''), isFalse);
      expect(isEmojiAvatarValue(null), isFalse);
      expect(isEmojiAvatarValue('avatars/a.png'), isFalse);
      expect(isEmojiAvatarValue('https://x.test/a.png'), isFalse);
      expect(isEmojiAvatarValue('data:image/png;base64,xx'), isFalse);
    });
  });

  group('MatchMediaLoader', () {
    test('decodes data URIs, skips emoji and loads cover', () async {
      final pngUri = 'data:image/png;base64,${base64Encode(_pngBytes)}';
      final data = MatchShareData.fromDetail(
        _detail(),
        avatarsById: {'p0': pngUri, 'p1': '🐱', 'p2': pngUri},
      );
      final loader = MatchMediaLoader(
        client: MockClient((_) async => http.Response('', 404)),
      );
      addTearDown(loader.close);
      final media = await loader.load(
        data,
        game: Game(
          id: 'g1',
          title: 'Catan',
          imagePath: pngUri,
          players: '2-4',
          time: '60 min',
          category: 'Strategy',
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
        ),
      );
      expect(media.avatarFor(data.standings[0]), _pngBytes);
      expect(media.avatarFor(data.standings[1]), isNull);
      expect(media.avatarFor(data.standings[2]), _pngBytes);
      expect(media.coverBytes, _pngBytes);
    });

    test('fetches remote avatars and external cover with fallbacks', () async {
      final requested = <String>[];
      final loader = MatchMediaLoader(
        client: MockClient((request) async {
          requested.add(request.url.toString());
          if (request.url.path.contains('fail')) {
            return http.Response('', 500);
          }
          return http.Response.bytes(_pngBytes, 200);
        }),
        resolveExternal: (slug, title) async => 'https://cdn.test/$slug.png',
      );
      addTearDown(loader.close);
      final data = MatchShareData.fromDetail(
        _detail(),
        avatarsById: {
          'p0': 'https://cdn.test/ana.png',
          'p1': 'https://cdn.test/fail.png',
          'p2': 'data:bad',
        },
      );
      final media = await loader.load(
        data,
        game: Game(
          id: 'g1',
          title: 'Catan',
          players: '2-4',
          time: '60 min',
          category: 'Strategy',
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
        ),
      );
      expect(media.avatarFor(data.standings[0]), _pngBytes);
      expect(media.avatarFor(data.standings[1]), isNull);
      expect(media.coverBytes, _pngBytes);
      expect(requested, contains('https://cdn.test/catan.png'));
    });

    test(
      'prefers the CORS external cover before a stored remote URL',
      () async {
        final requested = <String>[];
        final loader = MatchMediaLoader(
          client: MockClient((request) async {
            requested.add(request.url.toString());
            if (request.url.host == 'cdn.test') return http.Response('', 500);
            return http.Response.bytes(_pngBytes, 200);
          }),
          resolveExternal: (slug, title) async => 'https://ext.test/$slug.png',
        );
        addTearDown(loader.close);
        final data = MatchShareData.fromDetail(
          _detail(),
          game: Game(
            id: 'g1',
            title: 'Catan',
            imagePath: 'http://cdn.test/micro.jpg',
            catalogSlug: 'catan',
            players: '2-4',
            time: '60 min',
            category: 'Strategy',
            createdAt: DateTime(2026),
            updatedAt: DateTime(2026),
          ),
        );
        final media = await loader.load(data);
        expect(media.coverBytes, _pngBytes);
        expect(requested, ['https://ext.test/catan.png']);
      },
    );

    test('falls back to the stored cover normalized to https', () async {
      final requested = <String>[];
      final loader = MatchMediaLoader(
        client: MockClient((request) async {
          requested.add(request.url.toString());
          if (request.url.host == 'ext.test') return http.Response('', 404);
          return http.Response.bytes(_pngBytes, 200);
        }),
        resolveExternal: (slug, title) async => 'https://ext.test/$slug.png',
      );
      addTearDown(loader.close);
      final data = MatchShareData.fromDetail(
        _detail(),
        game: Game(
          id: 'g1',
          title: 'Catan',
          imagePath: 'http://cdn.test/cover.jpg',
          catalogSlug: 'catan',
          players: '2-4',
          time: '60 min',
          category: 'Strategy',
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
        ),
      );
      final media = await loader.load(data);
      expect(media.coverBytes, _pngBytes);
      expect(requested, [
        'https://ext.test/catan.png',
        'https://cdn.test/cover.jpg',
      ]);
    });

    test('loads relative local cover and tolerates missing paths', () async {
      final temp = await Directory.systemTemp.createTemp('bp_match_media');
      addTearDown(() => temp.delete(recursive: true));
      final file = File('${temp.path}/covers/catan.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(_pngBytes);
      final loader = MatchMediaLoader(
        client: MockClient((_) async => http.Response('', 404)),
        documentStorage: CoverStorageService(
          documentsDir: () async => temp.path,
        ),
      );
      addTearDown(loader.close);
      final data = MatchShareData.fromDetail(
        _detail(),
        avatarsById: {
          'p0': 'avatars/missing.png',
          'p2': '${temp.path}/abs.png',
        },
      );
      await File('${temp.path}/abs.png').writeAsBytes(_pngBytes);
      final media = await loader.load(
        data,
        game: Game(
          id: 'g1',
          title: 'Catan',
          imagePath: 'covers/catan.png',
          players: '2-4',
          time: '60 min',
          category: 'Strategy',
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
        ),
      );
      expect(media.coverBytes, _pngBytes);
      expect(media.avatarFor(data.standings[0]), isNull);
      expect(media.avatarFor(data.standings[2]), _pngBytes);
    });
  });

  group('SharePlusMatchGateway', () {
    final fake = _FakeSharePlatform();

    setUp(() {
      SharePlatform.instance = fake;
      fake.result = const ShareResult('', ShareResultStatus.dismissed);
      fake.params = null;
    });

    test('shares file bytes with name, mime, text and subject', () async {
      fake.result = const ShareResult('ok', ShareResultStatus.success);
      await const SharePlusMatchGateway().shareFile(
        bytes: _pngBytes,
        fileName: 'card.png',
        mimeType: 'image/png',
        text: 'caption',
        subject: 'subject',
      );
      expect(fake.params?.text, 'caption');
      expect(fake.params?.subject, 'subject');
      expect(fake.params?.files, hasLength(1));
      expect(fake.params?.files?.single.mimeType, 'image/png');
      expect(fake.params?.fileNameOverrides, ['card.png']);
      expect(fake.params?.title, 'subject');
    });

    test('throws when sharing is unavailable and copies text', () async {
      fake.result = const ShareResult('', ShareResultStatus.unavailable);
      await expectLater(
        const SharePlusMatchGateway().shareFile(
          bytes: Uint8List.fromList([1]),
          fileName: 'x.gif',
          mimeType: 'image/gif',
          text: 't',
          subject: 's',
        ),
        throwsStateError,
      );
      String? copied;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {
              copied = (call.arguments as Map)['text'] as String?;
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await const SharePlusMatchGateway().copyText('copied');
      expect(copied, 'copied');
    });
  });

  group('MatchReelEncoder', () {
    test('GIF fallback encodes frames and downsizes large frames', () async {
      const encoder = GifMatchReelEncoder();
      final output = await encoder.encode(
        pngFrames: [_pngBytes, _pngBytes],
        width: 720,
        height: 1280,
        fps: 15,
      );
      expect(output.isVideo, isFalse);
      expect(output.extension, 'gif');
      expect(output.mimeType, 'image/gif');
      expect(ascii.decode(output.bytes.take(6).toList()), 'GIF89a');
      await expectLater(
        encoder.encode(pngFrames: [], width: 10, height: 10, fps: 10),
        throwsStateError,
      );
    });
    test('GIF fallback keeps 30fps frame delays', () async {
      final output = await const GifMatchReelEncoder().encode(
        pngFrames: List.filled(5, _pngBytes),
        width: 720,
        height: 1280,
        fps: 30,
      );
      expect(output.mimeType, 'image/gif');
      final bytes = output.bytes;
      var found = 0;
      for (var i = 0; i + 7 < bytes.length; i++) {
        if (bytes[i] == 0x21 && bytes[i + 1] == 0xF9 && bytes[i + 2] == 0x04) {
          // Delay is stored little-endian in 1/100 second units.
          final delay = bytes[i + 4] | (bytes[i + 5] << 8);
          expect(delay, 3);
          found++;
        }
      }
      expect(found, 5);
    });

    test('reel timeline captures 30fps frames', () {
      expect(MatchReelTimeline.fps, 30);
      expect(MatchReelTimeline.frameCount, 156);
    });

    test('platform encoder returns MP4 bytes when native succeeds', () async {
      const channel = MethodChannel('test/video_reel_ok');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            expect(call.method, 'encodeReel');
            expect((call.arguments as Map)['width'], 720);
            return Uint8List.fromList([0, 0, 0, 24, 102, 116, 121, 112]);
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      const encoder = PlatformMatchReelEncoder(channel: channel);
      final output = await encoder.encode(
        pngFrames: [_pngBytes],
        width: 720,
        height: 1280,
        fps: 15,
      );
      expect(output.isVideo, isTrue);
      expect(output.extension, 'mp4');
      expect(output.mimeType, 'video/mp4');
      expect(output.bytes.take(4), [0, 0, 0, 24]);
    });

    test('platform encoder falls back to GIF on native failure', () async {
      const channel = MethodChannel('test/video_reel_fail');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            throw PlatformException(code: 'ENCODE_FAILED');
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      const encoder = PlatformMatchReelEncoder(channel: channel);
      final output = await encoder.encode(
        pngFrames: [_pngBytes, _pngBytes],
        width: 720,
        height: 1280,
        fps: 15,
      );
      expect(output.extension, 'gif');
      expect(
        await encoder
            .encode(pngFrames: [], width: 1, height: 1, fps: 1)
            .then((_) => false, onError: (_) => true),
        isTrue,
      );
    });
  });
}

class _FakeSharePlatform extends SharePlatform {
  ShareResult result = const ShareResult('', ShareResultStatus.dismissed);
  ShareParams? params;

  @override
  Future<ShareResult> share(ShareParams params) async {
    this.params = params;
    return result;
  }
}
