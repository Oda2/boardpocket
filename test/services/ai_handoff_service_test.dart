import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:boardpocket/data/services/ai_handoff_service.dart';

class _FakeGateway implements AiHandoffGateway {
  _FakeGateway({this.isWeb = false});

  @override
  bool isWeb;

  Set<String> installedIds = const {};
  bool installedThrows = false;
  bool copyThrows = false;
  bool inAppResult = true;
  bool inAppThrows = false;
  bool websiteResult = true;
  bool websiteThrows = false;

  int installedCalls = 0;
  final List<String> copied = [];
  final List<(AiAssistant, Uri)> inAppCalls = [];
  final List<Uri> websiteCalls = [];

  @override
  Future<Set<String>> installedAppIds() async {
    installedCalls++;
    if (installedThrows) throw StateError('detection failed');
    return installedIds;
  }

  @override
  Future<bool> launchInApp(AiAssistant app, Uri uri) async {
    inAppCalls.add((app, uri));
    if (inAppThrows) throw StateError('app launch failed');
    return inAppResult;
  }

  @override
  Future<bool> launchWebsite(Uri uri) async {
    websiteCalls.add(uri);
    if (websiteThrows) throw StateError('website launch failed');
    return websiteResult;
  }

  @override
  Future<void> copyText(String text) async {
    if (copyThrows) throw StateError('clipboard unavailable');
    copied.add(text);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AiAssistant', () {
    test('exposes ids, labels, Android packages and supported prefill', () {
      expect(AiAssistant.values.map((a) => a.id), [
        'gemini',
        'chatgpt',
        'claude',
        'deepseek',
      ]);
      expect(AiAssistant.gemini.androidPackage, 'com.google.android.apps.bard');
      expect(AiAssistant.chatgpt.androidPackage, 'com.openai.chatgpt');
      expect(AiAssistant.claude.androidPackage, 'com.anthropic.claude');
      expect(AiAssistant.deepseek.androidPackage, 'com.deepseek.chat');
      expect(AiAssistant.values.where((a) => a.canPrefill).map((a) => a.id), [
        'chatgpt',
        'claude',
      ]);
      expect(AiAssistant.byId('claude'), AiAssistant.claude);
      expect(AiAssistant.byId('unknown'), isNull);
    });

    test('website links prefill the prompt only where supported', () {
      const prompt = '  Quero & jogar Catan?  ';
      const trimmed = 'Quero & jogar Catan?';

      final chatgpt = AiAssistant.chatgpt.websiteUri(prompt);
      expect(chatgpt.host, 'chatgpt.com');
      expect(chatgpt.path, '/');
      expect(chatgpt.queryParameters['q'], trimmed);

      final claude = AiAssistant.claude.websiteUri(prompt);
      expect(claude.host, 'claude.ai');
      expect(claude.path, '/new');
      expect(claude.queryParameters['q'], trimmed);

      final gemini = AiAssistant.gemini.websiteUri(prompt);
      expect(gemini.host, 'gemini.google.com');
      expect(gemini.path, '/app');
      expect(gemini.queryParameters.containsKey('q'), isFalse);

      final deepseek = AiAssistant.deepseek.websiteUri(prompt);
      expect(deepseek.host, 'chat.deepseek.com');
      expect(deepseek.path, '/');
      expect(deepseek.queryParameters.containsKey('q'), isFalse);

      expect(chatgpt.toString(), contains('Quero+%26+jogar+Catan%3F'));
    });

    test('app launch links use universal links or custom schemes', () {
      expect(
        AiAssistant.chatgpt.appLaunchUri('Oi'),
        AiAssistant.chatgpt.websiteUri('Oi'),
      );
      expect(
        AiAssistant.claude.appLaunchUri('Oi'),
        AiAssistant.claude.websiteUri('Oi'),
      );
      expect(
        AiAssistant.gemini.appLaunchUri('Oi').toString(),
        'googlegemini://',
      );
      expect(
        AiAssistant.deepseek.appLaunchUri('Oi').toString(),
        'dpsk://chat/new',
      );
    });

    test('iOS scheme queries include both ChatGPT schemes', () {
      expect(AiAssistant.chatgpt.schemeUris.map((u) => u.scheme), [
        'chatgpt',
        'openai',
      ]);
      expect(AiAssistant.claude.schemeUris.map((u) => u.scheme), ['claude']);
      expect(AiAssistant.gemini.schemeUris.map((u) => u.scheme), [
        'googlegemini',
      ]);
      expect(AiAssistant.deepseek.schemeUris.map((u) => u.scheme), ['dpsk']);
    });
  });

  group('AiHandoffService detection and clipboard', () {
    test('isWeb delegates to the gateway', () {
      final gateway = _FakeGateway(isWeb: true);
      expect(AiHandoffService(gateway: gateway).isWeb, isTrue);
      gateway.isWeb = false;
      expect(AiHandoffService(gateway: gateway).isWeb, isFalse);
    });

    test('web skips installed-app detection', () async {
      final gateway = _FakeGateway(isWeb: true)..installedIds = {'chatgpt'};
      final service = AiHandoffService(gateway: gateway);

      expect(await service.installedApps(), isEmpty);
      expect(gateway.installedCalls, 0);
    });

    test('filters unknown apps and keeps display order', () async {
      final gateway = _FakeGateway()
        ..installedIds = {'deepseek', 'chatgpt', 'unknown'};
      final service = AiHandoffService(gateway: gateway);

      expect(await service.installedApps(), [
        AiAssistant.chatgpt,
        AiAssistant.deepseek,
      ]);
      expect(gateway.installedCalls, 1);
    });

    test('detection failure falls back to an empty list', () async {
      final gateway = _FakeGateway()..installedThrows = true;
      final service = AiHandoffService(gateway: gateway);

      expect(await service.installedApps(), isEmpty);
    });

    test('copyPrompt reports clipboard success and failure', () async {
      final gateway = _FakeGateway();
      final service = AiHandoffService(gateway: gateway);

      expect(await service.copyPrompt('Oi'), isTrue);
      expect(gateway.copied, ['Oi']);

      gateway.copyThrows = true;
      expect(await service.copyPrompt('Tchau'), isFalse);
    });
  });

  group('AiHandoffService openApp', () {
    test('delegates to website hand-off on web', () async {
      final gateway = _FakeGateway(isWeb: true);
      final service = AiHandoffService(gateway: gateway);

      final result = await service.openApp(AiAssistant.chatgpt, 'Oi');

      expect(result.opened, isTrue);
      expect(result.copied, isTrue);
      expect(result.needsPaste, isFalse);
      expect(gateway.inAppCalls, isEmpty);
      expect(gateway.websiteCalls.single, AiAssistant.chatgpt.websiteUri('Oi'));
    });

    test('copies prompt and opens installed non-prefill app', () async {
      final gateway = _FakeGateway()..installedIds = {'gemini'};
      final service = AiHandoffService(gateway: gateway);

      final result = await service.openApp(AiAssistant.gemini, 'Oi');

      expect(result.opened, isTrue);
      expect(result.copied, isTrue);
      expect(result.needsPaste, isTrue);
      expect(gateway.copied, ['Oi']);
      expect(gateway.inAppCalls.single.$1, AiAssistant.gemini);
      expect(gateway.inAppCalls.single.$2.scheme, 'googlegemini');
      expect(gateway.websiteCalls, isEmpty);
    });

    test('prefill app carries the prompt in its universal link', () async {
      final gateway = _FakeGateway()..installedIds = {'claude'};
      final service = AiHandoffService(gateway: gateway);

      final result = await service.openApp(AiAssistant.claude, 'Oi');

      expect(result.needsPaste, isFalse);
      final uri = gateway.inAppCalls.single.$2;
      expect(uri.host, 'claude.ai');
      expect(uri.path, '/new');
      expect(uri.queryParameters['q'], 'Oi');
    });

    test('falls back to the website when app launch returns false', () async {
      final gateway = _FakeGateway()..inAppResult = false;
      final service = AiHandoffService(gateway: gateway);

      final result = await service.openApp(AiAssistant.gemini, 'Oi');

      expect(result.opened, isTrue);
      expect(gateway.inAppCalls, hasLength(1));
      expect(gateway.websiteCalls.single.host, 'gemini.google.com');
    });

    test('falls back to the website when app launch throws', () async {
      final gateway = _FakeGateway()..inAppThrows = true;
      final service = AiHandoffService(gateway: gateway);

      final result = await service.openApp(AiAssistant.deepseek, 'Oi');

      expect(result.opened, isTrue);
      expect(gateway.websiteCalls.single.host, 'chat.deepseek.com');
    });

    test('reports closed when app and website launches both fail', () async {
      final gateway = _FakeGateway()
        ..inAppResult = false
        ..websiteResult = false;
      final service = AiHandoffService(gateway: gateway);

      final result = await service.openApp(AiAssistant.chatgpt, 'Oi');

      expect(result.opened, isFalse);
      expect(gateway.copied, ['Oi']);
    });

    test('website fallback also handles a thrown launch error', () async {
      final gateway = _FakeGateway()
        ..inAppResult = false
        ..websiteThrows = true;
      final service = AiHandoffService(gateway: gateway);

      final result = await service.openApp(AiAssistant.chatgpt, 'Oi');

      expect(result.opened, isFalse);
    });

    test('still opens the app when clipboard copy fails', () async {
      final gateway = _FakeGateway()..copyThrows = true;
      final service = AiHandoffService(gateway: gateway);

      final result = await service.openApp(AiAssistant.chatgpt, 'Oi');

      expect(result.opened, isTrue);
      expect(result.copied, isFalse);
      expect(gateway.inAppCalls, hasLength(1));
    });
  });

  group('AiHandoffService openWebsite', () {
    test('copies prompt and opens the assistant website', () async {
      final gateway = _FakeGateway();
      final service = AiHandoffService(gateway: gateway);

      final result = await service.openWebsite(AiAssistant.chatgpt, 'Oi');

      expect(result.opened, isTrue);
      expect(result.copied, isTrue);
      expect(result.needsPaste, isFalse);
      expect(gateway.copied, ['Oi']);
      final uri = gateway.websiteCalls.single;
      expect(uri.host, 'chatgpt.com');
      expect(uri.queryParameters['q'], 'Oi');
    });

    test('marks non-prefill assistants as needing paste', () async {
      final gateway = _FakeGateway();
      final service = AiHandoffService(gateway: gateway);

      final result = await service.openWebsite(AiAssistant.deepseek, 'Oi');

      expect(result.needsPaste, isTrue);
      expect(result.copied, isTrue);
      expect(gateway.websiteCalls.single.host, 'chat.deepseek.com');
    });

    test('reports failures from launch result or exception', () async {
      final gateway = _FakeGateway()..websiteResult = false;
      final service = AiHandoffService(gateway: gateway);

      expect(
        (await service.openWebsite(AiAssistant.gemini, 'Oi')).opened,
        false,
      );

      gateway.websiteThrows = true;
      expect(
        (await service.openWebsite(AiAssistant.gemini, 'Oi')).opened,
        false,
      );
    });

    test('reports clipboard failure but still opens the website', () async {
      final gateway = _FakeGateway()..copyThrows = true;
      final service = AiHandoffService(gateway: gateway);

      final result = await service.openWebsite(AiAssistant.claude, 'Oi');

      expect(result.opened, isTrue);
      expect(result.copied, isFalse);
    });
  });

  group('PlatformAiHandoffGateway', () {
    const appChannel = MethodChannel('boardpocket/ai_apps');
    const urlChannel = MethodChannel('plugins.flutter.io/url_launcher');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    setUp(() {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      messenger.setMockMethodCallHandler(appChannel, null);
      messenger.setMockMethodCallHandler(urlChannel, null);
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    });

    tearDown(() {
      debugDefaultTargetPlatformOverride = null;
      messenger.setMockMethodCallHandler(appChannel, null);
      messenger.setMockMethodCallHandler(urlChannel, null);
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    });

    test('Android detects installed AI packages through the channel', () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(appChannel, (call) async {
        calls.add(call);
        if (call.method == 'installedAiApps') {
          return [
            'com.openai.chatgpt',
            'com.anthropic.claude',
            'com.example.other',
          ];
        }
        return null;
      });
      const gateway = PlatformAiHandoffGateway();

      expect(await gateway.installedAppIds(), {'chatgpt', 'claude'});
      expect(calls.single.method, 'installedAiApps');
      expect(gateway.isWeb, isFalse);
    });

    test('Android detection tolerates a null package list', () async {
      messenger.setMockMethodCallHandler(appChannel, (call) async => null);
      const gateway = PlatformAiHandoffGateway();

      expect(await gateway.installedAppIds(), isEmpty);
    });

    test('Android launches prefilling apps with URL and package', () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(appChannel, (call) async {
        calls.add(call);
        return call.method == 'openApp';
      });
      const gateway = PlatformAiHandoffGateway();

      final uri = AiAssistant.chatgpt.appLaunchUri('Oi');
      expect(await gateway.launchInApp(AiAssistant.chatgpt, uri), isTrue);
      final args = calls.single.arguments as Map;
      expect(args['package'], 'com.openai.chatgpt');
      expect(args['url'], uri.toString());
    });

    test('Android launches non-prefill apps without a URL', () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(appChannel, (call) async {
        calls.add(call);
        return true;
      });
      const gateway = PlatformAiHandoffGateway();

      expect(
        await gateway.launchInApp(
          AiAssistant.gemini,
          AiAssistant.gemini.appLaunchUri('Oi'),
        ),
        isTrue,
      );
      final args = calls.single.arguments as Map;
      expect(args['package'], 'com.google.android.apps.bard');
      expect(args.containsKey('url'), isFalse);
    });

    test('Android falls back to url_launcher when channel fails', () async {
      final urlCalls = <MethodCall>[];
      messenger.setMockMethodCallHandler(appChannel, (call) async {
        if (call.method == 'openApp') return false;
        return null;
      });
      messenger.setMockMethodCallHandler(urlChannel, (call) async {
        urlCalls.add(call);
        return true;
      });
      const gateway = PlatformAiHandoffGateway();

      final uri = AiAssistant.chatgpt.appLaunchUri('Oi');
      expect(await gateway.launchInApp(AiAssistant.chatgpt, uri), isTrue);
      expect(urlCalls, hasLength(1));
      expect((urlCalls.single.arguments as Map)['url'], uri.toString());
    });

    test('Android falls back when the method channel throws', () async {
      final urlCalls = <MethodCall>[];
      messenger.setMockMethodCallHandler(appChannel, (call) async {
        throw PlatformException(code: 'error');
      });
      messenger.setMockMethodCallHandler(urlChannel, (call) async {
        urlCalls.add(call);
        return true;
      });
      const gateway = PlatformAiHandoffGateway();

      expect(
        await gateway.launchInApp(AiAssistant.deepseek, Uri.parse('dpsk://x')),
        isTrue,
      );
      expect(urlCalls, hasLength(1));
    });

    test('iOS detects installed apps by querying schemes', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final queried = <String>[];
      messenger.setMockMethodCallHandler(urlChannel, (call) async {
        if (call.method == 'canLaunch') {
          final url = (call.arguments as Map)['url'] as String;
          queried.add(url);
          return url == 'chatgpt://' || url == 'claude://';
        }
        return false;
      });
      const gateway = PlatformAiHandoffGateway();

      expect(await gateway.installedAppIds(), {'chatgpt', 'claude'});
      expect(queried, contains('chatgpt://'));
      expect(queried, isNot(contains('openai://')));
      expect(queried, containsAll(['googlegemini://', 'claude://', 'dpsk://']));
    });

    test('iOS scheme query errors count as not installed', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      messenger.setMockMethodCallHandler(urlChannel, (call) async {
        throw PlatformException(code: 'error');
      });
      const gateway = PlatformAiHandoffGateway();

      expect(await gateway.installedAppIds(), isEmpty);
    });

    test('iOS launch uses url_launcher', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final urlCalls = <MethodCall>[];
      messenger.setMockMethodCallHandler(urlChannel, (call) async {
        urlCalls.add(call);
        return true;
      });
      const gateway = PlatformAiHandoffGateway();

      final uri = AiAssistant.claude.appLaunchUri('Oi');
      expect(await gateway.launchInApp(AiAssistant.claude, uri), isTrue);
      expect((urlCalls.single.arguments as Map)['url'], uri.toString());
    });

    test('unsupported platforms report no installed apps', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      const gateway = PlatformAiHandoffGateway();

      expect(await gateway.installedAppIds(), isEmpty);
    });

    test('launchWebsite opens externally', () async {
      final urlCalls = <MethodCall>[];
      messenger.setMockMethodCallHandler(urlChannel, (call) async {
        urlCalls.add(call);
        return true;
      });
      const gateway = PlatformAiHandoffGateway();

      expect(
        await gateway.launchWebsite(AiAssistant.claude.websiteUri('Oi')),
        isTrue,
      );
      expect(
        (urlCalls.single.arguments as Map)['url'],
        AiAssistant.claude.websiteUri('Oi').toString(),
      );
    });

    test('copyText writes to the system clipboard', () async {
      String? copied;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      });
      const gateway = PlatformAiHandoffGateway();

      await gateway.copyText('prompt copiado');
      expect(copied, 'prompt copiado');
    });
  });

  group('AI handoff native configuration', () {
    test('Android queries only the four AI packages', () {
      final manifest = File('android/app/src/main/AndroidManifest.xml')
          .readAsStringSync();
      for (final pkg in [
        'com.google.android.apps.bard',
        'com.openai.chatgpt',
        'com.anthropic.claude',
        'com.deepseek.chat',
      ]) {
        expect(manifest, contains('<package android:name="$pkg" />'));
      }
      expect(manifest, isNot(contains('QUERY_ALL_PACKAGES')));
    });

    test('iOS declares every queried AI scheme', () {
      final plist = File('ios/Runner/Info.plist').readAsStringSync();
      expect(plist, contains('<key>LSApplicationQueriesSchemes</key>'));
      for (final scheme in [
        'chatgpt',
        'openai',
        'claude',
        'googlegemini',
        'dpsk',
      ]) {
        expect(plist, contains('<string>$scheme</string>'));
      }
    });

    test('Android activity exposes the detection and launch channel', () {
      final activity = File(
        'android/app/src/main/kotlin/com/example/boardpocket/MainActivity.kt',
      ).readAsStringSync();
      expect(activity, contains('boardpocket/ai_apps'));
      expect(activity, contains('installedAiApps'));
      expect(activity, contains('openApp'));
    });
  });
}
