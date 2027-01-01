import 'dart:convert';

import 'package:brotli/brotli.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'catalog_game.dart';
import 'catalog_migrations.dart';
import 'catalog_snapshot.dart';

export 'catalog_game.dart';
export 'catalog_migrations.dart';
export 'catalog_snapshot.dart';

/// Loads raw catalog text. Injectable for tests; defaults read the
/// bundled index / compressed full base from the asset bundle.
typedef CatalogLoader = Future<String> Function();

/// Offline catalog (~3.6k games) in two layers: a light search index
/// (`assets/database/index.json`, ~0.7 MB) bundled in the app and
/// loaded by [load], and the full base with description + rules,
/// downloaded once on explicit user request (snapshot, see
/// catalog_snapshot.dart) and read by [fullGame]. Without the
/// downloaded base, search/covers/add still work from the index and
/// [fullGame] falls back to the index entry (no description/rules);
/// the UI offers the download contextually instead of blocking.
/// Regenerate the index with `dart run tool/build_catalog.dart` and
/// the snapshot with `make catalog-snapshot`.
///
/// Usage: `await service.load()` once (e.g. when the add-game flow
/// opens), then use the synchronous [search]/[bySlug] for typeahead.
/// [search] and [bySlug] never trigger a load themselves: before [load]
/// completes they return an empty list / `null`.
///
/// Failure policy: a missing asset, invalid JSON, or a non-list top
/// level never throws — [load] resolves to an empty list (the catalog
/// simply offers no suggestions and manual entry remains the fallback).
/// P1-06: only a successful (non-empty) load is cached; a failure is
/// retried on the next [load]/[fullGame] instead of pinning the
/// catalog empty for the whole session.
class CatalogService {
  CatalogService({
    CatalogLoader? loader,
    this._fullLoader,
    CatalogOverlayStore? overlayStore,
    CatalogSnapshotStore? snapshotStore,
  }) : _loader = loader ?? (() => rootBundle.loadString(indexPath)),
       // Overlay (online migrations) + downloaded snapshot only for
       // the real catalog or when explicitly injected; plain loader
       // tests stay index-only.
       _overlayStore =
           overlayStore ?? (loader == null ? SharedPrefsOverlayStore() : null),
       _snapshotStore =
           snapshotStore ??
           (loader == null ? FileCatalogSnapshotStore() : null);

  static const String indexPath = 'assets/database/index.json';

  /// Back-compat alias: the light index is what [load] reads.
  static const String assetPath = indexPath;

  final CatalogLoader _loader;

  /// Injected full-base loader serving plain JSON (tests); `null`
  /// means the downloaded snapshot is read instead.
  final CatalogLoader? _fullLoader;
  final CatalogOverlayStore? _overlayStore;
  final CatalogSnapshotStore? _snapshotStore;
  CatalogOverlay _overlay = CatalogOverlay();
  CatalogSnapshotMeta? _snapshotMeta;

  /// Last overlay loaded from storage (games + rule presets).
  CatalogOverlay get overlay => _overlay;

  /// Effective catalog version: snapshot and overlay, whichever is
  /// ahead (0 = bundled index only, nothing downloaded/applied).
  int get catalogVersion {
    final snapshot = _snapshotMeta?.version ?? 0;
    return snapshot > _overlay.version ? snapshot : _overlay.version;
  }

  /// Downloaded-base meta, once [load]/[hasFullBase] resolved it.
  CatalogSnapshotMeta? get snapshotMeta => _snapshotMeta;

  /// Whether the full base is on device (description/rules offline).
  Future<bool> hasFullBase() async {
    if (_fullLoader != null) return true;
    if (_snapshotStore == null) return false;
    _snapshotMeta = await _snapshotStore.meta();
    return _snapshotMeta != null;
  }

  /// Drops cached index/full base so the next [load]/[fullGame]
  /// re-reads after a download or deletion of the base.
  void refresh() {
    _loadFuture = null;
    _fullFuture = null;
    _completed = false;
  }

