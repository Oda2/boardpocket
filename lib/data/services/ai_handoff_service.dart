import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'store_search.dart';

/// AI assistants BoardPocket can hand a prompt off to.
///
/// The app never calls an AI API or sends the prompt itself: it copies the
/// prompt to the clipboard and opens the assistant's app (mobile) or website
/// (web / fallback). ChatGPT and Claude accept `?q=` on their websites, while
/// Gemini and DeepSeek require the user to paste the copied prompt.
enum AiAssistant {
  gemini(
    id: 'gemini',
    label: 'Gemini',
    androidPackage: 'com.google.android.apps.bard',
    iosSchemes: ['googlegemini://'],
    canPrefill: false,
  ),
  chatgpt(
    id: 'chatgpt',
    label: 'ChatGPT',
    androidPackage: 'com.openai.chatgpt',
    iosSchemes: ['chatgpt://', 'openai://'],
    canPrefill: true,
  ),
  claude(
    id: 'claude',
    label: 'Claude',
    androidPackage: 'com.anthropic.claude',
    iosSchemes: ['claude://'],
    canPrefill: true,
  ),
  deepseek(
    id: 'deepseek',
    label: 'DeepSeek',
    androidPackage: 'com.deepseek.chat',
    iosSchemes: ['dpsk://'],
    canPrefill: false,
  );

  const AiAssistant({
    required this.id,
    required this.label,
    required this.androidPackage,
    required this.iosSchemes,
    required this.canPrefill,
  });

  final String id;
  final String label;
  final String androidPackage;

  /// Schemes declared in `LSApplicationQueriesSchemes` and queried on iOS to
  /// detect whether the app is installed.
  final List<String> iosSchemes;

  /// Whether the assistant prefills its composer from a `?q=` URL parameter.
  final bool canPrefill;

  /// Assistant website, with the prompt prefilled when supported.
  Uri websiteUri(String prompt) {
    final trimmed = prompt.trim();
    return switch (this) {
      chatgpt => Uri.https('chatgpt.com', '/', {'q': trimmed}),
      claude => Uri.https('claude.ai', '/new', {'q': trimmed}),
      gemini => Uri.https('gemini.google.com', '/app'),
      deepseek => Uri.https('chat.deepseek.com', '/'),
    };
  }

  /// Link used to hand off to the installed mobile app. ChatGPT and Claude
  /// use universal links carrying the prompt; Gemini and DeepSeek open their
  /// custom scheme and rely on the copied prompt.
  Uri appLaunchUri(String prompt) => switch (this) {
    chatgpt || claude => websiteUri(prompt),
    gemini => Uri.parse('googlegemini://'),
    deepseek => Uri.parse('dpsk://chat/new'),
  };

  /// Schemes queried to detect the installed iOS app.
  List<Uri> get schemeUris => [
    for (final scheme in iosSchemes) Uri.parse(scheme),
  ];

  static AiAssistant? byId(String id) {
    for (final app in values) {
      if (app.id == id) return app;
    }
    return null;
  }
}

/// Outcome of one hand-off attempt.
class AiOpenResult {
  final bool opened;
  final bool copied;
  final bool needsPaste;

  const AiOpenResult({
    required this.opened,
    required this.copied,
    required this.needsPaste,
  });
}

/// Platform seam over installed-app detection, launching and the clipboard.
/// Tests inject a fake instead of touching platform channels.
abstract class AiHandoffGateway {
  bool get isWeb;
  Future<Set<String>> installedAppIds();
  Future<bool> launchInApp(AiAssistant app, Uri uri);
  Future<bool> launchWebsite(Uri uri);
  Future<void> copyText(String text);
}

/// Production gateway using a small Android method channel (package
/// visibility requires `<queries>` in the manifest) and url_launcher for
/// launching and iOS scheme detection.
class PlatformAiHandoffGateway implements AiHandoffGateway {
  const PlatformAiHandoffGateway();

  static const MethodChannel _channel = MethodChannel('boardpocket/ai_apps');

  @override
  bool get isWeb => kIsWeb;

