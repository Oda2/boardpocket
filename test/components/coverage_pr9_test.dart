import 'package:boardpocket/core/components/app_search_bar.dart';
import 'package:boardpocket/core/components/app_text_field.dart';
import 'package:boardpocket/core/components/number_counter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app.dart';

Widget _host(Widget child) {
  return MaterialApp(
    localizationsDelegates: testLocalizationsDelegates,
    supportedLocales: testSupportedLocales,
    locale: testLocale,
    home: Scaffold(body: child),
  );
}

void main() {
  group('AppTextField (coverage)', () {
    testWidgets('shows hint, icon and suffix; reports changes and submit', (
      tester,
    ) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      String? changed;
      String? submitted;

      await tester.pumpWidget(
        _host(
          AppTextField(
            controller: controller,
            hint: 'Game name',
            icon: Icons.casino,
            suffixText: 'pts',
            keyboardType: TextInputType.text,
            onChanged: (value) => changed = value,
            onSubmitted: (value) => submitted = value,
          ),
        ),
      );

      expect(find.text('Game name'), findsOneWidget);
      expect(find.byIcon(Icons.casino), findsOneWidget);
      expect(find.text('pts'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Catan');
      expect(changed, 'Catan');
      expect(controller.text, 'Catan');

      await tester.testTextInput.receiveAction(TextInputAction.done);
      expect(submitted, 'Catan');
    });

    testWidgets('renders without optional decoration', (tester) async {
      await tester.pumpWidget(_host(const AppTextField(maxLines: 3)));

      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.maxLines, 3);
      expect(field.decoration?.hintText, isNull);
      expect(field.decoration?.prefixIcon, isNull);
    });
  });

  group('AppSearchBar (coverage)', () {
    testWidgets('reports typed query and filter tap', (tester) async {
      String? query;
      var filterTaps = 0;

      await tester.pumpWidget(
        _host(
          AppSearchBar(
            hint: 'Search games',
            onChanged: (value) => query = value,
            onFilterTap: () => filterTaps++,
          ),
        ),
      );

      expect(find.text('Search games'), findsOneWidget);
      expect(find.byIcon(Icons.search), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'azul');
      expect(query, 'azul');

      await tester.tap(find.byIcon(Icons.tune_rounded));
      expect(filterTaps, 1);
    });

    testWidgets('hides filter button when no callback is given', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const AppSearchBar(hint: 'Search games')));

      expect(find.byIcon(Icons.tune_rounded), findsNothing);
    });
  });

  group('NumberCounter (coverage)', () {
    testWidgets('increments and decrements within bounds', (tester) async {
      final values = <int>[];

      await tester.pumpWidget(
        _host(
          NumberCounter(
            value: 3,
            min: 1,
            max: 5,
            label: 'players',
            onChanged: values.add,
          ),
        ),
      );

      expect(find.text('3'), findsOneWidget);
      expect(find.text('players'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.add));
      await tester.tap(find.byIcon(Icons.remove));
      expect(values, [4, 2]);
    });

    testWidgets('disables buttons at min and max', (tester) async {
      final values = <int>[];

      await tester.pumpWidget(
        _host(NumberCounter(value: 1, min: 1, max: 5, onChanged: values.add)),
      );
      await tester.tap(find.byIcon(Icons.remove));
      expect(values, isEmpty);

      await tester.pumpWidget(
        _host(NumberCounter(value: 5, min: 1, max: 5, onChanged: values.add)),
      );
      await tester.tap(find.byIcon(Icons.add));
      expect(values, isEmpty);
    });
  });
}
