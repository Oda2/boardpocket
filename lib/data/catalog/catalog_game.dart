import '../models/score_rule.dart';

/// Immutable model for one entry of the offline game catalog
/// (`assets/database/games.json`).
///
/// The JSON entries use Portuguese keys (`nome`, `descricao`,
/// `regras_markdown`, `ano_lancamento`, `pais`, `link_capa`,
/// `idioma_original`, `verificacao`) and the rules markdown of each
/// language starts with a small YAML frontmatter block carrying
/// `player_count`, `play_time`, `designer`, `bgg_id` and `verification`.
/// [CatalogGame.fromJson] extracts those fields and stores the rules
/// markdown already stripped of the frontmatter.
class CatalogGame {
  const CatalogGame({
    required this.name,
    required this.slug,
    this.descriptionEn = '',
    this.descriptionPt = '',
    this.rulesEn = '',
    this.rulesPt = '',
    this.playerCountLabel,
    this.playTimeLabel,
    this.designer,
    this.bggId,
    this.year,
    this.country,
    this.coverUrl,
    this.originalLanguage,
    this.verification,
    this.aliases = const [],
    this.scoringRule,
    this.scoringTarget,
  });

  /// Parses one entry of `games.json`.
  ///
  /// Tolerant by design: missing/empty optional fields become `null`
  /// (or `''` for descriptions/rules), `ano_lancamento` may be an int or
  /// a numeric string, and a missing `slug` is derived from the name.
  /// Frontmatter fields are read from whichever language provides them
  /// (English first, Portuguese filling the gaps).
  factory CatalogGame.fromJson(Map<String, dynamic> json) {
    final name = _asString(json['nome']) ?? '';
    final descriptions = _localizedMap(json['descricao']);
    final rules = _localizedMap(json['regras_markdown']);

    final rulesEnRaw = rules['en'] ?? '';
    final rulesPtRaw = rules['ptbr'] ?? '';

    // Merge frontmatter from both languages; English wins on conflicts.
    final frontmatter = <String, String>{
      ..._parseFrontmatter(rulesPtRaw),
      ..._parseFrontmatter(rulesEnRaw),
    };

    final slug = _asString(json['slug']);
    final scoring = _parseScoring(json['placar']);
    return CatalogGame(
      name: name,
      slug: (slug == null || slug.isEmpty) ? _slugify(name) : slug,
      descriptionEn: descriptions['en'] ?? '',
      descriptionPt: descriptions['ptbr'] ?? '',
      rulesEn: _stripFrontmatter(rulesEnRaw),
      rulesPt: _stripFrontmatter(rulesPtRaw),
      playerCountLabel: _nonEmpty(frontmatter['player_count']),
      playTimeLabel: _nonEmpty(frontmatter['play_time']),
      designer: _nonEmpty(frontmatter['designer']),
      bggId: int.tryParse(frontmatter['bgg_id'] ?? ''),
      year: _asInt(json['ano_lancamento']),
      country: _nonEmpty(_asString(json['pais'])),
      coverUrl: _nonEmpty(_asString(json['link_capa'])),
      originalLanguage: _nonEmpty(_asString(json['idioma_original'])),
      verification:
          _nonEmpty(_asString(json['verificacao'])) ??
          _nonEmpty(frontmatter['verification']),
      aliases: _stringList(json['apelidos']),
      scoringRule: scoring.$1,
      scoringTarget: scoring.$2,
    );
  }

