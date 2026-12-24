import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// A storefront the user can search for a title in.
class StoreSearchEntry {
  final String id;
  final String label;
  final IconData icon;
  final Uri Function(String title) build;

  const StoreSearchEntry({
    required this.id,
    required this.label,
    required this.icon,
    required this.build,
  });
}

/// Builds "search this title here" links for the storefronts people actually
/// buy board games from.
///
/// These are plain web links, not APIs: nothing is fetched automatically, no
/// key or token is involved, and the app only opens the browser. That keeps the
/// app local-first and keeps it working even if a store changes its API.
///
/// Prices still have to be typed in by hand, because none of these expose a
/// free, key-less product search (Google retired the Shopping API and
/// Mercado Livre now answers 403 without OAuth credentials).
class StoreSearch {
  const StoreSearch._();

  /// Google web search, with "board game" appended to keep results on topic.
  static Uri google(String title) => Uri.https('www.google.com', '/search', {
    'q': '${title.trim()} board game',
  });

  /// Google Shopping tab (`udm=28`), same query shaping as [google].
  static Uri googleShopping(String title) => Uri.https(
    'www.google.com',
    '/search',
    {'q': '${title.trim()} board game', 'udm': '28'},
  );

  /// Amazon Brazil, or the US storefront when [brazil] is false.
  static Uri amazon(String title, {bool brazil = true}) => Uri.https(
    brazil ? 'www.amazon.com.br' : 'www.amazon.com',
    '/s',
    {'k': title.trim()},
  );

  /// Mercado Livre Brazilian marketplace. Search lives in the path
  /// (`/catan-jogo`), not in a `?q=` query — the query form lands on the
  /// home page instead of results.
  static Uri mercadoLivre(String title) {
    final slug = title
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    return Uri.https(
      'lista.mercadolivre.com.br',
      slug.isEmpty ? '/' : '/$slug',
    );
  }

  /// BoardGameGeek's search page.
  ///
  /// This is the website, not the XML API: the API is paid, but the page is
  /// free to open and is the best catalog for player counts and descriptions.
  static Uri boardGameGeek(String title) => Uri.https(
    'boardgamegeek.com',
    '/geeksearch.php',
    {'action': 'search', 'objecttype': 'boardgame', 'q': title.trim()},
  );

  /// BoardGameArena search page.
  ///
  /// Same reasoning as BoardGameGeek: a plain website link, no API involved,
  /// and BGA is the best place to actually play online.
  static Uri boardGameArena(String title) =>
      Uri.https('boardgamearena.net', '/game/list', {'search': title.trim()});

  /// The stores offered in the UI, marketplaces first (the order the
  /// wishlist long-press sheet presents them in).
  static const List<StoreSearchEntry> entries = [
    StoreSearchEntry(
      id: 'mercadolivre',
      label: 'Mercado Livre',
      icon: Icons.storefront,
      build: mercadoLivre,
    ),
    StoreSearchEntry(
      id: 'amazon',
      label: 'Amazon',
      icon: Icons.shopping_cart,
      build: amazon,
    ),
    StoreSearchEntry(
      id: 'google_shopping',
      label: 'Google Shopping',
      icon: Icons.shopping_bag_outlined,
      build: googleShopping,
    ),
    StoreSearchEntry(
      id: 'google',
      label: 'Google',
      icon: Icons.search,
      build: google,
    ),
    StoreSearchEntry(
      id: 'bgg',
      label: 'BoardGameGeek',
      icon: Icons.grid_view,
      build: boardGameGeek,
    ),
    StoreSearchEntry(
      id: 'bga',
      label: 'BoardGameArena',
      icon: Icons.public,
      build: boardGameArena,
    ),
  ];

  static StoreSearchEntry? byId(String id) {
    for (final entry in entries) {
      if (entry.id == id) return entry;
    }
    return null;
  }

  /// Normalizes a user-typed purchase link: trims, prepends `https://`
  /// when the scheme is missing (`amazon.com.br/...` typed by hand used
  /// to parse as a relative URI and never open). Returns null when the
  /// result is not an absolute http(s) URL with a host.
  static Uri? normalizePurchaseUrl(String? raw) {
    var value = raw?.trim() ?? '';
    if (value.isEmpty) return null;
    if (!value.contains('://')) value = 'https://$value';
    final uri = Uri.tryParse(value);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty ||
        !uri.host.contains('.')) {
      return null;
    }
    return uri;
  }

  /// Opens [uri] externally, falling back to the platform default mode
  /// when the external-application launch is refused (some Android
  /// browsers/custom tabs reject it). [launcher] is injectable for tests.
  static Future<bool> openExternal(
    Uri uri, {
    Future<bool> Function(Uri, LaunchMode)? launcher,
  }) async {
    final launch = launcher ?? ((u, mode) => launchUrl(u, mode: mode));
    try {
      if (await launch(uri, LaunchMode.externalApplication)) return true;
    } catch (_) {
      // Fall through to the default mode below.
    }
    try {
      return await launch(uri, LaunchMode.platformDefault);
    } catch (_) {
      return false;
    }
  }

  /// Opens the store's search page for [title] in the browser.
  static Future<bool> open(StoreSearchEntry entry, String title) async {
    if (title.trim().isEmpty) return false;
    return openExternal(entry.build(title));
  }
}
