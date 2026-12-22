/// Category normalization (P2-13): one canonical key per category so
/// case/accent/locale variants of the same category never duplicate
/// filter chips or split a filter.
///
/// Stored values are not rewritten in the database (old backups keep
/// whatever they carry); normalization happens where categories are
/// listed and matched: provider chip lists, provider filters, the
/// repository/database category queries and the localized label.
library;

/// Known categories: folded variant (en/pt/es, with or without
/// accents/case) → canonical stored value. The canonical values are
/// the ones the add-game form writes.
const Map<String, String> _canonicalByFolded = {
  'strategy': 'Strategy',
  'estrategia': 'Strategy',
  'party': 'Party',
  'festa': 'Party',
  'fiesta': 'Party',
  'euro': 'Euro',
  'solo': 'Solo',
  'co-op': 'Co-op',
  'coop': 'Co-op',
  'co operative': 'Co-op',
  'cooperative': 'Co-op',
  'cooperativo': 'Co-op',
  'abstract': 'Abstract',
  'abstrato': 'Abstract',
  'abstracto': 'Abstract',
  'family': 'Family',
  'familia': 'Family',
};

const Map<String, String> _accents = {
  'á': 'a',
  'à': 'a',
  'â': 'a',
  'ã': 'a',
  'ä': 'a',
  'å': 'a',
  'é': 'e',
  'è': 'e',
  'ê': 'e',
  'ë': 'e',
  'í': 'i',
  'ì': 'i',
  'î': 'i',
  'ï': 'i',
  'ó': 'o',
  'ò': 'o',
  'ô': 'o',
  'õ': 'o',
  'ö': 'o',
  'ø': 'o',
  'ú': 'u',
  'ù': 'u',
  'û': 'u',
  'ü': 'u',
  'ý': 'y',
  'ÿ': 'y',
  'ç': 'c',
  'ñ': 'n',
  'ß': 'ss',
  'æ': 'ae',
  'œ': 'oe',
};

/// Folds [value] for comparison: trims, collapses inner whitespace
/// (including `_` separators from legacy values), lowercases and
/// strips accents. `  Estratégia `, `ESTRATEGIA` and `estrategia`
/// all fold to `estrategia`; `deck_building` folds to
/// `deck building`.
String foldCategory(String value) {
  final collapsed = value
      .trim()
      .replaceAll('_', ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .toLowerCase();
  final buffer = StringBuffer();
  for (final char in collapsed.split('')) {
    buffer.write(_accents[char] ?? char);
  }
  return buffer.toString();
}

/// Identity key of a category: the folded canonical value for known
/// categories (so `Estratégia`, `strategy` and `STRATEGY` share the
/// key `strategy`), the folded value itself for custom categories.
String categoryKey(String value) {
  final folded = foldCategory(value);
  final canonical = _canonicalByFolded[folded];
  return canonical == null ? folded : foldCategory(canonical);
}

/// Canonical display/stored representative: the known category's
/// canonical value, or the trimmed original for a custom category
/// (the user's own casing is kept).
String canonicalCategory(String value) =>
    _canonicalByFolded[foldCategory(value)] ?? value.trim();

/// True when both values name the same category, ignoring case,
/// accents, spacing and locale variant.
bool sameCategory(String a, String b) => categoryKey(a) == categoryKey(b);

/// One representative per category in [values], blanks dropped,
/// sorted by identity key. Known categories collapse to their
/// canonical value; a custom category keeps the first spelling seen
/// (`Sci-Fi` before `sci-fi` stays `Sci-Fi`).
List<String> dedupeCategories(Iterable<String> values) {
  final byKey = <String, String>{};
  for (final value in values) {
    if (value.trim().isEmpty) continue;
    byKey.putIfAbsent(categoryKey(value), () => canonicalCategory(value));
  }
  final keys = byKey.keys.toList()..sort();
  return [for (final key in keys) byKey[key]!];
}