  /// Parses one row of the light search index (`index.json`):
  /// nome/slug/capa/jogadores/tempo/designer/bgg_id/ano. Description
  /// and rules stay empty until the full base is loaded.
  factory CatalogGame.fromIndexJson(Map<String, dynamic> json) {
    final name = _asString(json['nome']) ?? '';
    final slug = _asString(json['slug']);
    final scoring = _parseScoring(json['placar']);
    return CatalogGame(
      name: name,
      slug: (slug == null || slug.isEmpty) ? _slugify(name) : slug,
      playerCountLabel: _nonEmpty(_asString(json['jogadores'])),
      playTimeLabel: _nonEmpty(_asString(json['tempo'])),
      designer: _nonEmpty(_asString(json['designer'])),
      bggId: _asInt(json['bgg_id']),
      year: _asInt(json['ano']),
      coverUrl: _nonEmpty(_asString(json['capa'])),
      aliases: _stringList(json['apelidos']),
      scoringRule: scoring.$1,
      scoringTarget: scoring.$2,
    );
  }

  final String name;
  final String slug;
  final String descriptionEn;
  final String descriptionPt;

  /// Rules markdown in English, without the YAML frontmatter.
  final String rulesEn;

  /// Rules markdown in Brazilian Portuguese, without the YAML frontmatter.
  final String rulesPt;

  /// Raw `player_count` from the frontmatter, e.g. `"2-4"` or `"2+"`.
  final String? playerCountLabel;

  /// Raw `play_time` from the frontmatter, e.g. `"20-30 min"`.
  final String? playTimeLabel;

  final String? designer;
  final int? bggId;
  final int? year;
  final String? country;
  final String? coverUrl;
  final String? originalLanguage;
  final String? verification;

  /// Alternative names for search (e.g. "Flipper 7" for Flip 7).
  final List<String> aliases;

  /// Optional scoring preset declared by the catalog entry. When present,
  /// the Score Keeper offers and pre-selects this rule for the game.
  final ScoreRule? scoringRule;

  /// Optional default target score for the game's scoring preset.
  final int? scoringTarget;

  /// Minimum player count parsed from [playerCountLabel].
  ///
  /// `"2-4"` → 2, `"2+"` → 2, `"1"` → 1, `"2-4 jogadores"` → 2,
  /// `"até 4"` → `null`. `null` when unknown/unparseable.
  int? get minPlayers => _parsePlayerRange(playerCountLabel).$1;

  /// Maximum player count parsed from [playerCountLabel].
  ///
  /// `"2-4"` → 4, `"2+"` → `null` (open-ended), `"1"` → 1,
  /// `"até 4"` → 4. `null` when unknown or open-ended.
  int? get maxPlayers => _parsePlayerRange(playerCountLabel).$2;

  /// Typical play time in minutes parsed from [playTimeLabel].
  ///
  /// Ranges use the rounded average: `"20-30 min"` → 25, `"45 min"` → 45,
  /// `"1-2 h"` → 90, `"1h30"` → 90. `null` when unknown/unparseable.
  int? get playTimeMinutes => _parsePlayTimeMinutes(playTimeLabel);

  /// Description for [languageCode] (`'pt'` → pt-BR, anything else →
  /// English), falling back to the other language when empty.
  String localizedDescription(String languageCode) =>
      _localized(languageCode, en: descriptionEn, pt: descriptionPt);

  /// Rules markdown for [languageCode] (`'pt'` → pt-BR, anything else →
  /// English), falling back to the other language when empty.
  String localizedRules(String languageCode) =>
      _localized(languageCode, en: rulesEn, pt: rulesPt);

