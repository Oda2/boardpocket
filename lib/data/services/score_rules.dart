import '../models/score_rule.dart';

/// One countable scoring dimension in a rule set (e.g. Catan cities
/// are worth 2 points). Sessions store the computed round total, so
/// adding categories here never requires a database migration.
class ScoreCategory {
  final String id;
  final int points;

  const ScoreCategory(this.id, this.points);
}

class ScoreRuleDefinition {
  final ScoreRule rule;
  final bool lowerIsBetter;
  final List<ScoreCategory> categories;

  const ScoreRuleDefinition({
    required this.rule,
    required this.lowerIsBetter,
    this.categories = const [],
  });

  bool get usesCategories => categories.isNotEmpty;
}

/// Registry of scoring dynamics. Keep this the single place where a
/// game-specific rule declares its inputs and weights; the UI and
/// engine read from here.
class ScoreRules {
  static const standard = ScoreRuleDefinition(
    rule: ScoreRule.standard,
    lowerIsBetter: false,
  );

  static const lowest = ScoreRuleDefinition(
    rule: ScoreRule.lowest,
    lowerIsBetter: true,
  );

  /// Catan victory-point breakdown: settlements, cities, victory-point
  /// cards and the two end-game bonus tiles.
  static const catan = ScoreRuleDefinition(
    rule: ScoreRule.catan,
    lowerIsBetter: false,
    categories: [
      ScoreCategory('settlement', 1),
      ScoreCategory('city', 2),
      ScoreCategory('vp_card', 1),
      ScoreCategory('longest_road', 2),
      ScoreCategory('largest_army', 2),
    ],
  );

  static ScoreRuleDefinition of(ScoreRule rule) => switch (rule) {
    ScoreRule.standard => standard,
    ScoreRule.lowest => lowest,
    ScoreRule.catan => catan,
  };

  /// Computes points from category counts; unknown keys are ignored.
  static int pointsFor(ScoreRule rule, Map<String, int> counts) {
    final definition = of(rule);
    var total = 0;
    for (final category in definition.categories) {
      total += (counts[category.id] ?? 0) * category.points;
    }
    return total;
  }
}
