import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:boardpocket/core/components/components.dart';
import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/data/database/web_database.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/models/play_record.dart';
import 'package:boardpocket/data/models/wishlist_item.dart';
import 'package:boardpocket/data/repositories/game_repository.dart';
import 'package:boardpocket/data/repositories/interfaces/wishlist_repository_interface.dart';
import 'package:boardpocket/data/services/ai_handoff_service.dart';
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

class _FakeAiGateway implements AiHandoffGateway {
  _FakeAiGateway({
    this.isWeb = false,
    Set<String>? installed,
    this.launchInAppResult = true,
    this.launchWebsiteResult = true,
    this.copyFails = false,
    this.installedHandler,
  }) : installed = installed ?? const {};

  @override
  bool isWeb;
  Set<String> installed;
  bool launchInAppResult;
  bool launchWebsiteResult;
  bool copyFails;
  Future<Set<String>> Function()? installedHandler;

  int installedCalls = 0;
  final List<String> copied = [];
  final List<(AiAssistant, Uri)> inAppCalls = [];
  final List<Uri> websiteCalls = [];

  @override
  Future<Set<String>> installedAppIds() async {
    installedCalls++;
    final handler = installedHandler;
    if (handler != null) return handler();
    return installed;
  }

  @override
  Future<bool> launchInApp(AiAssistant app, Uri uri) async {
    inAppCalls.add((app, uri));
    return launchInAppResult;
  }

  @override
  Future<bool> launchWebsite(Uri uri) async {
    websiteCalls.add(uri);
    return launchWebsiteResult;
  }

  @override
  Future<void> copyText(String text) async {
    if (copyFails) throw StateError('clipboard unavailable');
    copied.add(text);
  }
}

Game _game() => Game(
  id: 'g1',
  title: 'Catan',
  players: '3-4',
  time: '60m',
  category: 'Family',
  description: '{"en":"Trade and build.","ptbr":"Negocie e construa."}',
  rulesMarkdown:
      '{"en":"# Setup\\nRoll dice.","ptbr":"# Preparo\\nRole dados."}',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

const _tutorialHtml = '''
<script>var ytInitialData = {"contents":[{"videoRenderer":{"videoId":"vid1","title":{"runs":[{"text":"Como jogar Catan"}]},"ownerText":{"runs":[{"text":"Canal PT"}]},"lengthText":{"simpleText":"12:34"}}},{"videoRenderer":{"videoId":"vid2","title":{"simpleText":"Catan em 5 minutos"},"ownerText":{"runs":[{"text":"Outro Canal"}]},"lengthText":{"simpleText":"5:00"}}}]};</script>
''';

Widget _app(
  WebDatabase db,
  SessionTimerProvider timer, {
  TutorialVideoService? tutorialService,
  AiHandoffService? aiService,
}) {
  final provider = GameProvider(repository: GameRepository(databaseHelper: db));
  final videos =
      tutorialService ??
      TutorialVideoService(
        client: MockClient(
          (_) async => http.Response(
            _tutorialHtml,
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          ),
        ),
      );
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<GameProvider>.value(value: provider),
      ChangeNotifierProvider<SessionTimerProvider>.value(value: timer),
      ChangeNotifierProvider<WishlistProvider>(
        create: (_) => WishlistProvider(repository: _WishlistRepo()),
      ),
    ],
    child: MaterialApp(
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('pt')],
      locale: const Locale('pt'),
      home: GameDetailScreen(
        gameId: 'g1',
        tutorialVideoService: videos,
        aiHandoffService: aiService,
      ),
    ),
  );
}

const _aiPrompt =
    'Quero aprender a jogar Catan. Pode me explicar as regras, o objetivo, '
    'como funciona um turno e me dar algumas dicas para iniciantes? '
    'Responda em português.';

Future<void> _openGameGuide(WidgetTester tester) async {
  if (find.byKey(const ValueKey('game-guide-close')).evaluate().isEmpty) {
    await tester.tap(find.byKey(const ValueKey('game-guide-button')));
    await tester.pumpAndSettle();
  }
}

