/// Calculator modes offered on the round entry points field.
enum ScoreCalculatorMode {
  /// Default mode: running addition and subtraction (plus percentage),
  /// matching how players usually add up a round.
  basic,

  /// Full formula mode: the four operations with precedence,
  /// parentheses and percentages.
  advanced,
}

/// Safe arithmetic evaluator for the round-entry calculator.
///
/// It never uses `eval` or a scripting engine: a small recursive-descent
/// parser handles literals (with optional decimal separator), unary signs,
/// the four operations, parentheses and postfix percentages, keeping exact
/// fractions until the final integer rounding (half away from zero).
class ScoreCalculator {
  static const int maxLength = 240;

  /// Evaluates [expression] and returns the rounded point value, or
  /// `null` when it is empty, malformed, uses an operator outside
  /// [mode], divides by zero or overflows the internal fraction limit.
  ///
  /// In [ScoreCalculatorMode.basic] only `+`, `-`, `%` and numbers are
  /// accepted; multiplication, division and parentheses require
  /// [ScoreCalculatorMode.advanced].
  static int? evaluate(
    String expression, {
    ScoreCalculatorMode mode = ScoreCalculatorMode.basic,
  }) {
    final text = expression.trim();
    if (text.isEmpty || text.length > maxLength) return null;
    final parser = _CalculatorParser(
      text,
      advanced: mode == ScoreCalculatorMode.advanced,
    );
    final value = parser.parse();
    if (value == null) return null;
    return _round(value);
  }

  static int? _round(_CalcFraction value) {
    final n = value.n;
    final d = value.d;
    if (d <= 0) return null;
    if (n >= 0) return (2 * n + d) ~/ (2 * d);
    return -((2 * (-n) + d) ~/ (2 * d));
  }
}

class _CalcFraction {
  final int n;
  final int d;

  const _CalcFraction(this.n, this.d);

  static const int _limit = 1000000000000;

  static _CalcFraction? make(int n, int d) {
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
    return _CalcFraction(n, d);
  }
}

class _Operand {
  final _CalcFraction value;
  final bool percent;

  const _Operand(this.value, {this.percent = false});

  _CalcFraction get plain => percent
      ? (_CalcFraction.make(value.n, value.d * 100) ??
            const _CalcFraction(0, 1))
      : value;
}

class _CalculatorParser {
  final String text;
  final bool advanced;
  int _pos = 0;

  _CalculatorParser(this.text, {required this.advanced});

  _CalcFraction? parse() {
    final value = _expression();
    if (value == null) return null;
    _skipSpaces();
    return _pos == text.length ? value.plain : null;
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

  _Operand? _expression() {
    var left = _term();
    if (left == null) return null;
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
      final l = left!.plain;
      final r = right.percent
          ? _CalcFraction.make(l.n * right.value.n, l.d * right.value.d * 100)
          : right.plain;
      if (r == null) return null;
      final updated = char == '+' ? _add(l, r) : _sub(l, r);
      if (updated == null) return null;
      left = _Operand(updated);
    }
    return left;
  }

  _Operand? _term() {
    var left = _factor();
    if (left == null) return null;
    while (true) {
      _skipSpaces();
      if (_pos >= text.length) break;
      final char = text[_pos].toLowerCase();
      final multiply = char == '*' || char == 'x' || char == '×';
      final divide = char == '/' || char == '÷';
      if (!multiply && !divide) break;
      if (!advanced) return null;
      _pos++;
      final right = _factor();
      if (right == null) return null;
      final l = left!.plain;
      final r = right.plain;
      final updated = multiply ? _mul(l, r) : _div(l, r);
      if (updated == null) return null;
      left = _Operand(updated);
    }
    return left;
  }

  _Operand? _factor() {
    _skipSpaces();
    if (_pos >= text.length) return null;
    final char = text[_pos];
    if (char == '+' || char == '-' || char == '\u2212' || char == '\u2013') {
      _pos++;
      final value = _factor();
      if (value == null) return null;
      if (char == '+') return value;
      return _Operand(
        _CalcFraction(-value.value.n, value.value.d),
        percent: value.percent,
      );
    }
    final primary = _primary();
    if (primary == null) return null;
    _skipSpaces();
    if (_pos < text.length && text[_pos] == '%') {
      if (primary.percent) return null;
      _pos++;
      return _Operand(primary.value, percent: true);
    }
    return primary;
  }

  _Operand? _primary() {
    _skipSpaces();
    if (_pos >= text.length) return null;
    final char = text[_pos];
    if (char == '(') {
      if (!advanced) return null;
      _pos++;
      final value = _expression();
      if (value == null) return null;
      _skipSpaces();
      if (_pos >= text.length || text[_pos] != ')') return null;
      _pos++;
      return _Operand(value.plain);
    }
    final code = char.codeUnitAt(0);
    final digit = code >= 0x30 && code <= 0x39;
    final separator = char == '.' || char == ',';
    if (!digit && !separator) return null;

    final start = _pos;
    var digits = 0;
    while (_pos < text.length) {
      final c = text.codeUnitAt(_pos);
      if (c < 0x30 || c > 0x39) break;
      _pos++;
      digits++;
    }
    var fractionalDigits = 0;
    if (_pos < text.length && (text[_pos] == '.' || text[_pos] == ',')) {
      _pos++;
      final fracStart = _pos;
      while (_pos < text.length) {
        final c = text.codeUnitAt(_pos);
        if (c < 0x30 || c > 0x39) break;
        _pos++;
        digits++;
      }
      fractionalDigits = _pos - fracStart;
      if (fractionalDigits == 0) return null;
    }
    if (digits == 0 || digits > 12) return null;

    var numerator = 0;
    for (var i = start; i < _pos; i++) {
      final c = text.codeUnitAt(i);
      if (c < 0x30 || c > 0x39) continue;
      numerator = numerator * 10 + (c - 0x30);
    }
    var denominator = 1;
    for (var i = 0; i < fractionalDigits; i++) {
      denominator *= 10;
    }
    final value = _CalcFraction.make(numerator, denominator);
    return value == null ? null : _Operand(value);
  }

  _CalcFraction? _add(_CalcFraction a, _CalcFraction b) =>
      _CalcFraction.make(a.n * b.d + b.n * a.d, a.d * b.d);

  _CalcFraction? _sub(_CalcFraction a, _CalcFraction b) =>
      _CalcFraction.make(a.n * b.d - b.n * a.d, a.d * b.d);

  _CalcFraction? _mul(_CalcFraction a, _CalcFraction b) =>
      _CalcFraction.make(a.n * b.n, a.d * b.d);

  _CalcFraction? _div(_CalcFraction a, _CalcFraction b) {
    if (b.n == 0) return null;
    return _CalcFraction.make(a.n * b.d, a.d * b.n);
  }
}
