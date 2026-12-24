import 'package:url_launcher/url_launcher.dart';

import 'store_search.dart';

/// Builds YouTube search and video links for tutorials in the app's language.
///
/// These are plain YouTube URLs, not API calls: no key is involved and nothing
/// plays inside the app. Opening a link hands off to the YouTube app when it is
/// installed, or to a browser tab otherwise.
class TutorialSearch {
  const TutorialSearch._();

  /// Localized search terms for tutorial videos about [title].
  static String searchQuery(String title, String languageCode) {
    final game = title.trim();
    return switch (languageCode) {
      'pt' => '$game tutorial como jogar',
      'es' => '$game tutorial cómo jugar',
      _ => '$game tutorial how to play',
    };
  }

  /// YouTube interface language for [languageCode] (`pt-BR`, `en` or `es`).
  static String interfaceLanguage(String languageCode) =>
      switch (languageCode) {
        'pt' => 'pt-BR',
        'es' => 'es',
        _ => 'en',
      };

  /// `Accept-Language` header matching the requested search language.
  static String acceptLanguage(String languageCode) => switch (languageCode) {
    'pt' => 'pt-BR,pt;q=0.9,en;q=0.5',
    'es' => 'es-ES,es;q=0.9,en;q=0.5',
    _ => 'en-US,en;q=0.9',
  };

  /// YouTube search URL for [title] in the given language.
  static Uri youtube(String title, String languageCode) =>
      Uri.https('www.youtube.com', '/results', {
        'search_query': searchQuery(title, languageCode),
        'hl': interfaceLanguage(languageCode),
      });

  /// Watch URL for a specific YouTube video.
  static Uri watch(String videoId) =>
      Uri.https('www.youtube.com', '/watch', {'v': videoId.trim()});

  /// Opens the localized YouTube search for [title] outside the app.
  /// [launcher] is injectable for tests.
  static Future<bool> open(
    String title,
    String languageCode, {
    Future<bool> Function(Uri, LaunchMode)? launcher,
  }) {
    if (title.trim().isEmpty) return Future.value(false);
    return StoreSearch.openExternal(
      youtube(title, languageCode),
      launcher: launcher,
    );
  }

  /// Opens a specific video outside the app. [launcher] is injectable for
  /// tests.
  static Future<bool> openVideo(
    String videoId, {
    Future<bool> Function(Uri, LaunchMode)? launcher,
  }) {
    if (videoId.trim().isEmpty) return Future.value(false);
    return StoreSearch.openExternal(watch(videoId), launcher: launcher);
  }
}
