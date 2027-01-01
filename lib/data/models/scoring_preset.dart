import 'dart:convert';

import 'score_rule.dart';

/// Localized text map used by the data-driven scoring preset table.
class LocalizedText {
  final Map<String, String> values;

  const LocalizedText(this.values);

  factory LocalizedText.fromJson(Object? raw, {String fallback = ''}) {
    if (raw is String) {
      return LocalizedText({'en': raw, 'ptbr': raw, 'es': raw});
    }
    if (raw is Map) {
      final result = <String, String>{};
      for (final entry in raw.entries) {
        final key = entry.key.toString().toLowerCase();
        final normalized = switch (key) {
          'pt' || 'pt-br' || 'pt_br' => 'ptbr',
          'es' || 'es-es' || 'es_es' => 'es',
          'en' || 'en-us' || 'en_us' => 'en',
          _ => key,
        };
        final value = entry.value?.toString().trim() ?? '';
        if (value.isNotEmpty) result[normalized] = value;
      }
      if (result.isEmpty) {
        return LocalizedText({
          for (final code in const ['en', 'ptbr', 'es']) code: fallback,
        });
      }
      final first = result['en'] ?? result.values.first;
      for (final code in const ['en', 'ptbr', 'es']) {
        result.putIfAbsent(code, () => first);
      }
      return LocalizedText(result);
    }
    return LocalizedText({
      for (final code in const ['en', 'ptbr', 'es']) code: fallback,
    });
  }

  String forLanguage(String languageCode) {
    final code = languageCode.toLowerCase();
    if (code == 'pt' || code.startsWith('pt-') || code.startsWith('pt_')) {
      return values['ptbr'] ?? values['en'] ?? values.values.firstOrNull ?? '';
    }
    if (code == 'es' || code.startsWith('es-') || code.startsWith('es_')) {
      return values['es'] ?? values['en'] ?? values.values.firstOrNull ?? '';
    }
    return values['en'] ?? values.values.firstOrNull ?? '';
  }

  Map<String, String> toJson() => Map.unmodifiable(values);

  bool get isEmpty => values.values.every((value) => value.trim().isEmpty);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! LocalizedText || values.length != other.values.length) {
      return false;
    }
    for (final entry in values.entries) {
      if (other.values[entry.key] != entry.value) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAllUnordered(
    values.entries.map((entry) => Object.hash(entry.key, entry.value)),
  );
}

/// One category item of a scoring preset, with its localized label.
class PresetCategory {
  final String id;
  final int points;
  final LocalizedText label;

  const PresetCategory({
    required this.id,
    required this.points,
    required this.label,
  });

  factory PresetCategory.fromJson(Map<String, dynamic> json) {
    final id = json['id']?.toString().trim() ?? '';
    if (id.isEmpty) throw const FormatException('category id is required');
    final rawPoints = json['pontos'] ?? json['points'];
    final points = rawPoints is num
        ? rawPoints.toInt()
        : int.tryParse('${rawPoints ?? ''}');
    if (points == null) {
      throw FormatException('category $id has invalid points');
    }
    final rawLabel = json['rotulo'] ?? json['label'];
    return PresetCategory(
      id: id,
      points: points,
      label: LocalizedText.fromJson(rawLabel),
    );
  }

  ScoreCategory toCategory(String languageCode) =>
      ScoreCategory(id, points, label: label.forLanguage(languageCode));

  Map<String, dynamic> toJson() => {
    'id': id,
    'pontos': points,
    'rotulo': label.toJson(),
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PresetCategory &&
          id == other.id &&
          points == other.points &&
          label == other.label;

  @override
  int get hashCode => Object.hash(id, points, label);
}

/// Data-driven scoring preset shipped in `game_rules_custom.json` and
/// updatable through catalog migrations (`upsert_rule` / `delete_rule`).
class ScoringPreset {
  final String slug;
  final LocalizedText name;
  final LocalizedText description;
  final ScoreRule rule;
  final int? target;
  final List<PresetCategory> categories;
  final CardInputMode cardInputMode;