  Future<Map<String, CatalogGame>>? _fullFuture;

  Future<List<CatalogGame>>? _loadFuture;
  List<_IndexedGame> _index = const [];
  Map<String, CatalogGame> _bySlug = const {};

  /// Whether a [load] attempt has completed (successfully or with
  /// an empty catalog after a failure, which stays retryable).
  bool get isLoaded => _completed;

  bool _completed = false;

  /// All loaded games, sorted by name; empty before [load] completes.
  List<CatalogGame> get games =>
      List.unmodifiable(_index.map((entry) => entry.game));

  /// Loads and parses the catalog, caching the future so repeated or
  /// concurrent calls share a single load. Parsing runs via [compute]
  /// so a large base does not block the UI isolate.
  Future<List<CatalogGame>> load() {
    return _loadFuture ??= _load();
  }

  Future<List<CatalogGame>> _load() async {
    List<CatalogGame> games;
    try {
      games = const [];
      if (_snapshotStore != null) {
        // Downloaded snapshot carries a fresher index than the APK.
        _snapshotMeta = await _snapshotStore.meta();
        if (_snapshotMeta != null) {
          final indexBytes = await _snapshotStore.readIndex();
          if (indexBytes != null) {
            // Parse off the UI isolate: on weak devices decompressing
            // + decoding the index inline janks search/score opening.
            games = await compute(parseCompressedCatalog, indexBytes);
          }
        }
      }
      if (games.isEmpty) {
        final raw = await _loader();
        games = raw.trim().isEmpty
            ? const []
            : await compute(parseCatalogJson, raw);
      }
      if (_overlayStore != null) {
        _overlay = await _overlayStore.load();
        games = mergeOverlay(games, _overlay);
      }
    } catch (_) {
      // Missing asset or loader failure: empty catalog, never throw.
      games = const [];
    }
    _index = [
      for (var i = 0; i < games.length; i++)
        _IndexedGame(
          games[i],
          normalizeForSearch(games[i].name),
          normalizeForSearch(games[i].slug),
          i,
          [for (final alias in games[i].aliases) normalizeForSearch(alias)],
        ),
    ];
    _bySlug = {for (final game in games) game.slug.toLowerCase(): game};
    _completed = true;
    if (games.isEmpty) {
      // P1-06: do not cache failure/empty — next load() retries.
      _loadFuture = null;
    }
    return games;
  }

  /// Synchronous search over the loaded catalog; call [load] first.
  ///
  /// Matching is case- and diacritic-insensitive over name and slug.
  /// Ranking: name/slug prefix, then start of a word, then substring,
  /// then all query words present; ties break alphabetically by name.
  /// An empty/blank [query] returns the first [limit] games by name.
  /// Returns an empty list when the catalog is not loaded yet or
  /// [limit] is not positive.
  List<CatalogGame> search(String query, {int limit = 20}) {
    if (limit <= 0 || _index.isEmpty) return const [];
    final normalizedQuery = normalizeForSearch(query);
    if (normalizedQuery.isEmpty) {
      return [for (final entry in _index.take(limit)) entry.game];
    }

    final scored = <(int, int, _IndexedGame)>[]; // (tier, slugOnly, entry)
    for (var i = 0; i < _index.length; i++) {
      final entry = _index[i];
      final nameTier = _matchTier(entry.normalizedName, normalizedQuery);
      final slugTier = _matchTier(entry.normalizedSlug, normalizedQuery);
      int? tier;
      var slugOnly = 0;
      if (nameTier != null && (slugTier == null || nameTier <= slugTier)) {
        tier = nameTier;
      } else if (slugTier != null) {
        tier = slugTier;
        slugOnly = 1;
      } else if (_allWordsPresent(entry, normalizedQuery)) {
        tier = 3;
      }
      if (tier == null) {
        for (final alias in entry.normalizedAliases) {
          final aliasTier = _matchTier(alias, normalizedQuery);
          if (aliasTier != null) {
            tier = aliasTier == 0
                ? 0
                : aliasTier == 1
                ? 1
                : 2;
            slugOnly = 1;
            break;
          }
        }
      }
      if (tier != null) scored.add((tier, slugOnly, entry));
    }
    // _index is name-sorted; Dart's sort is not stable, so carry the
    // original position through the entry to keep alphabetical ties.
    scored.sort((a, b) {
      final byTier = a.$1.compareTo(b.$1);
      if (byTier != 0) return byTier;
      final bySlugOnly = a.$2.compareTo(b.$2);
      if (bySlugOnly != 0) return bySlugOnly;
      return a.$3.position.compareTo(b.$3.position);
    });
    return [for (final hit in scored.take(limit)) hit.$3.game];
  }

