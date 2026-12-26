/// Scoring dynamics supported by the score keeper. New game-specific
/// rule sets can be added here and in `ScoreRules` without changing the
/// session/round storage, which keeps the computed points per round.
enum ScoreRule { standard, lowest, catan, cards }

extension ScoreRuleX on ScoreRule {
  String get value => switch (this) {
    ScoreRule.standard => 'standard',
    ScoreRule.lowest => 'lowest',
    ScoreRule.catan => 'catan',
    ScoreRule.cards => 'cards',
  };

  static ScoreRule parse(Object? value) => ScoreRule.values.firstWhere(
    (rule) => rule.value == value,
    orElse: () => ScoreRule.standard,
  );
}