  /// Optional icon key chosen by the user when saving a preset.
  final String? icon;

  /// Game linked to this preset so selecting it can name the match and
  /// reuse the game's cover when sharing. [gameSlug] is the catalog
  /// slug; [gameTitle] is a fallback title for user-saved presets.
  final String? gameSlug;
  final String? gameTitle;
  final bool builtIn;

  const ScoringPreset({
    required this.slug,
    required this.name,
    required this.description,
    required this.rule,
    this.target,
    this.categories = const [],
    this.cardInputMode = CardInputMode.inputOnly,
    this.icon,
    this.gameSlug,
    this.gameTitle,
    this.builtIn = true,
  });

  factory ScoringPreset.fromJson(
    Map<String, dynamic> json, {
    bool builtIn = true,
  }) {
    final slug = json['slug']?.toString().trim() ?? '';
    if (!RegExp(r'^[a-z0-9]+(?:-[a-z0-9]+)*$').hasMatch(slug)) {
      throw FormatException('invalid preset slug: $slug');
    }
    final rawRule = json['regra'] ?? json['rule'];
    final rule = _parseRule(rawRule);
    if (rule == null) {
      throw FormatException('preset $slug has invalid rule: $rawRule');
    }
    final name = LocalizedText.fromJson(json['nome'] ?? json['name']);
    if (name.isEmpty) {
      throw FormatException('preset $slug has no name');
    }
    final description = LocalizedText.fromJson(
      json['descricao'] ?? json['description'],
    );
    final rawTarget = json['meta'] ?? json['target'];
    final targetValue = rawTarget is num
        ? rawTarget.toInt()
        : int.tryParse('${rawTarget ?? ''}');
    final target = (targetValue != null && targetValue > 0)
        ? targetValue
        : null;
    final rawCategories = json['categorias'] ?? json['categories'];
    final categories = <PresetCategory>[];
    if (rawCategories is List) {
      for (final item in rawCategories) {
        if (item is! Map) {
          throw FormatException('preset $slug has invalid category');
        }
        categories.add(PresetCategory.fromJson(item.cast<String, dynamic>()));
      }
    }
    final builtInRaw = json['builtIn'];
    final rawIcon = (json['icone'] ?? json['icon'])?.toString().trim();
    final icon = rawIcon == null || rawIcon.isEmpty ? null : rawIcon;
    final cardInputMode = CardInputModeX.parse(
      json['entrada'] ?? json['card_input_mode'] ?? json['input_mode'],
    );
    final rawGame = json['jogo'] ?? json['game'];
    String? gameSlug = _trimOrNull(json['jogo_slug']);
    String? gameTitle = _trimOrNull(json['jogo_nome']);
    if (rawGame is String) {
      gameSlug ??= _trimOrNull(rawGame);
    } else if (rawGame is Map) {
      gameSlug ??= _trimOrNull(rawGame['slug']);
      final rawName = rawGame['nome'] ?? rawGame['name'] ?? rawGame['titulo'];
      if (gameTitle == null && rawName is String) {
        gameTitle = _trimOrNull(rawName);
      } else if (gameTitle == null && rawName is Map) {
        gameTitle = _trimOrNull(
          LocalizedText.fromJson(rawName).forLanguage('en'),
        );
      }
    }
    return ScoringPreset(
      slug: slug,
      name: name,
      description: description,
      rule: rule,
      target: target,
      categories: List.unmodifiable(categories),
      cardInputMode: cardInputMode,
      icon: icon,
      gameSlug: gameSlug,
      gameTitle: gameTitle,
      builtIn: builtInRaw is bool ? builtInRaw : builtIn,
    );
  }

  static ScoreRule? _parseRule(Object? raw) {
    final value = raw?.toString().trim().toLowerCase();
    if (value == null || value.isEmpty) return null;
    return switch (value) {
      'standard' || 'padrao' || 'points' => ScoreRule.standard,
      'lowest' || 'menor' || 'lowest_wins' => ScoreRule.lowest,
      'catan' => ScoreRule.catan,
      'cards' || 'cartas' || 'flip7' || 'flip-7' => ScoreRule.cards,
      'custom' || 'personalizado' || 'personalizada' => ScoreRule.custom,
      _ => null,
    };
  }