  /// Exact slug lookup in the index (case-insensitive); `null` when
  /// not loaded or not found. Index entries have no description/rules.
  CatalogGame? bySlug(String slug) => _bySlug[slug.trim().toLowerCase()];

  /// Finds a catalog entry by name, slug or alias, ignoring case,
  /// accents and spacing differences ("Flipper7" matches "Flip 7").
  CatalogGame? findByTitle(String title) {
    final normalized = normalizeForSearch(title);
    if (normalized.isEmpty) return null;
    final compact = normalized.replaceAll(' ', '');
    for (final entry in _index) {
      if (entry.normalizedName == normalized ||
          entry.normalizedSlug == normalized ||
          entry.normalizedName.replaceAll(' ', '') == compact) {
        return entry.game;
      }
      for (final alias in entry.normalizedAliases) {
        if (alias == normalized || alias.replaceAll(' ', '') == compact) {
          return entry.game;
        }
      }
    }
    return null;
  }

  /// Resolves the catalog entry for a collection game: exact slug first,
  /// then title/alias fallback for manually added or older rows.
  CatalogGame? findGame({String? slug, String? title}) {
    if (slug != null && slug.trim().isNotEmpty) {
      final bySlugEntry = bySlug(slug);
      if (bySlugEntry != null) return bySlugEntry;
    }
    if (title != null && title.trim().isNotEmpty) {
      return findByTitle(title);
    }
    return null;
  }

  /// Full entry (description + rules) for [slug], decompressing and
  /// parsing the full base in an isolate on first use and caching it.
  /// Falls back to the index entry when the full base is unavailable.
  Future<CatalogGame?> fullGame(String slug) async {
    final key = slug.trim().toLowerCase();
    _fullFuture ??= _loadFull();
    final full = await _fullFuture!;
    return full[key] ?? bySlug(slug);
  }

  Future<Map<String, CatalogGame>> _loadFull() async {
    try {
      List<CatalogGame> games;
      if (_fullLoader != null) {
        games = await compute(parseCatalogJson, await _fullLoader());
      } else if (_snapshotStore != null) {
        _snapshotMeta = await _snapshotStore.meta();
        final bytes = _snapshotMeta == null
            ? null
            : await _snapshotStore.readFullBase();
        // No downloaded base: index entries are the fallback and
        // the UI invites the download; never an error.
        games = bytes == null
            ? const []
            : await compute(parseCompressedCatalog, bytes);
      } else {
        games = const [];
      }
      if (_overlayStore != null && _overlay.version == 0) {
        _overlay = await _overlayStore.load();
      }
      games = mergeOverlay(games, _overlay);
      if (games.isEmpty) {
        // P1-06: truncated/corrupt base is not cached; retry later
        // and fall back to index entries meanwhile.
        _fullFuture = null;
        return const {};
      }
      return {for (final game in games) game.slug.toLowerCase(): game};
    } catch (_) {
      _fullFuture = null;
      return const {};
    }
  }

  /// 0 = prefix, 1 = start of a word, 2 = substring, `null` = no match.
  static int? _matchTier(String normalized, String normalizedQuery) {
    if (normalized.startsWith(normalizedQuery)) return 0;
    if (' $normalized'.contains(' $normalizedQuery')) return 1;
    if (normalized.contains(normalizedQuery)) return 2;
    return null;
  }

