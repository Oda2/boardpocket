import '../models/score_rule.dart';

export '../models/score_rule.dart' show ScoreCategory;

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

/// Order in which operator cards (x2, /2, +N/-N) and the Flip 7
/// bonus combine. The photo dialog offers these as presets because
/// tables disagree (and the red /2 card's own text is confusing):
/// the player picks the formula, each shown with its result.
enum CardFormula {
  /// Operator applies to number cards only; modifiers and bonus after.
  standard,

  /// Modifiers join the numbers before x2//2; bonus after.
  modifiersFirst,

  /// Everything (numbers, modifiers, bonus) before x2//2.
  everything,
}

/// One selectable formula preset with its computed result.
class CardFormulaOption {
  final CardFormula formula;

  /// Division rounding: false rounds half up, true rounds down.
  final bool roundDown;
  final int points;
  final String expression;

  /// A player-edited arithmetic expression (e.g. `(3+5)×2-4`) when
  /// the confirmation dialog is used outside the presets.
  final String? customFormula;

  const CardFormulaOption({
    required this.formula,
    required this.roundDown,
    required this.points,
    required this.expression,
    this.customFormula,
  });

  bool get isCustom => customFormula != null;

  /// Marker appended to a declaration so the chosen formula survives
  /// in the editable card field (`#2`, `#3d`, `#=(...)`, ...).
  /// Standard half-up is the default and needs no marker.
  String get marker {
    if (customFormula != null) {
      final flag = roundDown ? 'd' : '';
      return ' #$flag=${customFormula!.trim()}';
    }
    return switch ((formula, roundDown)) {
      (CardFormula.standard, false) => '',
      (CardFormula.standard, true) => ' #1d',
      (CardFormula.modifiersFirst, false) => ' #2',
      (CardFormula.modifiersFirst, true) => ' #2d',
      (CardFormula.everything, false) => ' #3',
      (CardFormula.everything, true) => ' #3d',
    };
  }
}

/// Registry of scoring dynamics. Keep this the single place where a
/// game-specific rule declares its inputs and weights; the UI and
/// engine read from here.
class ScoreRules {
  /// Largest operator value accepted for `+N`, `-N`, `×N` and `÷N`.
  /// Arbitrary card values are supported up to this bound; larger
  /// values stay rejected as OCR typos.
  static const int maxOperatorValue = 100;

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