  static String _localized(
    String languageCode, {
    required String en,
    required String pt,
  }) {
    final lang = languageCode.toLowerCase().split(RegExp('[-_]')).first;
    final preferred = lang == 'pt' ? pt : en;
    final fallback = lang == 'pt' ? en : pt;
    return preferred.trim().isNotEmpty ? preferred : fallback;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CatalogGame &&
          name == other.name &&
          slug == other.slug &&
          descriptionEn == other.descriptionEn &&
          descriptionPt == other.descriptionPt &&
          rulesEn == other.rulesEn &&
          rulesPt == other.rulesPt &&
          playerCountLabel == other.playerCountLabel &&
          playTimeLabel == other.playTimeLabel &&
          designer == other.designer &&
          bggId == other.bggId &&
          year == other.year &&
          country == other.country &&
          coverUrl == other.coverUrl &&
          originalLanguage == other.originalLanguage &&
          verification == other.verification &&
          _sameStrings(aliases, other.aliases) &&
          scoringRule == other.scoringRule &&
          scoringTarget == other.scoringTarget;

  @override
  int get hashCode => Object.hash(
    name,
    slug,
    descriptionEn,
    descriptionPt,
    rulesEn,
    rulesPt,
    playerCountLabel,
    playTimeLabel,
    designer,
    bggId,
    year,
    country,
    coverUrl,
    originalLanguage,
    verification,
    Object.hashAll(aliases),
    scoringRule,
    scoringTarget,
  );

  @override
  String toString() => 'CatalogGame($slug, "$name")';
}

// ---------------------------------------------------------------------------
// Parsing helpers
// ---------------------------------------------------------------------------

bool _sameStrings(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

List<String> _stringList(Object? value) {
  if (value is String) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? const [] : [trimmed];
  }
  if (value is List) {
    return [
      for (final item in value)
        if (item is String && item.trim().isNotEmpty) item.trim(),
    ];
  }
  return const [];
}

(ScoreRule?, int?) _parseScoring(Object? raw) {
  if (raw == null) return (null, null);
  String? ruleValue;
  int? target;
  if (raw is String) {
    ruleValue = raw;
  } else if (raw is Map) {
    ruleValue =
        raw['regra']?.toString() ??
        raw['rule']?.toString() ??
        raw['tipo']?.toString();
    target =
        _asInt(raw['meta']) ??
        _asInt(raw['target']) ??
        _asInt(raw['target_score']) ??
        _asInt(raw['pontos']);
  }
  final rule = _parseScoreRule(ruleValue);
  return (rule, target != null && target > 0 ? target : null);
}

ScoreRule? _parseScoreRule(String? raw) {
  final value = raw?.trim().toLowerCase();
  if (value == null || value.isEmpty) return null;
  return switch (value) {
    'standard' || 'padrao' || 'pontos' || 'points' => ScoreRule.standard,
    'lowest' ||
    'menor' ||
    'menor_pontuacao' ||
    'lowest_wins' => ScoreRule.lowest,
    'catan' => ScoreRule.catan,
    'cards' ||
    'cartas' ||
    'soma_cartas' ||
    'flip7' ||
    'flip-7' => ScoreRule.cards,
    'custom' || 'personalizado' || 'personalizada' => ScoreRule.custom,
    _ => null,
  };
}

String? _asString(Object? value) => value is String ? value : null;

int? _asInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim());
  return null;
}

String? _nonEmpty(String? value) {
  final trimmed = value?.trim();
  return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
}

/// Normalizes a `{en: ..., ptbr: ...}` map, also accepting `pt`, `pt-BR`
/// and `pt_BR` keys. Non-map values yield an empty map.
Map<String, String> _localizedMap(Object? value) {
  if (value is! Map) return const {};
  final result = <String, String>{};
  for (final entry in value.entries) {
    final text = entry.value;
    if (text is! String) continue;
    final key = entry.key.toString().toLowerCase().replaceAll('_', '-');
    if (key == 'en') {
      result['en'] = text;
    } else if (key == 'ptbr' || key == 'pt-br' || key == 'pt') {
      result['ptbr'] = text;
    }
  }
  return result;
}

final _frontmatterPattern = RegExp(
  r'^\uFEFF?---[ \t]*\r?\n(.*?)\r?\n(?:---|\.\.\.)[ \t]*(?:\r?\n|$)',
  dotAll: true,
);