  String nameFor(String languageCode) => name.forLanguage(languageCode);
  String descriptionFor(String languageCode) =>
      description.forLanguage(languageCode);

  List<ScoreCategory> categoriesFor(String languageCode) => [
    for (final category in categories) category.toCategory(languageCode),
  ];

  Map<String, dynamic> toJson() => {
    'slug': slug,
    'nome': name.toJson(),
    'descricao': description.toJson(),
    'regra': rule.value,
    if (target != null) 'meta': target,
    'categorias': [for (final category in categories) category.toJson()],
    'entrada': cardInputMode.value,
    if (icon != null) 'icone': icon,
    if (gameSlug != null) 'jogo_slug': gameSlug,
    if (gameTitle != null) 'jogo_nome': gameTitle,
  };

  Map<String, dynamic> toRowMap() => {
    'slug': slug,
    'data': toJson(),
    'built_in': builtIn ? 1 : 0,
    'updated_at': DateTime.now().millisecondsSinceEpoch,
  };

  factory ScoringPreset.fromRowMap(
    Map<String, dynamic> row, {
    bool builtIn = false,
  }) {
    final raw = row['data'];
    Map<String, dynamic> data;
    if (raw is String) {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        throw const FormatException('preset data is not an object');
      }
      data = decoded.cast<String, dynamic>();
    } else if (raw is Map) {
      data = raw.cast<String, dynamic>();
    } else {
      data = Map<String, dynamic>.from(row);
    }
    final slug = row['slug']?.toString() ?? data['slug']?.toString() ?? '';
    data['slug'] = slug;
    return ScoringPreset.fromJson(
      data,
      builtIn: row['built_in'] == 1 || row['built_in'] == true || builtIn,
    );
  }

  ScoringPreset copyWith({
    String? slug,
    LocalizedText? name,
    LocalizedText? description,
    ScoreRule? rule,
    Object? target = _unset,
    List<PresetCategory>? categories,
    CardInputMode? cardInputMode,
    Object? icon = _unset,
    Object? gameSlug = _unset,
    Object? gameTitle = _unset,
    bool? builtIn,
  }) => ScoringPreset(
    slug: slug ?? this.slug,
    name: name ?? this.name,
    description: description ?? this.description,
    rule: rule ?? this.rule,
    target: identical(target, _unset) ? this.target : target as int?,
    categories: categories ?? this.categories,
    cardInputMode: cardInputMode ?? this.cardInputMode,
    icon: identical(icon, _unset) ? this.icon : icon as String?,
    gameSlug: identical(gameSlug, _unset) ? this.gameSlug : gameSlug as String?,
    gameTitle: identical(gameTitle, _unset)
        ? this.gameTitle
        : gameTitle as String?,
    builtIn: builtIn ?? this.builtIn,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ScoringPreset &&
          slug == other.slug &&
          name == other.name &&
          description == other.description &&
          rule == other.rule &&
          target == other.target &&
          cardInputMode == other.cardInputMode &&
          icon == other.icon &&
          gameSlug == other.gameSlug &&
          gameTitle == other.gameTitle &&
          builtIn == other.builtIn &&
          _sameCategories(categories, other.categories);

  @override
  int get hashCode => Object.hash(
    slug,
    name,
    description,
    rule,
    target,
    cardInputMode,
    icon,
    gameSlug,
    gameTitle,
    Object.hashAll(categories),
  );

  @override
  String toString() => 'ScoringPreset($slug)';
}

bool _sameCategories(List<PresetCategory> a, List<PresetCategory> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

String? _trimOrNull(Object? value) {
  final text = value?.toString().trim();
  return text == null || text.isEmpty ? null : text;
}

const Object _unset = Object();