  /// Resolves the rule definition. The custom rule uses the categories
  /// configured in the session (each with its own label/weight).
  static ScoreRuleDefinition of(
    ScoreRule rule, {
    List<ScoreCategory> customCategories = const [],
  }) => switch (rule) {
    ScoreRule.standard => standard,
    ScoreRule.lowest => lowest,
    ScoreRule.catan => catan,
    ScoreRule.cards => cards,
    ScoreRule.custom => ScoreRuleDefinition(
      rule: ScoreRule.custom,
      lowerIsBetter: false,
      inputKind: ScoreInputKind.categories,
      categories: customCategories,
    ),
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
  static int pointsFor(
    ScoreRule rule,
    Map<String, int> counts, {
    List<ScoreCategory> customCategories = const [],
  }) => pointsForCategories(
    of(rule, customCategories: customCategories).categories,
    counts,
  );

  /// Sums count × weight over an explicit category list (built-in or
  /// custom); unknown keys are ignored.
  static int pointsForCategories(
    List<ScoreCategory> categories,
    Map<String, int> counts,
  ) {
    var total = 0;
    for (final category in categories) {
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
    if (parsed.luckyCount > 1) return null;
    final customPoints = parsed.customFormula == null
        ? null
        : evaluateFormula(parsed.customFormula!, roundDown: parsed.roundDown);
    if (parsed.customFormula != null && customPoints == null) return null;

    final numbers = parsed.numbers;
    final counts = <int, int>{};
    for (final number in numbers) {
      counts[number] = (counts[number] ?? 0) + 1;
    }
    var bust = false;
    counts.forEach((value, count) {
      if (count < 2) return;
      // The Lucky 13 is the one legal duplicate: plain 13 + `13!`.
      if (value == 13 && count == 2 && parsed.luckyCount == 1) return;
      bust = true;
    });
    final doubled = parsed.scalings.any((op) => op.multiply);
    if (bust) {
      return CardScore(
        points: 0,
        bust: true,
        flipSeven: false,
        doubled: doubled,
        numbers: List.unmodifiable(numbers),
        modifierPoints: parsed.modifierTotal,
        luckyThirteen: parsed.luckyCount > 0,
      );
    }
    // Seven cards without busting means seven unique numbers, or
    // six unique plus the Lucky 13 beside its plain twin.
    final flipSeven = numbers.length >= 7;
    final bonus = flipSeven ? 15 : 0;
    final points =
        customPoints ??
        evaluateFormula(
          _expression(
            numbers: numbers,
            modifiers: parsed.modifierTotal,
            bonus: bonus,
            scalings: parsed.scalings,
            formula: parsed.formula,
          ),
          roundDown: parsed.roundDown,
        );
    if (points == null) return null;
    return CardScore(
      points: points,
      bust: false,
      flipSeven: flipSeven,
      doubled: doubled,
      numbers: List.unmodifiable(numbers),
      modifierPoints: parsed.modifierTotal,
      luckyThirteen: parsed.luckyCount > 0,
    );
  }

  /// Plain sum for generic numbered-card games (standard/lowest
  /// point entry): numbers (0-100) +/- modifiers, x2 doubles the
  /// numbers. No Flip 7 bust, no seven-card bonus, no 0-13 limit.
  /// Null on invalid tokens.
  static int? simpleCardSum(String input) {
    final parsed = _parseCards(input, maxNumber: 100);
    if (parsed == null) return null;
    if (parsed.customFormula != null) {
      return evaluateFormula(
        parsed.customFormula!,
        roundDown: parsed.roundDown,
      );
    }
    final expression = _expression(
      numbers: parsed.numbers,
      modifiers: parsed.modifierTotal,
      bonus: 0,
      scalings: parsed.scalings,
      formula: parsed.formula,
    );
    return evaluateFormula(expression, roundDown: parsed.roundDown);
  }

  /// Formula presets for a declaration, each with expression and
  /// result, for the photo confirmation dialog. Without operator
  /// cards there is a single option; with ×N/÷N/+N/-N the order
  /// presets appear, plus a round-down variant when division lands
  /// on .5. Identical expression/result options are collapsed.
  /// Null on invalid tokens; bust yields a single 0 option.
  static List<CardFormulaOption>? formulaOptions(
    String input, {
    bool flipSeven = true,
  }) {
    final parsed = _parseCards(input, maxNumber: flipSeven ? 13 : 100);
    if (parsed == null) return null;
    int? customPoints;
    if (parsed.customFormula != null) {
      customPoints = evaluateFormula(
        parsed.customFormula!,
        roundDown: parsed.roundDown,
      );
      if (customPoints == null) return null;
    }
    final numbers = parsed.numbers;
    var bonus = 0;
    if (flipSeven) {
      final counts = <int, int>{};
      for (final n in numbers) {
        counts[n] = (counts[n] ?? 0) + 1;
      }
      var bust = false;
      counts.forEach((value, count) {
        if (count < 2) return;
        if (value == 13 && count == 2 && parsed.luckyCount == 1) return;
        bust = true;
      });
      if (bust) {
        return const [
          CardFormulaOption(
            formula: CardFormula.standard,
            roundDown: false,
            points: 0,
            expression: '0',
          ),
        ];
      }
      if (numbers.length >= 7) bonus = 15;
    }
    if (parsed.customFormula != null) {
      return [
        CardFormulaOption(
          formula: parsed.formula,
          roundDown: parsed.roundDown,
          points: customPoints!,
          expression: parsed.customFormula!,
          customFormula: parsed.customFormula,
        ),
      ];
    }
    final hasOperator = parsed.scalings.isNotEmpty || parsed.modifierTotal != 0;
    final formulas = hasOperator
        ? CardFormula.values
        : const [CardFormula.standard];
    final options = <CardFormulaOption>[];
    final seen = <String>{};
    for (final formula in formulas) {
      final expression = _expression(
        numbers: numbers,
        modifiers: parsed.modifierTotal,
        bonus: bonus,
        scalings: parsed.scalings,
        formula: formula,
      );
      for (final roundDown in const [false, true]) {
        final points = evaluateFormula(expression, roundDown: roundDown);
        if (points == null) continue;
        // Collapse presets that describe the same calculation; only
        // rounding variants of a division keep both results.
        if (!seen.add('$expression\u0000$points')) continue;
        options.add(
          CardFormulaOption(
            formula: formula,
            roundDown: roundDown,
            points: points,
            expression: expression,
          ),
        );
      }
    }
    return options;
  }

  /// Evaluates an arithmetic formula over literal card values:
  /// numbers, `+ - × ÷ * /`, parentheses and unary signs. Division
  /// keeps exact fractions and is rounded once at the end, either
  /// half away from zero (default) or down toward negative infinity.
  /// Returns null for invalid syntax or division by zero.
  static int? evaluateFormula(String expression, {bool roundDown = false}) {
    final text = expression.trim();
    if (text.isEmpty || text.length > 240) return null;
    final value = _FormulaParser(text).parse();
    if (value == null) return null;
    return _roundFraction(value, roundDown: roundDown);
  }

  static int? _roundFraction(_Fraction value, {required bool roundDown}) {
    final n = value.n;
    final d = value.d;
    if (d <= 0) return null;
    if (roundDown) {
      if (n >= 0) return n ~/ d;
      return -((-n + d - 1) ~/ d);
    }
    if (n >= 0) return (2 * n + d) ~/ (2 * d);
    return -((2 * (-n) + d) ~/ (2 * d));
  }

  static String _expression({
    required List<int> numbers,
    required int modifiers,
    required int bonus,
    required List<({bool multiply, int value})> scalings,
    required CardFormula formula,
  }) {
    final base = numbers.isEmpty ? '0' : numbers.join('+');
    final mod = modifiers == 0
        ? ''
        : modifiers > 0
        ? '+$modifiers'
        : '$modifiers';
    final bon = bonus == 0 ? '' : '+$bonus';
    final op = scalings
        .map((s) => ' ${s.multiply ? '×' : '÷'} ${s.value}')
        .join();
    if (op.isEmpty) return '$base$mod$bon';
    return switch (formula) {
      CardFormula.standard => '($base)$op$mod$bon',
      CardFormula.modifiersFirst => '($base$mod)$op$bon',
      CardFormula.everything => '($base$mod$bon)$op',
    };
  }

  /// Shared declaration tokenizer. [maxNumber] is the largest legal
  /// number card (13 for Flip 7, 100 for generic games).
  ///
  /// Operator cards accept arbitrary positive values up to
  /// [maxOperatorValue] (`+15`, `-7`, `×3`, `÷3`). Multipliers and
  /// dividers are still limited to one card each so a duplicated OCR
  /// read cannot silently turn into ×4 or ÷4. A trailing `#=(...)`
  /// override carries a player-edited formula (`#d=` rounds down).
  static _ParsedCards? _parseCards(String input, {required int maxNumber}) {
    final customMatch = RegExp(r'#d?\s*=').firstMatch(input);
    final customFormula = customMatch == null
        ? null
        : input.substring(customMatch.end).trim();
    if (customMatch != null && customFormula!.isEmpty) return null;
    final customRoundDown =
        customMatch != null &&
        input.substring(customMatch.start, customMatch.end).startsWith('#d');
    final declaration = customMatch == null
        ? input
        : input.substring(0, customMatch.start);

    final numbers = <int>[];
    final modifiers = <int>[];
    final scalings = <({bool multiply, int value})>[];
    var hasMultiplier = false;
    var hasDivider = false;
    var luckyCount = 0;
    var formula = CardFormula.standard;
    var roundDown = false;
    var i = 0;
    final text = declaration.trim();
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
        if (modifier == 0 || modifier > maxOperatorValue) return null;
        modifiers.add(sign * modifier);
        continue;
      }
      if (char == '#') {
        // Formula marker chosen in the photo dialog: #1/#2/#3,
        // optional trailing d for round-down division.
        i++;
        if (i >= text.length || !'123'.contains(text[i])) return null;
        formula = CardFormula.values[int.parse(text[i]) - 1];
        i++;
        if (i < text.length && text[i].toLowerCase() == 'd') {
          roundDown = true;
          i++;
        }
        continue;
      }
      if (char == '/' || char == '÷') {
        i++;
        while (i < text.length && _isSpace(text.codeUnitAt(i))) {
          i++;
        }
        final start = i;
        while (i < text.length && _isDigit(text.codeUnitAt(i))) {
          i++;
        }
        if (i == start) return null;
        final value = int.parse(text.substring(start, i));
        if (value < 2 || value > maxOperatorValue) return null;
        if (hasDivider) return null;
        hasDivider = true;
        scalings.add((multiply: false, value: value));
        continue;
      }
      if (char == 'x' || char == '*' || char == '×') {
        i++;
        while (i < text.length && _isSpace(text.codeUnitAt(i))) {
          i++;
        }
        final start = i;
        while (i < text.length && _isDigit(text.codeUnitAt(i))) {
          i++;
        }
        if (i == start) return null;
        final value = int.parse(text.substring(start, i));
        if (value < 2 || value > maxOperatorValue) return null;
        // A single multiplier card exists; a second one is a typo
        // and must not silently become ×4/×8.
        if (hasMultiplier) return null;
        hasMultiplier = true;
        scalings.add((multiply: true, value: value));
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
    return _ParsedCards(
      numbers: numbers,
      modifiers: modifiers,
      scalings: scalings,
      luckyCount: luckyCount,
      formula: formula,
      roundDown: customRoundDown || roundDown,
      customFormula: customFormula,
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

class _ParsedCards {
  final List<int> numbers;
  final List<int> modifiers;
  final List<({bool multiply, int value})> scalings;
  final int luckyCount;
  final CardFormula formula;
  final bool roundDown;
  final String? customFormula;

  const _ParsedCards({
    required this.numbers,
    required this.modifiers,
    required this.scalings,
    required this.luckyCount,
    required this.formula,
    required this.roundDown,
    required this.customFormula,
  });

  int get modifierTotal => modifiers.fold(0, (sum, value) => sum + value);
}

class _Fraction {
  final int n;
  final int d;

  const _Fraction(this.n, this.d);

  static const int _limit = 1000000000000;

  static _Fraction? make(int n, int d) {
    if (d == 0) return null;
    if (d < 0) {
      n = -n;
      d = -d;
    }
    var a = n.abs();
    var b = d;
    while (b != 0) {
      final t = a % b;
      a = b;
      b = t;
    }
    final g = a == 0 ? d : a;
    n ~/= g;
    d ~/= g;
    if (n.abs() > _limit || d > _limit) return null;
    return _Fraction(n, d);
  }
}

/// Small recursive-descent arithmetic parser for custom formulas.
/// Accepts card values, parentheses and the four operations with
/// standard precedence; never uses eval or a scripting engine.
class _FormulaParser {
  final String text;
  int _pos = 0;

  _FormulaParser(this.text);

  _Fraction? parse() {
    final value = _expression();
    if (value == null) return null;
    _skipSpaces();
    return _pos == text.length ? value : null;
  }

  void _skipSpaces() {
    while (_pos < text.length) {
      final code = text.codeUnitAt(_pos);
      if (code == 0x20 || code == 0x09 || code == 0x0A || code == 0x0D) {
        _pos++;
      } else {
        break;
      }
    }
  }

  bool _consume(String char) {
    _skipSpaces();
    if (_pos < text.length && text[_pos] == char) {
      _pos++;
      return true;
    }
    return false;
  }

  _Fraction? _expression() {
    final initial = _term();
    if (initial == null) return null;
    var left = initial;
    while (true) {
      _skipSpaces();
      if (_pos >= text.length) break;
      final char = text[_pos];
      if (char != '+' && char != '-' && char != '\u2212' && char != '\u2013') {
        break;
      }
      _pos++;
      final right = _term();
      if (right == null) return null;
      final updated = char == '+' ? _add(left, right) : _sub(left, right);
      if (updated == null) return null;
      left = updated;
    }
    return left;
  }

  _Fraction? _term() {
    final initial = _factor();
    if (initial == null) return null;
    var left = initial;
    while (true) {
      _skipSpaces();
      if (_pos >= text.length) break;
      final char = text[_pos].toLowerCase();
      final multiply = char == '*' || char == 'x' || char == '×';
      final divide = char == '/' || char == '÷';
      if (!multiply && !divide) break;
      _pos++;
      final right = _factor();
      if (right == null) return null;
      final updated = multiply ? _mul(left, right) : _div(left, right);
      if (updated == null) return null;
      left = updated;
    }
    return left;
  }

  _Fraction? _factor() {
    _skipSpaces();
    if (_pos >= text.length) return null;
    final char = text[_pos];
    if (char == '+' || char == '-') {
      _pos++;
      final value = _factor();
      if (value == null) return null;
      return char == '-' ? _Fraction(-value.n, value.d) : value;
    }
    if (char == '\u2212' || char == '\u2013') {
      _pos++;
      final value = _factor();
      return value == null ? null : _Fraction(-value.n, value.d);
    }
    if (char == '(') {
      _pos++;
      final value = _expression();
      if (value == null || !_consume(')')) return null;
      return value;
    }
    if (char.codeUnitAt(0) < 0x30 || char.codeUnitAt(0) > 0x39) return null;
    final start = _pos;
    while (_pos < text.length) {
      final code = text.codeUnitAt(_pos);
      if (code < 0x30 || code > 0x39) break;
      _pos++;
    }
    if (_pos - start > 6) return null;
    return _Fraction(int.parse(text.substring(start, _pos)), 1);
  }

  _Fraction? _add(_Fraction a, _Fraction b) =>
      _Fraction.make(a.n * b.d + b.n * a.d, a.d * b.d);

  _Fraction? _sub(_Fraction a, _Fraction b) =>
      _Fraction.make(a.n * b.d - b.n * a.d, a.d * b.d);

  _Fraction? _mul(_Fraction a, _Fraction b) =>
      _Fraction.make(a.n * b.n, a.d * b.d);

  _Fraction? _div(_Fraction a, _Fraction b) {
    if (b.n == 0) return null;
    return _Fraction.make(a.n * b.d, a.d * b.n);
  }
}
