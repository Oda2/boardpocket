import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:boardpocket/core/components/app_shell.dart';
import 'package:boardpocket/data/database/web_database.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/models/wishlist_item.dart';
import 'package:boardpocket/data/repositories/game_repository.dart';
import 'package:boardpocket/data/repositories/interfaces/wishlist_repository_interface.dart';
import 'package:boardpocket/data/services/tutorial_video_service.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/session_timer_provider.dart';
import 'package:boardpocket/presentation/providers/wishlist_provider.dart';
import 'package:boardpocket/presentation/screens/game_detail_screen.dart';

import 'helpers/test_app.dart';

class _WishlistRepo implements IWishlistRepository {
  @override
  Future<WishlistItem> create(WishlistItem item) async => item;
  @override
  Future<void> delete(String id) async {}
  @override
  Future<List<WishlistItem>> getAll() async => [];
  @override
  Future<WishlistItem?> getById(String id) async => null;
  @override
  Future<void> update(WishlistItem item) async {}
}

void main() {
  group('bug 2: responsive AppShell', () {
    test('width cap grows at the medium and wide breakpoints', () {
      expect(AppShell.maxContentWidthFor(390), AppShell.maxContentWidth);
      expect(AppShell.maxContentWidthFor(839), AppShell.maxContentWidth);
      expect(AppShell.maxContentWidthFor(840), AppShell.mediumContentWidth);
      expect(AppShell.maxContentWidthFor(1279), AppShell.mediumContentWidth);
      expect(AppShell.maxContentWidthFor(1280), AppShell.wideContentWidth);
      expect(AppShell.maxContentWidthFor(1920), AppShell.wideContentWidth);
    });

    for (final (viewport, expected) in <(double, double)>[
      (500, 500),
      (1000, AppShell.mediumContentWidth),
      (1600, AppShell.wideContentWidth),
    ]) {
      testWidgets('viewport $viewport caps content at $expected', (
        tester,
      ) async {
        tester.view.physicalSize = Size(viewport, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          wrapTestApp(const AppShell(child: Scaffold(body: SizedBox.expand()))),
        );
        expect(tester.getSize(find.byType(Scaffold)).width, expected);
      });
    }
  });

  group('bug 3: tutorial videos on web', () {
    test('web queries Invidious instances until one answers', () async {
      final requestedHosts = <String>[];
      final service = TutorialVideoService(
        isWeb: true,
        invidiousInstances: const [
          'https://dead.example',
          'https://alive.example',
        ],
        client: MockClient((request) async {
          requestedHosts.add(request.url.host);
          if (request.url.host == 'dead.example') {
            return http.Response('down', 503);
          }
          expect(request.url.path, '/api/v1/search');
          expect(
            request.url.queryParameters['q'],
            'Carcassonne tutorial como jogar',
          );
          expect(request.url.queryParameters['type'], 'video');
          expect(request.url.queryParameters['hl'], 'pt-BR');
          return http.Response.bytes(
            utf8.encode(
              jsonEncode([
                {'type': 'channel', 'author': 'Ignored channel'},
                {
                  'type': 'video',
                  'videoId': 'abc123',
                  'title': 'Como jogar Carcassonne',
                  'author': 'Canal PT',
                  'lengthSeconds': 754,
                },
                {
                  'type': 'video',
                  'videoId': 'abc123',
                  'title': 'Duplicate',
                  'author': 'Canal PT',
                  'lengthSeconds': 10,
                },
                {
                  'type': 'video',
                  'videoId': 'def456',
                  'title': 'Carcassonne em 1 hora',
                  'author': 'Outro Canal',
                  'lengthSeconds': 3723,
                },
              ]),
            ),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );

      final videos = await service.searchVideos('Carcassonne', 'pt');

      expect(requestedHosts, ['dead.example', 'alive.example']);
      expect(videos, hasLength(2));
      expect(videos[0].id, 'abc123');
      expect(videos[0].title, 'Como jogar Carcassonne');
      expect(videos[0].channel, 'Canal PT');
      expect(videos[0].duration, '12:34');
      expect(videos[1].duration, '1:02:03');
    });

    test('web throws after every instance fails', () async {
      final service = TutorialVideoService(
        isWeb: true,
        invidiousInstances: const ['https://a.example', 'https://b.example'],
        client: MockClient((request) async {
          if (request.url.host == 'a.example') {
            throw http.ClientException('CORS');
          }
          return http.Response('[]', 200);
        }),
      );

      await expectLater(
        service.searchVideos('Catan', 'en'),
        throwsA(isA<TutorialVideoException>()),
      );
    });

    test('parseInvidiousVideos ignores malformed payloads', () {
      expect(TutorialVideoService.parseInvidiousVideos(''), isEmpty);
      expect(TutorialVideoService.parseInvidiousVideos('{}'), isEmpty);
      expect(
        TutorialVideoService.parseInvidiousVideos(
          '[{"type":"video","title":"no id"},'
          '{"type":"video","videoId":"x"},'
          '{"type":"video","videoId":"y","title":"ok","lengthSeconds":0}]',
        ).single.duration,
        '',
      );
      expect(
        TutorialVideoService.parseInvidiousVideos('[]', limit: 0),
        isEmpty,
      );
    });
  });

  group('bug 1: detail header opacity', () {
    testWidgets('pinned SliverAppBar has an opaque background', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final db = WebDatabase();
      await db.insertGame(
        Game(
          id: 'g1',
          title: 'Catan',
          players: '3-4',
          time: '60m',
          category: 'Family',
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
        ).toMap(),
      );
      final provider = GameProvider(
        repository: GameRepository(databaseHelper: db),
      );
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<GameProvider>.value(value: provider),
            ChangeNotifierProvider<SessionTimerProvider>(
              create: (_) => SessionTimerProvider(),
            ),
            ChangeNotifierProvider<WishlistProvider>(
              create: (_) => WishlistProvider(repository: _WishlistRepo()),
            ),
          ],
          child: wrapTestApp(
            GameDetailScreen(
              gameId: 'g1',
              tutorialVideoService: TutorialVideoService(
                client: MockClient((_) async => http.Response('', 503)),
              ),
            ),
            locale: const Locale('pt'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final appBar = tester.widget<SliverAppBar>(find.byType(SliverAppBar));
      expect(appBar.pinned, isTrue);
      expect(appBar.backgroundColor, isNotNull);
      expect(appBar.backgroundColor, isNot(Colors.transparent));
      expect(appBar.backgroundColor!.a, 1.0);
    });
  });
}