/// Parses the simple `key: value` frontmatter at the start of [markdown].
/// Values may be optionally single/double quoted. Returns an empty map
/// when there is no (closed) frontmatter block.
Map<String, String> _parseFrontmatter(String markdown) {
  final match = _frontmatterPattern.firstMatch(markdown);
  if (match == null) return const {};
  final result = <String, String>{};
  for (final line in match.group(1)!.split('\n')) {
    final separator = line.indexOf(':');
    if (separator <= 0) continue;
    final key = line.substring(0, separator).trim();
    var value = line.substring(separator + 1).trim();
    if (value.length >= 2 &&
        ((value.startsWith('"') && value.endsWith('"')) ||
            (value.startsWith("'") && value.endsWith("'")))) {
      value = value.substring(1, value.length - 1);
    }
    if (key.isNotEmpty) result[key] = value;
  }
  return result;
}

/// Removes the frontmatter block (and surrounding blank lines) from
/// [markdown]. Markdown without a closed frontmatter block is returned
/// trimmed but otherwise untouched.
String _stripFrontmatter(String markdown) {
  final match = _frontmatterPattern.firstMatch(markdown);
  final body = match == null ? markdown : markdown.substring(match.end);
  return body.trim();
}

/// Parses a player-count label into a `(min, max)` record; either side is
/// `null` when unknown/open-ended.
(int?, int?) _parsePlayerRange(String? label) {
  if (label == null) return (null, null);
  final numbers = RegExp(r'\d+')
      .allMatches(label)
      .map((m) => int.parse(m.group(0)!))
      .toList();
  if (numbers.isEmpty) return (null, null);
  if (numbers.length >= 2) {
    final a = numbers[0];
    final b = numbers[1];
    return a <= b ? (a, b) : (b, a);
  }
  final only = numbers.single;
  final lower = label.toLowerCase();
  if (lower.contains('+')) return (only, null);
  if (lower.contains('até') ||
      lower.contains('ate ') ||
      lower.contains('up to') ||
      lower.contains('max')) {
    return (null, only);
  }
  return (only, only);
}

/// Parses a play-time label into minutes; ranges use the rounded average.
int? _parsePlayTimeMinutes(String? label) {
  if (label == null) return null;
  final lower = label.toLowerCase().trim();
  if (lower.isEmpty) return null;

  // "1h30", "1h 30min", "1 hora e 30 minutos" style: hours + minutes.
  final hoursMinutes = RegExp(
    r'(\d+)\s*(?:horas?|hours?|hrs?|h)\s*(?:e\s*)?(\d+)\s*(?:min|m\b)?',
  ).firstMatch(lower);
  if (hoursMinutes != null && !lower.contains('-') && !lower.contains('–')) {
    return int.parse(hoursMinutes.group(1)!) * 60 +
        int.parse(hoursMinutes.group(2)!);
  }

  final numbers = RegExp(r'\d+(?:[.,]\d+)?')
      .allMatches(lower)
      .map((m) => double.parse(m.group(0)!.replaceAll(',', '.')))
      .toList();
  if (numbers.isEmpty) return null;

  final isHours =
      RegExp(r'(?:\d\s*h(?:\d|\b)|\bhoras?\b|\bhours?\b|\bhrs?\b)')
          .hasMatch(lower) &&
      !lower.contains('min');
  final factor = isHours ? 60.0 : 1.0;
  final values = numbers.take(2).map((n) => n * factor).toList();
  final average = values.reduce((a, b) => a + b) / values.length;
  return average.round();
}

String _slugify(String name) {
  final buffer = StringBuffer();
  var lastWasDash = true; // also trims leading dashes
  for (final rune in name.toLowerCase().runes) {
    final char = String.fromCharCode(rune);
    if (RegExp(r'[a-z0-9]').hasMatch(char)) {
      buffer.write(char);
      lastWasDash = false;
    } else if (!lastWasDash) {
      buffer.write('-');
      lastWasDash = true;
    }
  }
  final slug = buffer.toString();
  return slug.endsWith('-') ? slug.substring(0, slug.length - 1) : slug;
}
