import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:boardpocket/core/components/animations/animated_die.dart';

import '../helpers/test_app.dart';

Widget wrap(Widget child) => MaterialApp(
  localizationsDelegates: testLocalizationsDelegates,
  supportedLocales: testSupportedLocales,
  locale: testLocale,
  home: Scaffold(body: Center(child: child)),
);

String? dieLabel(WidgetTester tester) {
  final semantics = tester.widgetList<Semantics>(find.byType(Semantics));
  for (final s in semantics) {
    final label = s.properties.label;
    if (label != null && label.startsWith('d')) return label;
  }
  return null;
}

void main() {
  group('AnimatedDie', () {
    testWidgets('shows the rolled value and the die type', (tester) async {
      await tester.pumpWidget(wrap(const AnimatedDie(sides: 20, value: 17)));

      expect(find.text('d20'), findsOneWidget);
      expect(dieLabel(tester), 'd20: 17');
    });

    testWidgets('renders different die types', (tester) async {
      for (final sides in [4, 6, 8, 10, 12, 20, 100]) {
        await tester.pumpWidget(wrap(AnimatedDie(sides: sides, value: 1)));
        expect(
          find.text(sides == 100 ? 'd100 · 1' : 'd$sides'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('shows the new value when the roll finishes', (tester) async {
      await tester.pumpWidget(wrap(const AnimatedDie(sides: 6, value: 2)));
      expect(dieLabel(tester), 'd6: 2');

      await tester.pumpWidget(wrap(const AnimatedDie(sides: 6, value: 5)));
      await tester.pumpAndSettle();

      expect(dieLabel(tester), 'd6: 5');
    });

    testWidgets('tumbling does not throw', (tester) async {
      await tester.pumpWidget(
        wrap(const AnimatedDie(sides: 4, value: 1, isRolling: true)),
      );

      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('tumbles every die shape without painting errors', (
      tester,
    ) async {
      for (final sides in [4, 6, 8, 10, 12, 20, 100]) {
        await tester.pumpWidget(
          wrap(AnimatedDie(sides: sides, value: 1, isRolling: true)),
        );
        for (var i = 0; i < 12; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          expect(tester.takeException(), isNull, reason: 'd$sides frame $i');
        }
      }
    });

    testWidgets('settles back to the real value when the roll stops', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(const AnimatedDie(sides: 20, value: 13, isRolling: true)),
      );
      await tester.pump(const Duration(milliseconds: 50));

      await tester.pumpWidget(
        wrap(const AnimatedDie(sides: 20, value: 13, isRolling: false)),
      );
      await tester.pumpAndSettle();

      expect(dieLabel(tester), 'd20: 13');
      expect(tester.takeException(), isNull);
    });

    testWidgets('does not overflow at the size used by the roller', (
      tester,
    ) async {
      await tester.pumpWidget(wrap(const AnimatedDie(sides: 100, value: 99)));

      expect(tester.takeException(), isNull);
    });

    testWidgets('survives a long tumble without leaking animations', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(const AnimatedDie(sides: 20, value: 1, isRolling: true)),
      );
      await tester.pump(const Duration(seconds: 1));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });
}
