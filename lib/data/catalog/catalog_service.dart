import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'catalog_game.dart';

export 'catalog_game.dart';

/// Loads raw catalog text. Injectable for tests; defaults read the
/// bundled index / compressed full base from the asset bundle.
typedef CatalogLoader = Future<String> Function();

/// Offline catalog (~1.7k games) in two layers: a light search index
/// (`assets/database/index.json`, ~0.4 MB) loaded by [load], and the
/// full base with description + rules, gzip+base64 compressed and
/// split into ~800 KB text parts
/// (`assets/database/games.json.gz.b64.part01`, `part02`, ...;
/// ~9 MB total vs ~22 MB raw, each part small enough for text-only
/// push tooling), concatenated in order and decompressed in an
/// isolate only by [fullGame] when a game is
/// actually added. Regenerate both with `dart run tool/build_catalog.dart`.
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
  CatalogService({CatalogLoader? loader, CatalogLoader? fullLoader})
    : _loader = loader ?? (() => rootBundle.loadString(indexPath)),
      _fullLoader = fullLoader ?? loader ?? loadFullBaseParts,
      _fullIsCompressed = fullLoader == null && loader == null;

  static const String indexPath = 'assets/database/index.json';

  /// Prefix of the compressed full-base parts; part `n` (1-based) is
  /// `'$fullPartPrefix${n.toString().padLeft(2, '0')}'`.
  static const String fullPartPrefix = 'assets/database/games.json.gz.b64.part';

  static String fullPartPath(int part) =>
      '$fullPartPrefix${part.toString().padLeft(2, '0')}';

  /// Back-compat alias: the light index is what [load] reads.
  static const String assetPath = indexPath;

  final CatalogLoader _loader;
  final CatalogLoader _fullLoader;
  final bool _fullIsCompressed;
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
      final raw = await _loader();
      games = raw.trim().isEmpty
          ? const []
          : await compute(parseCatalogJson, raw);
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
      final raw = await _fullLoader();
      final games = await compute(
        _fullIsCompressed ? parseCompressedCatalog : parseCatalogJson,
        raw,
      );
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
          entry.normalizedSlug.contains(word),
    );
  }
}

class _IndexedGame {
  const _IndexedGame(
    this.game,
    this.normalizedName,
    this.normalizedSlug,
    this.position,
  );

  final CatalogGame game;
  final String normalizedName;
  final String normalizedSlug;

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

/// Decompresses the gzip+base64 full base and parses it. Top-level so
/// it can run via [compute]. Invalid content yields an empty list.
List<CatalogGame> parseCompressedCatalog(String encoded) {
  try {
    final gz = base64Decode(encoded.trim());
    final bytes = GZipDecoder().decodeBytes(gz);
    return parseCatalogJson(utf8.decode(bytes));
  } catch (_) {
    return const [];
  }
}

/// Loads the compressed full base by concatenating its ~800 KB
/// base64 parts in order (`...part01`, `part02`, ...) until a part
/// is missing from the bundle. A missing first part rethrows, so
/// [CatalogService] falls back to index entries; a truncated set
/// fails base64/gzip decoding downstream with the same fallback.
Future<String> loadFullBaseParts([
  Future<String> Function(String path)? load,
]) async {
  final loadPart = load ?? rootBundle.loadString;
  final parts = <String>[];
  for (var part = 1; ; part++) {
    try {
      parts.add(await loadPart(CatalogService.fullPartPath(part)));
    } catch (_) {
      if (part == 1) rethrow;
      break;
    }
  }
  // P1-06 validation: every part but the last is generated at the
  // same size, and the concatenation must be well-formed base64.
  // A truncated middle part (partial push) fails here instead of
  // silently producing a corrupt base.
  for (var i = 0; i < parts.length - 1; i++) {
    if (parts[i].length != parts.first.length) {
      throw FormatException(
        'Catalog part ${i + 1} truncated: '
        '${parts[i].length} != ${parts.first.length}',
      );
    }
  }
  final joined = parts.join().trim();
  if (joined.isEmpty || joined.length % 4 != 0) {
    throw const FormatException('Catalog base is not valid base64 length');
  }
  return joined;
}
