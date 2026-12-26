import '../models/score_rule.dart';

/// One countable scoring dimension in a rule set (e.g. Catan cities
/// are worth 2 points). Sessions store the computed round total, so
/// adding categories here never requires a database migration.
class ScoreCategory {
  final String id;
  final int points;

  const ScoreCategory(this.id, this.points);
}

/// How a round's points are collected on screen.
enum ScoreInputKind {
  /// A single signed point value per player.
  points,

  /// Category counts weighted by [ScoreCategory.points].
  categories,

  /// A list of card values (plus modifiers / x2) whose score is summed.
  cards,
}

class ScoreRuleDefinition {
  final ScoreRule rule;
  final bool lowerIsBetter;
  final List<ScoreCategory> categories;
  final ScoreInputKind inputKind;

  const ScoreRuleDefinition({
    required this.rule,
    required this.lowerIsBetter,
    this.categories = const [],
    this.inputKind = ScoreInputKind.points,
  });

  bool get usesCategories => inputKind == ScoreInputKind.categories;
  bool get usesCardSum => inputKind == ScoreInputKind.cards;
}

/// Result of scoring a card list. [points] is already final (busts
/// score 0, x2 doubles only number cards, Flip 7 adds 15).
class CardScore {
  final int points;
  final bool bust;
  final bool flipSeven;
  final bool doubled;
  final List<int> numbers;
  final int modifierPoints;

  /// True when the Lucky 13 ("Sortudo", declared `13!`) is in the
  /// line: it may sit beside a plain 13 without busting.
  final bool luckyThirteen;

