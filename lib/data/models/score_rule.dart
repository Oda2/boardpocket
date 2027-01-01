/// Scoring dynamics supported by the score keeper. New game-specific
/// rule sets can be added here and in `ScoreRules` without changing the
/// session/round storage, which keeps the computed points per round.
enum ScoreRule { standard, lowest, catan, cards, custom }

extension ScoreRuleX on ScoreRule {
  String get value => switch (this) {
    ScoreRule.standard => 'standard',
    ScoreRule.lowest => 'lowest',
    ScoreRule.catan => 'catan',
    ScoreRule.cards => 'cards',
    ScoreRule.custom => 'custom',
  };

  static ScoreRule parse(Object? value) => ScoreRule.values.firstWhere(
    (rule) => rule.value == value,
    orElse: () => ScoreRule.standard,
  );
}

/// One countable scoring dimension (e.g. Catan cities are worth 2
/// points). Custom-rule sessions also store a custom [label] on each
/// item, while built-in rules read their localized label from the id.
class ScoreCategory {
  final String id;
  final int points;
  final String? label;

  const ScoreCategory(this.id, this.points, {this.label});

  Map<String, dynamic> toMap() => {
    'id': id,
    'points': points,
    if (label != null) 'label': label,
  };

  factory ScoreCategory.fromMap(Map<String, dynamic> map) {
    final rawPoints = map['points'];
    final points = rawPoints is num
        ? rawPoints.toInt()
        : int.tryParse('${rawPoints ?? ''}') ?? 0;
    final rawLabel = map['label']?.toString();
    return ScoreCategory(
      '${map['id'] ?? ''}',
      points,
      label: rawLabel == null || rawLabel.trim().isEmpty ? null : rawLabel,
    );
  }

  ScoreCategory copyWith({String? id, int? points, String? label}) =>
      ScoreCategory(
        id ?? this.id,
        points ?? this.points,
        label: label ?? this.label,
      );
}

/// How the round entry displays the cards input for card-sum rules.
/// Users choose this when configuring/saving a scoring preset.
enum CardInputMode { inputOnly, cardsOnly, cardsAndInput }

extension CardInputModeX on CardInputMode {
  String get value => switch (this) {
    CardInputMode.inputOnly => 'input',
    CardInputMode.cardsOnly => 'cards',
    CardInputMode.cardsAndInput => 'cards_input',
  };

  static CardInputMode parse(Object? value) {
    final raw = value?.toString().trim().toLowerCase();
    return switch (raw) {
      'cards' || 'cards_only' || 'card' => CardInputMode.cardsOnly,
      'cards_input' ||
      'cards_and_input' ||
      'both' => CardInputMode.cardsAndInput,
      _ => CardInputMode.inputOnly,
    };
  }
}
