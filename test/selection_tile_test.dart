import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:boardpocket/core/theme/app_theme.dart';
import 'package:boardpocket/presentation/widgets/game_actions_sheet.dart';
import 'package:boardpocket/presentation/widgets/selection_tile.dart';

void main() {
  group('SelectionTile zebra (print 2 Jan 2027)', () {
    test('even rows transparent, odd rows tinted, both themes', () {
      for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
        expect(SelectionTile.rowColor(theme, 0), Colors.transparent);
        expect(SelectionTile.rowColor(theme, 2), Colors.transparent);
        final odd = SelectionTile.rowColor(theme, 1);
        expect(odd, isNot(Colors.transparent));
        expect(odd.a, greaterThan(0));
        expect(odd.a, lessThan(0.15), reason: 'tint stays subtle');
        expect(SelectionTile.rowColor(theme, 3), odd);
      }
    });

    test('dark tint is stronger than light so it stays visible', () {
      final light = SelectionTile.rowColor(AppTheme.lightTheme, 1);
      final dark = SelectionTile.rowColor(AppTheme.darkTheme, 1);
      expect(dark.a, greaterThan(light.a));
    });

    test('selected wins over zebra on any row', () {
      for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
        final selected = SelectionTile.rowColor(theme, 0, selected: true);
        expect(selected, SelectionTile.rowColor(theme, 1, selected: true));
        expect(selected, isNot(Colors.transparent));
        expect(selected, isNot(SelectionTile.rowColor(theme, 1)));
      }
    });

    testWidgets('rows render alternating fills and stay tappable', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Column(
              children: [
                for (var i = 0; i < 4; i++)
                  SelectionTile(
                    key: ValueKey('row-$i'),
                    index: i,
                    selected: i == 2,
                    title: Text('Row $i'),
                    onTap: () => taps++,
                  ),
              ],
            ),
          ),
        ),
      );
      final tiles = tester.widgetList<ListTile>(find.byType(ListTile)).toList();
      expect(tiles, hasLength(4));
      expect(tiles[0].tileColor, Colors.transparent);
      expect(tiles[1].tileColor, isNot(Colors.transparent));
      expect(tiles[2].tileColor, isNot(tiles[1].tileColor));
      expect(tiles[3].tileColor, tiles[1].tileColor);
      await tester.tap(find.byKey(const ValueKey('row-1')));
      expect(taps, 1);
    });

    testWidgets('rounded rows get a soft band shape', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: SelectionTile(index: 1, rounded: true, title: Text('A')),
          ),
        ),
      );
      final tile = tester.widget<ListTile>(find.byType(ListTile));
      expect(tile.shape, isA<RoundedRectangleBorder>());
      expect(tile.tileColor, isNot(Colors.transparent));
    });

    testWidgets('game options sheet rows alternate', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showGameActionsSheet(
                  context,
                  title: 'Game',
                  options: const [
                    GameActionOption(
                      value: 'a',
                      key: ValueKey('opt-a'),
                      icon: Icons.play_arrow,
                      label: 'Play',
                    ),
                    GameActionOption(
                      value: 'b',
                      key: ValueKey('opt-b'),
                      icon: Icons.edit,
                      label: 'Edit',
                    ),
                    GameActionOption(
                      value: 'c',
                      key: ValueKey('opt-c'),
                      icon: Icons.delete,
                      label: 'Remove',
                      destructive: true,
                    ),
                  ],
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      final tiles = tester.widgetList<ListTile>(find.byType(ListTile)).toList();
      expect(tiles, hasLength(3));
      expect(tiles[0].tileColor, Colors.transparent);
      expect(tiles[1].tileColor, isNot(Colors.transparent));
      expect(tiles[2].tileColor, Colors.transparent);
    });
  });
}