  const CardScore({
    required this.points,
    required this.bust,
    required this.flipSeven,
    required this.doubled,
    required this.numbers,
    required this.modifierPoints,
    this.luckyThirteen = false,
  });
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
    inputKind: ScoreInputKind.categories,
    categories: [
      ScoreCategory('settlement', 1),
      ScoreCategory('city', 2),
      ScoreCategory('vp_card', 1),
      ScoreCategory('longest_road', 2),
      ScoreCategory('largest_army', 2),
    ],
  );

  /// Flip 7-style card line: number cards, signed modifiers
  /// (+2..+10 / -2..-10),
  /// the x2 modifier and the +15 bonus for seven unique number cards.
  static const cards = ScoreRuleDefinition(
    rule: ScoreRule.cards,
    lowerIsBetter: false,
    inputKind: ScoreInputKind.cards,
  );

  static ScoreRuleDefinition of(ScoreRule rule) => switch (rule) {
    ScoreRule.standard => standard,
    ScoreRule.lowest => lowest,
    ScoreRule.catan => catan,
    ScoreRule.cards => cards,
  };

  /// Immediate built-in preset for well-known games, used until the
  /// catalog index finishes loading (the catalog entry is the source
  /// of truth and overrides this once available).
  static ({ScoreRule rule, int? target})? fallbackPresetFor({
    String? slug,
    String? title,
  }) {
    final normalizedSlug = (slug ?? '').trim().toLowerCase();
    final normalizedTitle = (title ?? '').toLowerCase().replaceAll(
      RegExp(r'[^a-z0-9]+'),
      '',
    );
    // Exact match only: "Catan: Seafarers" and other expansions /
    // spin-offs have different scoring and must not inherit this.
    if (normalizedSlug == 'catan' || normalizedTitle == 'catan') {
      return (rule: ScoreRule.catan, target: 10);
    }
    if (normalizedSlug == 'flip-7' ||
        normalizedTitle == 'flip7' ||
        normalizedTitle == 'flipper7' ||
        normalizedTitle == 'flipper') {
      return (rule: ScoreRule.cards, target: 200);
    }
    return null;
  }

  /// Computes points from category counts; unknown keys are ignored.
  static int pointsFor(ScoreRule rule, Map<String, int> counts) {
    final definition = of(rule);
    var total = 0;
    for (final category in definition.categories) {
      total += (counts[category.id] ?? 0) * category.points;
    }
    return total;
  }

  /// Parses a card declaration like `"3, 5, 12, +4, -8, x2"` and computes
  /// the round score. Returns `null` when a token is not understood.
  ///
  /// Rules mirror Flip 7: number cards run 0-13, duplicate numbers
  /// bust (0 points) except a plain 13 beside the Lucky 13 declared
  /// as `13!` ("Sortudo": you may hold another thirteen), `+N`/`-N`
  /// apply after the multiplier, `x2` doubles only numbers, and
  /// seven number cards add the +15 Flip 7 bonus.
  static CardScore? scoreCards(String input) {
    final parsed = _parseCards(input, maxNumber: 13);
    if (parsed == null) return null;
    final (:numbers, :modifiers, :multiplier, :luckyCount) = parsed;
    if (luckyCount > 1) return null;

    final counts = <int, int>{};
    var sum = 0;
    for (final number in numbers) {
      sum += number;
      counts[number] = (counts[number] ?? 0) + 1;
    }
    var bust = false;
    counts.forEach((value, count) {
      if (count < 2) return;
      // The Lucky 13 is the one legal duplicate: plain 13 + `13!`.
      if (value == 13 && count == 2 && luckyCount == 1) return;
      bust = true;
    });
    // Seven cards without busting means seven unique numbers, or
    // six unique plus the Lucky 13 beside its plain twin.
    final flipSeven = !bust && numbers.length >= 7;
    if (bust) {
      return CardScore(
        points: 0,
        bust: true,
        flipSeven: false,
        doubled: multiplier > 1,
        numbers: List.unmodifiable(numbers),
        modifierPoints: modifiers,
        luckyThirteen: luckyCount > 0,
      );
    }
    final points = (sum * multiplier) + modifiers + (flipSeven ? 15 : 0);
    return CardScore(
      points: points,
      bust: false,
      flipSeven: flipSeven,
      doubled: multiplier > 1,
      numbers: List.unmodifiable(numbers),
      modifierPoints: modifiers,
      luckyThirteen: luckyCount > 0,
    );
  }

  /// Plain sum for generic numbered-card games (standard/lowest
  /// point entry): numbers (0-100) +/- modifiers, x2 doubles the
  /// numbers. No Flip 7 bust, no seven-card bonus, no 0-13 limit.
  /// Null on invalid tokens.
  static int? simpleCardSum(String input) {
    final parsed = _parseCards(input, maxNumber: 100);
    if (parsed == null) return null;
    final sum = parsed.numbers.fold<int>(0, (a, b) => a + b);
    return sum * parsed.multiplier + parsed.modifiers;
  }

  /// Shared declaration tokenizer. [maxNumber] is the largest legal
  /// number card (13 for Flip 7, 100 for generic games).
  static ({List<int> numbers, int modifiers, int multiplier, int luckyCount})?
  _parseCards(String input, {required int maxNumber}) {
    final numbers = <int>[];
    var modifiers = 0;
    var multiplier = 1;
    var luckyCount = 0;
    var i = 0;
    final text = input.trim();
    while (i < text.length) {
      final code = text.codeUnitAt(i);
      if (_isCardSeparator(code)) {
        i++;
        continue;
      }
      final char = text[i].toLowerCase();
      if (char == '+' || char == '-' || char == '\u2212' || char == '\u2013') {
        final sign = char == '+' ? 1 : -1;
        // Chained addition typed without separators ("3+5+12"):
        // a '+' glued to the previous number is a separator, not
        // a modifier card. A '-' is always the red negative
        // modifier card, never subtraction of number cards.
        if (sign > 0 && i > 0 && _isDigit(text.codeUnitAt(i - 1))) {
          i++;
          continue;
        }
        i++;
        while (i < text.length && _isSpace(text.codeUnitAt(i))) {
          i++;
        }
        final start = i;
        while (i < text.length && _isDigit(text.codeUnitAt(i))) {
          i++;
        }
        if (i == start) return null;
        final modifier = int.parse(text.substring(start, i));
        // Flip 7 modifiers are only +/-2/4/6/8/10; anything else
        // (e.g. +999 or -3) is a typo, not a card.
        if (!const {2, 4, 6, 8, 10}.contains(modifier)) return null;
        modifiers += sign * modifier;
        continue;
      }
      if (char == 'x' || char == '*') {
        i++;
        while (i < text.length && _isSpace(text.codeUnitAt(i))) {
          i++;
        }
        if (i >= text.length || text[i] != '2') return null;
        i++;
        // A single x2 card exists; a second one is a typo and must
        // not silently become x4/x8.
        if (multiplier > 1) return null;
        multiplier = 2;
        continue;
      }
      if (_isDigit(code)) {
        final start = i;
        while (i < text.length && _isDigit(text.codeUnitAt(i))) {
          i++;
        }
        final number = int.parse(text.substring(start, i));
        if (number > maxNumber) return null;
        // `13!` is the Lucky 13; `!` after anything else is a typo.
        if (i < text.length && text[i] == '!') {
          if (number != 13) return null;
          luckyCount++;
          i++;
        }
        numbers.add(number);
        if (numbers.length > 30) return null;
        continue;
      }
      return null;
    }
    return (
      numbers: numbers,
      modifiers: modifiers,
      multiplier: multiplier,
      luckyCount: luckyCount,
    );
  }

  static bool _isSpace(int code) =>
      code == 0x20 || code == 0x09 || code == 0x0A || code == 0x0D;

  static bool _isCardSeparator(int code) =>
      _isSpace(code) ||
      code == 0x2C || // ,
      code == 0x3B || // ;
      code == 0x00B7; // ·

  static bool _isDigit(int code) => code >= 0x30 && code <= 0x39;
}