  static bool _allWordsPresent(_IndexedGame entry, String normalizedQuery) {
    final words = normalizedQuery.split(' ');
    if (words.length < 2) return false;
    return words.every(
      (word) =>
          entry.normalizedName.contains(word) ||
          entry.normalizedSlug.contains(word) ||
          entry.normalizedAliases.any((alias) => alias.contains(word)),
    );
  }
}

class _IndexedGame {
  const _IndexedGame(
    this.game,
    this.normalizedName,
    this.normalizedSlug,
    this.position,
    this.normalizedAliases,
  );

  final CatalogGame game;
  final String normalizedName;
  final String normalizedSlug;

  /// Normalized aliases, empty for most entries.
  final List<String> normalizedAliases;

  /// Position in the name-sorted index, for stable alphabetical ties.
  final int position;
}

/// Parses the raw `games.json` content into games sorted by
/// [normalizeForSearch]d name. Top-level so it can run via [compute].
///
/// Invalid JSON or a non-list top level yields an empty list; entries
/// that are not objects or have an empty name are skipped.
List<CatalogGame> parseCatalogJson(String raw) {
  Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } on FormatException {
    return const [];
  }
  if (decoded is! List) return const [];
  final games = <CatalogGame>[];
  final seenSlugs = <String>{};
  for (final entry in decoded) {
    if (entry is! Map) continue;
    final map = entry.cast<String, dynamic>();
    final game =
        map.containsKey('descricao') || map.containsKey('regras_markdown')
        ? CatalogGame.fromJson(map)
        : CatalogGame.fromIndexJson(map);
    if (game.name.trim().isEmpty) continue;
    // P1-06 validation: duplicate slugs keep the first entry only.
    if (!seenSlugs.add(game.slug.toLowerCase())) continue;
    games.add(game);
  }
  games.sort(
    (a, b) => normalizeForSearch(a.name).compareTo(normalizeForSearch(b.name)),
  );
  return games;
}

const _diacritics = <String, String>{
  'á': 'a',
  'à': 'a',
  'â': 'a',
  'ã': 'a',
  'ä': 'a',
  'å': 'a',
  'ā': 'a',
  'é': 'e',
  'è': 'e',
  'ê': 'e',
  'ë': 'e',
  'ē': 'e',
  'í': 'i',
  'ì': 'i',
  'î': 'i',
  'ï': 'i',
  'ī': 'i',
  'ó': 'o',
  'ò': 'o',
  'ô': 'o',
  'õ': 'o',
  'ö': 'o',
  'ø': 'o',
  'ō': 'o',
  'ú': 'u',
  'ù': 'u',
  'û': 'u',
  'ü': 'u',
  'ū': 'u',
  'ý': 'y',
  'ÿ': 'y',
  'ç': 'c',
  'ñ': 'n',
  'ß': 'ss',
  'æ': 'ae',
  'œ': 'oe',
  'đ': 'd',
  'ł': 'l',
  'þ': 'th',
  'š': 's',
  'ž': 'z',
  'č': 'c',
};

/// Normalizes text for search and duplicate detection: lowercases,
/// strips common Portuguese/Spanish diacritics (precomposed and
/// combining forms), and collapses every run of non-alphanumeric
/// characters to a single space.
///
/// `"Edição: Ação!"` → `"edicao acao"`, `"10-days"` → `"10 days"`.
String normalizeForSearch(String input) {
  final buffer = StringBuffer();
  for (final rune in input.toLowerCase().runes) {
    // Drop combining diacritical marks (decomposed accents).
    if (rune >= 0x0300 && rune <= 0x036F) continue;
    final char = String.fromCharCode(rune);
    buffer.write(_diacritics[char] ?? char);
  }
  return buffer.toString().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
}

/// Decompresses the Brotli full base and parses it. Top-level so it
/// can run via [compute]. Invalid content yields an empty list.
List<CatalogGame> parseCompressedCatalog(List<int> compressed) {
  try {
    return parseCatalogJson(brotli.decodeToString(compressed));
  } catch (_) {
    return const [];
  }
}