Future<void> _tapGuideTab(WidgetTester tester, String label) async {
  await _openGameGuide(tester);
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('saving overlay blocks and closes', (tester) async {
    late VoidCallback close;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        locale: testLocale,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () =>
                  close = showSavingOverlay(context, label: 'Salvando...'),
              child: const Text('go'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pump();
    expect(find.text('Salvando...'), findsOneWidget);
    expect(find.byType(SavingOverlay), findsOneWidget);
    close();
    await tester.pumpAndSettle();
    expect(find.text('Salvando...'), findsNothing);
    close(); // idempotent
  });

  testWidgets('detail tabs: Geral, Partidas and guide sheet', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final db = WebDatabase();
    await db.insertGame(_game().toMap());
    await tester.pumpWidget(_app(db, SessionTimerProvider()));
    await tester.pumpAndSettle();

    expect(find.text('Geral'), findsOneWidget);
    expect(find.text('Partidas'), findsOneWidget);
    expect(find.byKey(const ValueKey('game-guide-button')), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Negocie e construa.'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Negocie e construa.'), findsOneWidget);

    await tester.tap(find.text('Partidas'));
    await tester.pumpAndSettle();
    expect(find.text('Histórico de partidas'), findsOneWidget);

    await _openGameGuide(tester);
    expect(find.text('Regras, tutoriais e IA'), findsOneWidget);
    expect(find.textContaining('Role dados'), findsOneWidget);
    await _tapGuideTab(tester, 'Tutorial');
    expect(
      find.textContaining('Veja vídeos de como jogar Catan'),
      findsOneWidget,
    );
    expect(find.text('Como jogar Catan'), findsOneWidget);
    expect(find.text('Canal PT'), findsOneWidget);
    expect(find.text('12:34'), findsOneWidget);
    expect(find.text('Buscar no YouTube'), findsOneWidget);
  });

  testWidgets('Tutorial tab opens localized YouTube search externally', (
    tester,
  ) async {
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call);
      return true;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );

    SharedPreferences.setMockInitialValues({});
    final db = WebDatabase();
    await db.insertGame(_game().toMap());
    await tester.pumpWidget(_app(db, SessionTimerProvider()));
    await tester.pumpAndSettle();

    await _tapGuideTab(tester, 'Tutorial');
    await tester.scrollUntilVisible(
      find.text('Buscar no YouTube'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Buscar no YouTube'));
    await tester.pumpAndSettle();

    expect(calls, hasLength(1));
    final args = calls.single.arguments as Map;
    final uri = Uri.parse(args['url'] as String);
    expect(uri.host, 'www.youtube.com');
    expect(uri.path, '/results');
    expect(uri.queryParameters['hl'], 'pt-BR');
    expect(uri.queryParameters['search_query'], contains('Catan'));
    expect(uri.queryParameters['search_query'], contains('como jogar'));
    expect(find.text('Não foi possível abrir o link'), findsNothing);
  });

  testWidgets('Tutorial tab loads localized videos and opens one externally', (
    tester,
  ) async {
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call);
      return true;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );

    final requests = <http.Request>[];
    final service = TutorialVideoService(
      client: MockClient((request) async {
        requests.add(request);
        return http.Response(
          _tutorialHtml,
          200,
          headers: {'content-type': 'text/html; charset=utf-8'},
        );
      }),
    );
    SharedPreferences.setMockInitialValues({});
    final db = WebDatabase();
    await db.insertGame(_game().toMap());
    await tester.pumpWidget(
      _app(db, SessionTimerProvider(), tutorialService: service),
    );
    await tester.pumpAndSettle();
    expect(requests, isEmpty);

    await _tapGuideTab(tester, 'Tutorial');

    expect(requests, hasLength(1));
    expect(requests.single.url.queryParameters['hl'], 'pt-BR');
    expect(
      requests.single.url.queryParameters['search_query'],
      'Catan tutorial como jogar',
    );
    expect(requests.single.headers['Accept-Language'], startsWith('pt-BR'));
    expect(find.text('Como jogar Catan'), findsOneWidget);
    expect(find.text('Canal PT'), findsOneWidget);
    expect(find.text('12:34'), findsOneWidget);

    await tester.ensureVisible(find.text('Como jogar Catan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Como jogar Catan'));
    await tester.pumpAndSettle();

    expect(calls, hasLength(1));
    final args = calls.single.arguments as Map;
    final uri = Uri.parse(args['url'] as String);
    expect(uri.host, 'www.youtube.com');
    expect(uri.path, '/watch');
    expect(uri.queryParameters['v'], 'vid1');
    expect(find.text('Não foi possível abrir o link'), findsNothing);
  });

  testWidgets('Tutorial tab shows a loading state while fetching videos', (
    tester,
  ) async {
    final completer = Completer<http.Response>();
    final service = TutorialVideoService(
      client: MockClient((_) => completer.future),
    );
    SharedPreferences.setMockInitialValues({});
    final db = WebDatabase();
    await db.insertGame(_game().toMap());
    await tester.pumpWidget(
      _app(db, SessionTimerProvider(), tutorialService: service),
    );
    await tester.pumpAndSettle();

    await _openGameGuide(tester);
    await tester.tap(find.text('Tutorial'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Carregando vídeos...'), findsOneWidget);

    completer.complete(
      http.Response(
        _tutorialHtml,
        200,
        headers: {'content-type': 'text/html; charset=utf-8'},
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Carregando vídeos...'), findsNothing);
    expect(find.text('Como jogar Catan'), findsOneWidget);
  });

  testWidgets('Tutorial tab falls back and retries when loading fails', (
    tester,
  ) async {
    var calls = 0;
    final service = TutorialVideoService(
      client: MockClient((_) async {
        calls++;
        if (calls == 1) return http.Response('nope', 500);
        return http.Response(
          _tutorialHtml,
          200,
          headers: {'content-type': 'text/html; charset=utf-8'},
        );
      }),
    );
    SharedPreferences.setMockInitialValues({});
    final db = WebDatabase();
    await db.insertGame(_game().toMap());
    await tester.pumpWidget(
      _app(db, SessionTimerProvider(), tutorialService: service),
    );
    await tester.pumpAndSettle();

    await _tapGuideTab(tester, 'Tutorial');

    expect(
      find.textContaining('Não foi possível carregar os vídeos agora'),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.text('Buscar no YouTube'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    expect(find.text('Buscar no YouTube'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Tentar novamente'),
      -200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tentar novamente'));
    await tester.pumpAndSettle();

    expect(calls, 2);
    expect(find.text('Como jogar Catan'), findsOneWidget);
  });

  testWidgets('Tutorial failures show the link error snackbar', (tester) async {
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async => false,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    final service = TutorialVideoService(
      client: MockClient(
        (_) async => http.Response(
          _tutorialHtml,
          200,
          headers: {'content-type': 'text/html; charset=utf-8'},
        ),
      ),
    );
    SharedPreferences.setMockInitialValues({});
    final db = WebDatabase();
    await db.insertGame(_game().toMap());
    await tester.pumpWidget(
      _app(db, SessionTimerProvider(), tutorialService: service),
    );
    await tester.pumpAndSettle();
    await _tapGuideTab(tester, 'Tutorial');

    await tester.ensureVisible(find.text('Como jogar Catan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Como jogar Catan'));
    await tester.pumpAndSettle();
    expect(find.text('Não foi possível abrir o link'), findsOneWidget);

    final scrollable = find.byType(Scrollable).last;
    await tester.scrollUntilVisible(
      find.text('Buscar no YouTube'),
      200,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Buscar no YouTube'));
    await tester.pumpAndSettle();
    expect(find.text('Não foi possível abrir o link'), findsOneWidget);
  });

  testWidgets('IA tab on web lists websites, copies prompt and opens one', (
    tester,
  ) async {
    final gateway = _FakeAiGateway(isWeb: true);
    SharedPreferences.setMockInitialValues({});
    final db = WebDatabase();
    await db.insertGame(_game().toMap());
    await tester.pumpWidget(
      _app(
        db,
        SessionTimerProvider(),
        aiService: AiHandoffService(gateway: gateway),
      ),
    );
    await tester.pumpAndSettle();

    await _tapGuideTab(tester, 'IA');

    expect(gateway.installedCalls, 0);
    expect(find.text('Aprenda com IA'), findsOneWidget);
    expect(
      find.textContaining('Peça a uma IA para explicar como jogar Catan'),
      findsOneWidget,
    );

    final scrollable = find.byType(Scrollable).last;
    await tester.scrollUntilVisible(
      find.text('Pergunta sugerida'),
      150,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    expect(find.text(_aiPrompt), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Copiar prompt'),
      150,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copiar prompt'));
    await tester.pumpAndSettle();
    expect(gateway.copied, [_aiPrompt]);
    expect(find.text('Prompt copiado'), findsOneWidget);

    for (final entry in {
      'gemini': ('Gemini', 'Abre e copia o prompt para colar'),
      'chatgpt': ('ChatGPT', 'Abre com o prompt preenchido'),
      'claude': ('Claude', 'Abre com o prompt preenchido'),
      'deepseek': ('DeepSeek', 'Abre e copia o prompt para colar'),
    }.entries) {
      final key = ValueKey('ai-option-${entry.key}');
      final tile = find.byKey(key);
      await tester.scrollUntilVisible(tile, 150, scrollable: scrollable);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: tile, matching: find.text(entry.value.$1)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: tile, matching: find.text(entry.value.$2)),
        findsOneWidget,
      );
    }
    expect(find.text('Apps instalados'), findsNothing);

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('ai-option-chatgpt')),
      -150,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('ai-option-chatgpt')));
    await tester.pumpAndSettle();

    expect(gateway.websiteCalls, hasLength(1));
    final uri = gateway.websiteCalls.single;
    expect(uri.host, 'chatgpt.com');
    expect(uri.path, '/');
    expect(uri.queryParameters['q'], _aiPrompt);
    expect(gateway.copied, [_aiPrompt, _aiPrompt]);
  });

  testWidgets('IA tab on mobile lists installed apps and opens one', (
    tester,
  ) async {
    final gateway = _FakeAiGateway(installed: {'gemini', 'deepseek'});
    SharedPreferences.setMockInitialValues({});
    final db = WebDatabase();
    await db.insertGame(_game().toMap());
    await tester.pumpWidget(
      _app(
        db,
        SessionTimerProvider(),
        aiService: AiHandoffService(gateway: gateway),
      ),
    );
    await tester.pumpAndSettle();

    await _tapGuideTab(tester, 'IA');

    expect(gateway.installedCalls, 1);
    expect(find.text('Abrir no site'), findsNothing);
    expect(find.text('ChatGPT'), findsNothing);
    expect(find.text('Claude'), findsNothing);

    final scrollable = find.byType(Scrollable).last;
    await tester.scrollUntilVisible(
      find.text('Apps instalados'),
      150,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    expect(find.text('Apps instalados'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('ai-option-gemini')),
      150,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    expect(find.text('Gemini'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('ai-option-gemini')),
        matching: find.text('Abre e copia o prompt para colar'),
      ),
      findsOneWidget,
    );

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('ai-option-deepseek')),
      150,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    expect(find.text('DeepSeek'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('ai-option-gemini')),
      -150,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('ai-option-gemini')));
    await tester.pumpAndSettle();

    expect(gateway.inAppCalls, hasLength(1));
    expect(gateway.inAppCalls.single.$1, AiAssistant.gemini);
    expect(gateway.inAppCalls.single.$2.scheme, 'googlegemini');
    expect(gateway.websiteCalls, isEmpty);
    expect(gateway.copied, [_aiPrompt]);
    expect(find.text('Prompt copiado — é só colar'), findsOneWidget);
  });

  testWidgets('IA tab falls back to websites when no app is installed', (
    tester,
  ) async {
    final gateway = _FakeAiGateway(installed: const {});
    SharedPreferences.setMockInitialValues({});
    final db = WebDatabase();
    await db.insertGame(_game().toMap());
    await tester.pumpWidget(
      _app(
        db,
        SessionTimerProvider(),
        aiService: AiHandoffService(gateway: gateway),
      ),
    );
    await tester.pumpAndSettle();

    await _tapGuideTab(tester, 'IA');

    final scrollable = find.byType(Scrollable).last;
    await tester.scrollUntilVisible(
      find.textContaining('Nenhum desses apps de IA'),
      150,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Nenhum desses apps de IA'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Abrir no site'),
      150,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    expect(find.text('Abrir no site'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('ai-option-claude')),
      150,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('ai-option-claude')));
    await tester.pumpAndSettle();

    expect(gateway.inAppCalls, isEmpty);
    expect(gateway.websiteCalls, hasLength(1));
    final uri = gateway.websiteCalls.single;
    expect(uri.host, 'claude.ai');
    expect(uri.path, '/new');
    expect(uri.queryParameters['q'], _aiPrompt);
    expect(gateway.copied, [_aiPrompt]);
    expect(find.text('Prompt copiado'), findsOneWidget);
  });

  testWidgets('IA tab shows a checking state while detecting apps', (
    tester,
  ) async {
    final completer = Completer<Set<String>>();
    final gateway = _FakeAiGateway(installedHandler: () => completer.future);
    SharedPreferences.setMockInitialValues({});
    final db = WebDatabase();
    await db.insertGame(_game().toMap());
    await tester.pumpWidget(
      _app(
        db,
        SessionTimerProvider(),
        aiService: AiHandoffService(gateway: gateway),
      ),
    );
    await tester.pumpAndSettle();

    await _openGameGuide(tester);
    await tester.tap(find.text('IA'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -300));
    await tester.pump();

    expect(find.text('Verificando apps de IA instalados...'), findsOneWidget);

    completer.complete({'claude'});
    await tester.pumpAndSettle();

    expect(find.text('Verificando apps de IA instalados...'), findsNothing);
    final scrollable = find.byType(Scrollable).last;
    await tester.scrollUntilVisible(
      find.text('Apps instalados'),
      -150,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    expect(find.text('Apps instalados'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('ai-option-claude')),
      150,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    expect(find.text('Claude'), findsOneWidget);
  });

  testWidgets('IA tab falls back to the website when app launch fails', (
    tester,
  ) async {
    final gateway = _FakeAiGateway(
      installed: {'chatgpt'},
      launchInAppResult: false,
    );
    SharedPreferences.setMockInitialValues({});
    final db = WebDatabase();
    await db.insertGame(_game().toMap());
    await tester.pumpWidget(
      _app(
        db,
        SessionTimerProvider(),
        aiService: AiHandoffService(gateway: gateway),
      ),
    );
    await tester.pumpAndSettle();

    await _tapGuideTab(tester, 'IA');

    final scrollable = find.byType(Scrollable).last;
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('ai-option-chatgpt')),
      150,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('ai-option-chatgpt')));
    await tester.pumpAndSettle();

    expect(gateway.inAppCalls, hasLength(1));
    expect(gateway.websiteCalls, hasLength(1));
    final uri = gateway.websiteCalls.single;
    expect(uri.host, 'chatgpt.com');
    expect(uri.queryParameters['q'], _aiPrompt);
    expect(gateway.copied, [_aiPrompt]);
    expect(find.text('Prompt copiado'), findsOneWidget);
  });

  testWidgets('IA tab reports clipboard copy failure', (tester) async {
    final copyGateway = _FakeAiGateway(isWeb: true, copyFails: true);
    SharedPreferences.setMockInitialValues({});
    final db = WebDatabase();
    await db.insertGame(_game().toMap());
    await tester.pumpWidget(
      _app(
        db,
        SessionTimerProvider(),
        aiService: AiHandoffService(gateway: copyGateway),
      ),
    );
    await tester.pumpAndSettle();
    await _tapGuideTab(tester, 'IA');
    await tester.scrollUntilVisible(
      find.text('Copiar prompt'),
      150,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copiar prompt'));
    await tester.pumpAndSettle();
    expect(find.text('Não foi possível copiar o prompt'), findsOneWidget);
  });

  testWidgets('IA tab reports launch failure', (tester) async {
    final launchGateway = _FakeAiGateway(
      isWeb: true,
      launchWebsiteResult: false,
    );
    SharedPreferences.setMockInitialValues({});
    final db = WebDatabase();
    await db.insertGame(_game().toMap());
    await tester.pumpWidget(
      _app(
        db,
        SessionTimerProvider(),
        aiService: AiHandoffService(gateway: launchGateway),
      ),
    );
    await tester.pumpAndSettle();
    await _tapGuideTab(tester, 'IA');
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('ai-option-gemini')),
      150,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('ai-option-gemini')));
    await tester.pumpAndSettle();
    expect(find.text('Não foi possível abrir o link'), findsOneWidget);
  });

  testWidgets('Matches tab shows analysis and no manual timer', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final db = WebDatabase();
    await db.insertGame(_game().toMap());
    final timer = SessionTimerProvider();
    await tester.pumpWidget(_app(db, timer));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Partidas'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('game-analysis-card')), findsOneWidget);
    expect(find.text('Análise geral'), findsOneWidget);
    expect(find.text('Cronômetro'), findsNothing);
    expect(find.text('Iniciar'), findsNothing);
    expect(find.text('Finalizar'), findsNothing);
  });

  test('PlayRecord duration round-trips and old maps give null', () {
    final record = PlayRecord(
      id: 'r1',
      gameId: 'g1',
      won: false,
      playedAt: DateTime(2026, 12, 20),
      durationMs: 3725000,
    );
    expect(PlayRecord.fromMap(record.toMap()), record);
    final old = PlayRecord.fromMap({
      'id': 'r2',
      'game_id': 'g1',
      'won': 1,
      'played_at': 1000,
    });
    expect(old.durationMs, isNull);
  });

  test('new strings exist in en/pt/es', () {
    for (final locale in ['en', 'pt', 'es']) {
      final l10n = AppLocalizations(Locale(locale));
      expect(l10n.saving, isNotEmpty);
      expect(l10n.tabOverview, isNotEmpty);
      expect(l10n.tabPlays, isNotEmpty);
      expect(l10n.sessionResultTitle, isNotEmpty);
      expect(l10n.sessionResultBody('10:00'), contains('10:00'));
      expect(l10n.dontCount, isNotEmpty);
      expect(l10n.noRules, isNotEmpty);
      expect(l10n.tabTutorial, isNotEmpty);
      expect(l10n.tutorialYoutubeTitle, isNotEmpty);
      expect(l10n.tutorialDesc('Catan'), contains('Catan'));
      expect(l10n.tutorialSearchYoutube, isNotEmpty);
      expect(l10n.tabAi, isNotEmpty);
      expect(l10n.aiTitle, isNotEmpty);
      expect(l10n.aiDesc('Catan'), contains('Catan'));
      expect(l10n.aiPrompt('Catan'), contains('Catan'));
      expect(l10n.aiPrompt('Catan'), isNot(contains('{')));
      expect(l10n.aiCopyPrompt, isNotEmpty);
      expect(l10n.aiInstalledApps, isNotEmpty);
      expect(l10n.aiCheckingApps, isNotEmpty);
      expect(l10n.aiNoApps, isNotEmpty);
      expect(l10n.aiOpenWebsites, isNotEmpty);
      expect(l10n.aiOptionPrefill, isNotEmpty);
      expect(l10n.aiOptionCopy, isNotEmpty);
      expect(l10n.aiPromptCopied, isNotEmpty);
      expect(l10n.aiCopyFailed, isNotEmpty);
      expect(l10n.aiPromptCopiedPaste, isNotEmpty);
    }
  });

  test('backup export/import keeps duration_ms', () async {
    SharedPreferences.setMockInitialValues({});
    final db = WebDatabase();
    await db.insertGame(_game().toMap());
    await db.insertPlayRecord({
      'id': 'r1',
      'game_id': 'g1',
      'won': 1,
      'played_at': 2000,
      'duration_ms': 5400000,
    });
    final exported = await db.exportAllData();
    final restored = WebDatabase();
    await restored.importAllData(exported);
    final records = await restored.getPlayRecords('g1');
    expect(records.single['duration_ms'], 5400000);
  });
}
