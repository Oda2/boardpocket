import 'package:boardpocket/data/services/score_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ScoreCalculator basic mode', () {
    test('adds and subtracts in sequence', () {
      expect(ScoreCalculator.evaluate('1+1'), 2);
      expect(ScoreCalculator.evaluate('1+1+1+1'), 4);
      expect(ScoreCalculator.evaluate('10-3-2'), 5);
      expect(ScoreCalculator.evaluate('  -5 + 2  '), -3);
      expect(ScoreCalculator.evaluate('--5'), 5);
      expect(ScoreCalculator.evaluate('+5'), 5);
      expect(ScoreCalculator.evaluate('1+-2'), -1);
    });

    test('accepts unicode minus signs and decimal separators', () {
      expect(ScoreCalculator.evaluate('5−2'), 3);
      expect(ScoreCalculator.evaluate('5–2'), 3);
      expect(ScoreCalculator.evaluate('1.5+2.5'), 4);
      expect(ScoreCalculator.evaluate('1,5+2,5'), 4);
      expect(ScoreCalculator.evaluate('.5+.5'), 1);
    });

    test('handles percentages relative to the left operand', () {
      expect(ScoreCalculator.evaluate('10+20%'), 12);
      expect(ScoreCalculator.evaluate('100-15%'), 85);
      expect(ScoreCalculator.evaluate('100+10%+10%'), 121);
      expect(ScoreCalculator.evaluate('50%'), 1);
    });

    test('rejects multiplication, division and parentheses', () {
      expect(ScoreCalculator.evaluate('2×3'), isNull);
      expect(ScoreCalculator.evaluate('2*3'), isNull);
      expect(ScoreCalculator.evaluate('6÷2'), isNull);
      expect(ScoreCalculator.evaluate('6/2'), isNull);
      expect(ScoreCalculator.evaluate('(1+2)'), isNull);
    });

    test('rejects malformed expressions', () {
      expect(ScoreCalculator.evaluate(''), isNull);
      expect(ScoreCalculator.evaluate('   '), isNull);
      expect(ScoreCalculator.evaluate('1+'), isNull);
      expect(ScoreCalculator.evaluate('+'), isNull);
      expect(ScoreCalculator.evaluate('-'), isNull);
      expect(ScoreCalculator.evaluate('abc'), isNull);
      expect(ScoreCalculator.evaluate('1 2'), isNull);
      expect(ScoreCalculator.evaluate('1.'), isNull);
      expect(ScoreCalculator.evaluate('1..2'), isNull);
      expect(ScoreCalculator.evaluate('2%%'), isNull);
      expect(ScoreCalculator.evaluate('%'), isNull);
      expect(ScoreCalculator.evaluate(List.filled(241, '1').join()), isNull);
    });
  });

  group('ScoreCalculator advanced mode', () {
    const advanced = ScoreCalculatorMode.advanced;

    test('applies operation precedence and parentheses', () {
      expect(ScoreCalculator.evaluate('2×3+4', mode: advanced), 10);
      expect(ScoreCalculator.evaluate('2+3×4', mode: advanced), 14);
      expect(ScoreCalculator.evaluate('(2+3)×4', mode: advanced), 20);
      expect(ScoreCalculator.evaluate('2x(3+4)', mode: advanced), 14);
      expect(ScoreCalculator.evaluate('2*(3+4)', mode: advanced), 14);
      expect(ScoreCalculator.evaluate('2×(3-5)', mode: advanced), -4);
      expect(ScoreCalculator.evaluate('2×-3', mode: advanced), -6);
    });

    test('supports division with half-away-from-zero rounding', () {
      expect(ScoreCalculator.evaluate('6÷2', mode: advanced), 3);
      expect(ScoreCalculator.evaluate('10/4', mode: advanced), 3);
      expect(ScoreCalculator.evaluate('-5÷2', mode: advanced), -3);
      expect(ScoreCalculator.evaluate('1.5×2', mode: advanced), 3);
    });

    test('supports percentages in formulas', () {
      expect(ScoreCalculator.evaluate('200×15%', mode: advanced), 30);
      expect(ScoreCalculator.evaluate('200÷10%', mode: advanced), 2000);
      expect(ScoreCalculator.evaluate('(10+5)×2-10%', mode: advanced), 27);
      expect(ScoreCalculator.evaluate('100+(20+30)%', mode: advanced), 150);
      expect(ScoreCalculator.evaluate('100-10%', mode: advanced), 90);
    });

    test('rejects invalid advanced formulas and division by zero', () {
      expect(ScoreCalculator.evaluate('8÷0', mode: advanced), isNull);
      expect(ScoreCalculator.evaluate('(2+3', mode: advanced), isNull);
      expect(ScoreCalculator.evaluate('2+)', mode: advanced), isNull);
      expect(ScoreCalculator.evaluate('2×', mode: advanced), isNull);
      expect(ScoreCalculator.evaluate('2×(3+4))', mode: advanced), isNull);
      expect(ScoreCalculator.evaluate('×2', mode: advanced), isNull);
      expect(ScoreCalculator.evaluate('1%2', mode: advanced), isNull);
      expect(ScoreCalculator.evaluate('1,2.3', mode: advanced), isNull);
      expect(
        ScoreCalculator.evaluate('1.2345678901234', mode: advanced),
        isNull,
      );
      expect(
        ScoreCalculator.evaluate('999999999999×999999999999', mode: advanced),
        isNull,
      );
    });
  });
}