  @override
  Future<Set<String>> installedAppIds() async {
    if (kIsWeb) return const {};
    if (defaultTargetPlatform == TargetPlatform.android) {
      final packages =
          await _channel.invokeListMethod<String>('installedAiApps') ??
          const <String>[];
      return {
        for (final app in AiAssistant.values)
          if (packages.contains(app.androidPackage)) app.id,
      };
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final installed = <String>{};
      for (final app in AiAssistant.values) {
        for (final schemeUri in app.schemeUris) {
          try {
            if (await canLaunchUrl(schemeUri)) {
              installed.add(app.id);
              break;
            }
          } catch (_) {
            // A failed scheme query just means "not available" here.
          }
        }
      }
      return installed;
    }
    return const {};
  }

  @override
  Future<bool> launchInApp(AiAssistant app, Uri uri) async {
    if (kIsWeb) return false;
    if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        final opened = await _channel.invokeMethod<bool>('openApp', {
          'package': app.androidPackage,
          if (app.canPrefill) 'url': uri.toString(),
        });
        if (opened == true) return true;
      } catch (_) {
        // Fall through to url_launcher below.
      }
    }
    return StoreSearch.openExternal(uri);
  }

  @override
  Future<bool> launchWebsite(Uri uri) => StoreSearch.openExternal(uri);

  @override
  Future<void> copyText(String text) =>
      Clipboard.setData(ClipboardData(text: text));
}

/// Orchestrates prompt copy + hand-off to an AI app or website.
class AiHandoffService {
  AiHandoffService({AiHandoffGateway? gateway})
    : _gateway = gateway ?? const PlatformAiHandoffGateway();

  final AiHandoffGateway _gateway;

  /// On the web there are no installed apps to detect: the tab always offers
  /// the assistants' websites.
  bool get isWeb => _gateway.isWeb;

  /// Installed assistants in display order. Empty on web, on unsupported
  /// platforms, or when detection fails (callers fall back to websites).
  Future<List<AiAssistant>> installedApps() async {
    if (_gateway.isWeb) return const [];
    try {
      final ids = await _gateway.installedAppIds();
      return [
        for (final app in AiAssistant.values)
          if (ids.contains(app.id)) app,
      ];
    } catch (_) {
      return const [];
    }
  }

  /// Copies [prompt] to the clipboard, returning whether it succeeded.
  Future<bool> copyPrompt(String prompt) async {
    try {
      await _gateway.copyText(prompt);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Mobile hand-off: copies the prompt, opens the installed app and falls
  /// back to the assistant's website when the app cannot be launched.
  Future<AiOpenResult> openApp(AiAssistant app, String prompt) async {
    if (_gateway.isWeb) return openWebsite(app, prompt);
    final copied = await copyPrompt(prompt);
    var opened = false;
    try {
      opened = await _gateway.launchInApp(app, app.appLaunchUri(prompt));
    } catch (_) {
      opened = false;
    }
    if (!opened) {
      try {
        opened = await _gateway.launchWebsite(app.websiteUri(prompt));
      } catch (_) {
        opened = false;
      }
    }
    return AiOpenResult(
      opened: opened,
      copied: copied,
      needsPaste: !app.canPrefill,
    );
  }

  /// Hand-off to the assistant's website (used on web and when no AI app is
  /// installed on mobile).
  Future<AiOpenResult> openWebsite(AiAssistant app, String prompt) async {
    // Start the launch and the copy in the same user gesture: on the web,
    // awaiting the clipboard first could let popup blockers reject the new
    // tab.
    final copiedFuture = copyPrompt(prompt);
    Future<bool> launchFuture;
    try {
      launchFuture = _gateway.launchWebsite(app.websiteUri(prompt));
    } catch (_) {
      launchFuture = Future.value(false);
    }
    final copied = await copiedFuture;
    var opened = false;
    try {
      opened = await launchFuture;
    } catch (_) {
      opened = false;
    }
    return AiOpenResult(
      opened: opened,
      copied: copied,
      needsPaste: !app.canPrefill,
    );
  }
}
