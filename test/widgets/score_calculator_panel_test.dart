import 'package:boardpocket/presentation/widgets/score_calculator_panel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/test_app.dart';

void main() {
  Future<void> pumpPanel(
    WidgetTester tester, {
    String initialExpression = '',
    required ValueChanged<int> onApply,
    VoidCallback? onClose,
  }) {
    return tester.pumpWidget(
      wrapTestApp(
        Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: ScoreCalculatorPanel(
              playerId: 'p1',
              initialExpression: initialExpression,
              onApply: onApply,
              onClose: onClose ?? () {},
            ),
          ),
        ),
      ),
    );
  }

  Finder key(String id) => find.byKey(ValueKey('score-calculator-key-p1-$id'));

  Future<void> tapKey(WidgetTester tester, String id) async {
    await tester.tap(key(id));
    await tester.pump();
  }

  Future<void> tapVisibleKey(WidgetTester tester, String id) async {
    await tester.ensureVisible(key(id));
    await tester.pumpAndSettle();
    await tester.tap(key(id));
    await tester.pump();
  }

  testWidgets('basic mode runs a chained addition sequence and applies it', (
    tester,
  ) async {
    int? applied;
    await pumpPanel(tester, onApply: (value) => applied = value);

    expect(key('multiply'), findsNothing);
    expect(key('divide'), findsNothing);
    expect(key('open'), findsNothing);

    await tapKey(tester, '1');
    await tapKey(tester, 'add');
    await tapKey(tester, '1');
    await tapVisibleKey(tester, 'equals');

    expect(
      tester
          .widget<Text>(
            find.byKey(const ValueKey('score-calculator-history-p1')),
          )
          .data,
      '1+1 = 2',
    );
    final expression = tester.widget<TextField>(
      find.byKey(const ValueKey('score-calculator-expression-p1')),
    );
    expect(expression.controller!.text, '2');
    expect(
      tester
          .widget<Text>(
            find.byKey(const ValueKey('score-calculator-result-p1')),
          )
          .data,
      '= 2',
    );

    // Continue from the result: 2+1=3, then 3+1=4.
    await tapKey(tester, 'add');
    await tapKey(tester, '1');
    await tapVisibleKey(tester, 'equals');
    expect(
      tester
          .widget<Text>(
            find.byKey(const ValueKey('score-calculator-history-p1')),
          )
          .data,
      '1+1 = 2+1 = 3',
    );

    await tapKey(tester, 'add');
    await tapKey(tester, '1');
    await tapVisibleKey(tester, 'equals');
    expect(
      tester
          .widget<Text>(
            find.byKey(const ValueKey('score-calculator-history-p1')),
          )
          .data,
      '1+1 = 2+1 = 3+1 = 4',
    );
    expect(
      tester
          .widget<Text>(
            find.byKey(const ValueKey('score-calculator-result-p1')),
          )
          .data,
      '= 4',
    );

    await tester.tap(find.byKey(const ValueKey('score-calculator-apply-p1')));
    await tester.pump();
    expect(applied, 4);
  });

  testWidgets('keypad edits, replaces operators and supports percent', (
    tester,
  ) async {
    int? applied;
    await pumpPanel(tester, onApply: (value) => applied = value);

    await tapKey(tester, '5');
    await tapKey(tester, 'dot');
    await tapKey(tester, 'dot');
    await tapKey(tester, '5');
    final expression = tester.widget<TextField>(
      find.byKey(const ValueKey('score-calculator-expression-p1')),
    );
    expect(expression.controller!.text, '5.5');

    await tapKey(tester, 'backspace');
    expect(expression.controller!.text, '5.');
    await tapKey(tester, 'clear');
    expect(expression.controller!.text, '');

    await tapKey(tester, 'add');
    expect(expression.controller!.text, '');
    await tapKey(tester, 'subtract');
    await tapKey(tester, '1');
    expect(expression.controller!.text, '-1');
    await tapKey(tester, 'add');
    await tapKey(tester, 'subtract');
    await tapKey(tester, '2');
    expect(expression.controller!.text, '-1-2');
    expect(
      tester
          .widget<Text>(
            find.byKey(const ValueKey('score-calculator-result-p1')),
          )
          .data,
      '= -3',
    );

    await tapKey(tester, 'clear');
    await tapKey(tester, 'add');
    await tapKey(tester, 'dot');
    await tapKey(tester, '5');
    expect(expression.controller!.text, '0.5');

    await tapKey(tester, 'percent');
    expect(expression.controller!.text, '0.5%');
    expect(
      tester
          .widget<Text>(
            find.byKey(const ValueKey('score-calculator-result-p1')),
          )
          .data,
      'Use a base value: 100×30% = 30',
    );
    expect(
      tester
          .widget<FilledButton>(
            find.byKey(const ValueKey('score-calculator-apply-p1')),
          )
          .onPressed,
      isNull,
    );

    await tapKey(tester, 'clear');
    await tapKey(tester, '1');
    await tapKey(tester, '0');
    await tapKey(tester, '0');
    await tapKey(tester, 'add');
    await tapKey(tester, '3');
    await tapKey(tester, '0');
    await tapKey(tester, 'percent');
    expect(
      tester
          .widget<Text>(
            find.byKey(const ValueKey('score-calculator-result-p1')),
          )
          .data,
      '= 130',
    );
    await tester.tap(find.byKey(const ValueKey('score-calculator-apply-p1')));
    await tester.pump();
    expect(applied, 130);
  });

  testWidgets('manual typing validates and resets stale chains', (
    tester,
  ) async {
    int? applied;
    await pumpPanel(tester, onApply: (value) => applied = value);

    final field = find.byKey(const ValueKey('score-calculator-expression-p1'));
    await tester.enterText(field, '10+5');
    await tester.pump();
    expect(
      tester
          .widget<Text>(
            find.byKey(const ValueKey('score-calculator-result-p1')),
          )
          .data,
      '= 15',
    );

    // Basic mode rejects multiplication characters in the field.
    await tester.enterText(field, '10*5');
    await tester.pump();
    expect(tester.widget<TextField>(field).controller!.text, '10+5');

    await tester.enterText(field, '1+');
    await tester.pump();
    expect(
      tester
          .widget<Text>(
            find.byKey(const ValueKey('score-calculator-result-p1')),
          )
          .data,
      'Invalid formula',
    );
    final disabled = tester.widget<FilledButton>(
      find.byKey(const ValueKey('score-calculator-apply-p1')),
    );
    expect(disabled.onPressed, isNull);

    await tester.enterText(field, '1+1');
    await tester.pump();
    await tapVisibleKey(tester, 'equals');
    expect(
      find.byKey(const ValueKey('score-calculator-history-p1')),
      findsOneWidget,
    );

    // Manually replacing the expression clears the old chain.
    await tester.enterText(field, '4+4');
    await tester.pump();
    expect(
      find.byKey(const ValueKey('score-calculator-history-p1')),
      findsNothing,
    );
    await tapVisibleKey(tester, 'equals');
    expect(
      tester
          .widget<Text>(
            find.byKey(const ValueKey('score-calculator-history-p1')),
          )
          .data,
      '4+4 = 8',
    );
    await tester.tap(find.byKey(const ValueKey('score-calculator-apply-p1')));
    await tester.pump();
    expect(applied, 8);
  });

  testWidgets(
    'advanced mode exposes five operations, parentheses and percent',
    (tester) async {
      int? applied;
      await pumpPanel(tester, onApply: (value) => applied = value);

      await tester.tap(
        find.byKey(const ValueKey('score-calculator-advanced-p1')),
      );
      await tester.pump();

      expect(key('multiply'), findsOneWidget);
      expect(key('divide'), findsOneWidget);
      expect(key('open'), findsOneWidget);
      expect(key('close'), findsOneWidget);

      final field = find.byKey(
        const ValueKey('score-calculator-expression-p1'),
      );
      await tester.enterText(field, '(10+5)×2-10%');
      await tester.pump();
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey('score-calculator-result-p1')),
            )
            .data,
        '= 27',
      );

      await tester.tap(find.byKey(const ValueKey('score-calculator-apply-p1')));
      await tester.pump();
      expect(applied, 27);

      await tapKey(tester, 'clear');
      await tapKey(tester, '2');
      await tapKey(tester, 'multiply');
      await tapKey(tester, 'open');
      await tapKey(tester, '3');
      await tapKey(tester, 'add');
      await tapKey(tester, '4');
      await tapKey(tester, 'close');
      expect(tester.widget<TextField>(field).controller!.text, '2×(3+4)');

      await tapVisibleKey(tester, 'equals');
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey('score-calculator-history-p1')),
            )
            .data,
        '2×(3+4) = 14',
      );

      // Back to basic mode hides advanced keys and rejects × in the field.
      await tester.ensureVisible(
        find.byKey(const ValueKey('score-calculator-basic-p1')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('score-calculator-basic-p1')));
      await tester.pump();
      expect(key('multiply'), findsNothing);
      await tester.enterText(field, '2×3');
      await tester.pump();
      expect(tester.widget<TextField>(field).controller!.text, '14');
    },
  );

  testWidgets('help dialog explains modes and percentage with examples', (
    tester,
  ) async {
    await pumpPanel(tester, onApply: (_) {});

    expect(
      tester
          .widget<Text>(
            find.byKey(const ValueKey('score-calculator-mode-hint-p1')),
          )
          .data,
      '1+1=2, then +1=3 (running total)',
    );
    await tester.tap(find.byKey(const ValueKey('score-calculator-help-p1')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('score-calculator-help-dialog')),
      findsOneWidget,
    );
    expect(find.text('How the calculator works'), findsOneWidget);
    expect(find.text('Basic mode'), findsOneWidget);
    expect(find.text('Advanced mode'), findsOneWidget);
    expect(find.text('How percentage works'), findsOneWidget);
    expect(find.text('200 × 30% = 60 (30% of 200)'), findsOneWidget);
    expect(find.text('100 + 30% = 130 (adds 30% of 100)'), findsOneWidget);
    expect(find.text('100 − 30% = 70 (removes 30% of 100)'), findsOneWidget);
    expect(find.textContaining('30% alone is 0.3'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('score-calculator-help-close')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('score-calculator-help-dialog')),
      findsNothing,
    );

    await tester.tap(
      find.byKey(const ValueKey('score-calculator-advanced-p1')),
    );
    await tester.pump();
    expect(
      tester
          .widget<Text>(
            find.byKey(const ValueKey('score-calculator-mode-hint-p1')),
          )
          .data,
      'e.g. (10+5)×2−10% or 200×30% = 60',
    );
  });

  testWidgets(
    'prefills current points, closes and blocks malformed keypad input',
    (tester) async {
      var closed = 0;
      int? applied;
      await pumpPanel(
        tester,
        initialExpression: '-5',
        onApply: (value) => applied = value,
        onClose: () => closed++,
      );

      final field = find.byKey(
        const ValueKey('score-calculator-expression-p1'),
      );
      expect(tester.widget<TextField>(field).controller!.text, '-5');
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey('score-calculator-result-p1')),
            )
            .data,
        '= -5',
      );

      // Invalid keypad combinations are ignored.
      await tapKey(tester, 'dot');
      expect(tester.widget<TextField>(field).controller!.text, '-5.');
      await tapKey(tester, 'percent');
      await tapKey(tester, 'percent');
      expect(tester.widget<TextField>(field).controller!.text, '-5.');

      await tester.tap(find.byKey(const ValueKey('score-calculator-close-p1')));
      await tester.pump();
      expect(closed, 1);
      expect(applied, isNull);

      // Equals on an empty formula is a no-op.
      await tapKey(tester, 'clear');
      await tapKey(tester, 'equals');
      expect(
        find.byKey(const ValueKey('score-calculator-history-p1')),
        findsNothing,
      );
    },
  );
}
