import 'dart:convert';
import 'dart:typed_data';

import 'package:boardpocket/core/components/images/adaptive_image.dart';
import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/services/collection_share_service.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/screens/collection_screen.dart';
import 'package:boardpocket/presentation/widgets/collection_share_card.dart';
import 'package:provider/provider.dart';

import '../helpers/fake_repositories.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';

Game _game(String title, {int plays = 0, int wins = 0}) {
  final date = DateTime(2026, 12, 1);
  return Game(
    id: title,
    title: title,
    players: '2-4',
    time: '60 min',
    category: 'Family',
    totalPlays: plays,
    wins: wins,
    createdAt: date,
    updatedAt: date,
  );
}

final _pngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAQAAAAECAIAAAAmkwkpAAAAFElEQVR4nGM8EKXHAANMDEgANwcAQaYBUKWuVKwAAAAASUVORK5CYII=',
);

class _FakeCoverLoader extends ShareCoverLoader {
  _FakeCoverLoader(this.bytes);
  final Map<String, Uint8List> bytes;
  @override
  Future<Map<String, Uint8List>> load(List<Game> games) async => bytes;
}

class _FakeGateway implements ShareGateway {
  _FakeGateway({this.failShare = false});

  final bool failShare;
  Uint8List? sharedPng;
  String? sharedText;
  String? sharedSubject;
  String? copiedText;

  @override
  Future<void> sharePng({
    required Uint8List pngBytes,
    required String text,
    required String subject,
  }) async {
    if (failShare) throw StateError('no file sharing here');
    sharedPng = pngBytes;
    sharedText = text;
    sharedSubject = subject;
  }

  @override
  Future<void> copyText(String text) async => copiedText = text;
}

Widget _app(Widget home) {
  return MaterialApp(
    locale: const Locale('pt'),
    supportedLocales: const [Locale('en'), Locale('pt'), Locale('es')],
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: Scaffold(body: home),
  );
}

void main() {
  testWidgets('card renders logo, totals and up to six covers', (tester) async {
    final games = [
      for (var i = 0; i < 8; i++) _game('Jogo $i', plays: i, wins: 2),
    ];
    await tester.pumpWidget(
      _app(
        SingleChildScrollView(
          child: CollectionShareCard(
            data: CollectionShareData.fromGames(games),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Minha coleção'), findsOneWidget);
    expect(find.text('8'), findsOneWidget); // games
    expect(find.text('28'), findsOneWidget); // plays
    expect(find.text('16'), findsOneWidget); // wins
    expect(find.text('Jogos'), findsOneWidget);
    expect(find.text('Partidas'), findsOneWidget);
    expect(find.text('Vitórias'), findsOneWidget);
    expect(find.text('Organizado com o BoardPocket'), findsNothing);
    expect(find.byType(AdaptiveImage), findsNothing);
    expect(find.byType(CoverFallback), findsNWidgets(6));
    expect(find.text('Jogo 7'), findsOneWidget);
  });

  testWidgets('empty collection shows the empty state, no share button', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const CollectionShareSheet(games: [])));
    await tester.pump();

    expect(find.text('Nada para compartilhar ainda'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('share-collection-confirm')),
      findsNothing,
    );
  });

  testWidgets('share captures PNG and sends it through the gateway', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final gateway = _FakeGateway();
    final games = [_game('Catan', plays: 3, wins: 2), _game('Dixit')];
    await tester.pumpWidget(
      _app(
        CollectionShareSheet(
          games: games,
          gateway: gateway,
          coverLoader: _FakeCoverLoader({'Catan': _pngBytes}),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.byType(CollectionShareCard), findsOneWidget);

    // RepaintBoundary.toImage needs real async time; poll instead of
    // a fixed delay so parallel test load cannot flake this.
    await tester.tap(find.byKey(const ValueKey('share-collection-confirm')));
    await tester.runAsync(() async {
      for (var i = 0; i < 250 && gateway.sharedPng == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    });
    await tester.pump();

    expect(gateway.sharedPng, isNotNull);
    // PNG magic bytes.
    expect(gateway.sharedPng!.take(4), [0x89, 0x50, 0x4E, 0x47]);
    expect(
      gateway.sharedText,
      'Minha coleção no BoardPocket: 2 jogos, 3 partidas e 2 vitórias! 🎲',
    );
    expect(gateway.sharedSubject, 'Compartilhar coleção');
    expect(gateway.copiedText, isNull);
  });

  testWidgets('file-share failure copies the text and explains', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final gateway = _FakeGateway(failShare: true);
    final games = [_game('Catan', plays: 1, wins: 1)];
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => ElevatedButton(
            onPressed: () => showCollectionShareSheet(
              context,
              games,
              gateway: gateway,
              coverLoader: _FakeCoverLoader(const {}),
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    await tester.pump();
    expect(find.byType(CollectionShareCard), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('share-collection-confirm')));
    await tester.runAsync(() async {
      for (var i = 0; i < 250 && gateway.copiedText == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(gateway.sharedPng, isNull);
    expect(
      gateway.copiedText,
      'Minha coleção no BoardPocket: 1 jogo, 1 partida e 1 vitória! 🎲',
    );
    expect(find.textContaining('copiamos o texto para você'), findsOneWidget);
  });

  testWidgets('collection share button opens the preview sheet', (
    tester,
  ) async {
    final repo = MockGameRepository();
    await repo.create(_game('Catan', plays: 2, wins: 1));
    final provider = GameProvider(repository: repo);
    await provider.loadGames();
    await tester.pumpWidget(
      ChangeNotifierProvider<GameProvider>.value(
        value: provider,
        child: _app(const CollectionScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('share-collection-button')));
    await tester.pumpAndSettle();

    expect(find.byType(CollectionShareCard), findsOneWidget);
    expect(find.text('Minha coleção'), findsOneWidget);
  });

  testWidgets('single game card is compact with named fallback tile', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        SingleChildScrollView(
          child: CollectionShareCard(
            data: CollectionShareData.fromGames([_game('Catan')]),
            userName: 'Renato',
          ),
        ),
      ),
    );
    await tester.pump();
    final size = tester.getSize(find.byType(CollectionShareCard));
    // Regression: one cover used to stretch full width (~340 tall
    // blank block). Compact card stays well under 560 logical px.
    expect(size.height, lessThan(560));
    expect(find.byType(CoverFallback), findsOneWidget);
    expect(find.text('Catan'), findsOneWidget);
    expect(find.text('C'), findsOneWidget); // fallback initial
    expect(find.text('Coleção de Renato'), findsOneWidget);
  });

  testWidgets('preloaded cover bytes render as Image.memory', (tester) async {
    await tester.pumpWidget(
      _app(
        SingleChildScrollView(
          child: CollectionShareCard(
            data: CollectionShareData.fromGames([_game('Catan')]),
            coverBytes: {'Catan': _pngBytes},
          ),
        ),
      ),
    );
    await tester.pump();
    final images = tester.widgetList<Image>(find.byType(Image));
    expect(images.any((i) => i.image is MemoryImage), isTrue);
    expect(find.byType(CoverFallback), findsNothing);
  });
}
