import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:boardpocket/core/components/games/finger_picker_components.dart';

import '../helpers/test_app.dart';

void main() {
  group('CountdownOverlay', () {
    testWidgets('renders countdown number', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          locale: testLocale,
          home: Scaffold(
            body: CountdownOverlay(
              count: 3,
              label: 'seconds',
              animation: const AlwaysStoppedAnimation(0.5),
            ),
          ),
        ),
      );

      expect(find.text('3'), findsOneWidget);
      expect(find.text('seconds'), findsOneWidget);
    });
  });

  group('FingerPointer', () {
    testWidgets('renders at position', (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          locale: testLocale,
          home: Scaffold(
            body: Stack(
              children: [
                FingerPointer(position: Offset(100, 200), color: Colors.blue),
              ],
            ),
          ),
        ),
      );

      expect(find.byType(FingerPointer), findsOneWidget);
    });
  });

  group('FingerPickerCanvas', () {
    testWidgets('renders child', (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          locale: testLocale,
          home: Scaffold(body: FingerPickerCanvas(child: Text('Content'))),
        ),
      );

      expect(find.text('Content'), findsOneWidget);
    });
  });

  group('winner clarity', () {
    test('palette has 16 unique colors before repeating', () {
      final colors = [
        for (var i = 0; i < 16; i++) FingerPickerPalette.colorFor(i),
      ];
      expect(colors.toSet(), hasLength(16));
      expect(FingerPickerPalette.colorFor(16), colors.first);
    });

    testWidgets('finger shows its number badge', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          locale: testLocale,
          home: Scaffold(
            body: Stack(
              children: [
                FingerPointer(
                  position: Offset(100, 100),
                  color: Colors.blue,
                  number: 12,
                ),
              ],
            ),
          ),
        ),
      );
      expect(find.text('12'), findsOneWidget);
      expect(find.byIcon(Icons.touch_app), findsOneWidget);
    });

    testWidgets('winner is enlarged with trophy, loser dimmed', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          locale: testLocale,
          home: Scaffold(
            body: Stack(
              children: [
                FingerPointer(
                  position: Offset(80, 100),
                  color: Colors.blue,
                  number: 1,
                  isDimmed: true,
                ),
                FingerPointer(
                  position: Offset(220, 100),
                  color: Colors.red,
                  number: 2,
                  isSelected: true,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byIcon(Icons.emoji_events), findsOneWidget);
      final scales = tester
          .widgetList<AnimatedScale>(find.byType(AnimatedScale))
          .map((w) => w.scale)
          .toList();
      expect(scales, contains(1.55));
      final opacities = tester
          .widgetList<AnimatedOpacity>(find.byType(AnimatedOpacity))
          .map((w) => w.opacity)
          .toList();
      expect(opacities, contains(0.28));
    });
  });
}
