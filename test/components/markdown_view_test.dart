import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:boardpocket/core/components/markdown_view.dart';
import 'package:boardpocket/core/theme/app_theme.dart';

import '../helpers/test_app.dart';

Future<void> pumpMarkdown(
  WidgetTester tester,
  String markdown, {
  ThemeData? theme,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      locale: testLocale,
      theme: theme ?? AppTheme.lightTheme,
      home: Scaffold(
        body: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: MarkdownView(markdown: markdown),
          ),
        ),
      ),
    ),
  );
}

/// All leaf [TextSpan]s (with text) inside the first matching [Text].
List<TextSpan> leafSpans(WidgetTester tester, Finder finder) {
  final text = tester.widget<Text>(finder);
  final spans = <TextSpan>[];
  void visit(InlineSpan span) {
    if (span is TextSpan) {
      if (span.text != null && span.text!.isNotEmpty) spans.add(span);
      span.children?.forEach(visit);
    }
  }

  if (text.textSpan != null) visit(text.textSpan!);
  return spans;
}

void main() {
  group('MarkdownView', () {
    testWidgets('renders heading, paragraph and bold', (tester) async {
      await pumpMarkdown(
        tester,
        '## Setup\n\nPlace the **board** in the center of the table.',
      );

      expect(find.text('Setup'), findsOneWidget);
      expect(
        find.textContaining('Place the board in the center'),
        findsOneWidget,
      );

      final spans = leafSpans(tester, find.textContaining('Place the board'));
      final bold = spans.where((s) => s.text == 'board');
      expect(bold, hasLength(1));
      expect(bold.single.style?.fontWeight, FontWeight.w700);
    });

    testWidgets('heading is exposed as a semantics header', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpMarkdown(tester, '### Scoring\n\nCount your points.');

      expect(
        tester.getSemantics(find.text('Scoring')),
        matchesSemantics(label: 'Scoring', isHeader: true),
      );
      handle.dispose();
    });

    testWidgets('renders unordered, ordered and nested lists', (tester) async {
      await pumpMarkdown(
        tester,
        '- 48 Country Tiles\n'
        '  - 10 Airplane Tiles\n'
        '* Game Board\n'
        '\n'
        '1. Open the board.\n'
        '2. Shuffle the tiles.',
      );

      expect(find.textContaining('48 Country Tiles'), findsOneWidget);
      expect(find.textContaining('10 Airplane Tiles'), findsOneWidget);
      expect(find.textContaining('Game Board'), findsOneWidget);
      expect(find.text('•'), findsNWidgets(3));
      expect(find.text('1.'), findsOneWidget);
      expect(find.text('2.'), findsOneWidget);
      expect(find.textContaining('Shuffle the tiles.'), findsOneWidget);
    });

    testWidgets('renders table with header and body cells', (tester) async {
      await pumpMarkdown(
        tester,
        '| Players | Treasures to Win |\n'
        '|---|---:|\n'
        '| 2 | 6 |\n'
        '| **3** | 5 |',
      );

      expect(find.text('Players'), findsOneWidget);
      expect(find.text('Treasures to Win'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('6'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('5'), findsOneWidget);
      expect(find.byType(Table), findsOneWidget);

      final headerSpans = leafSpans(tester, find.text('Players'));
      expect(headerSpans.single.style?.fontWeight, FontWeight.w700);
    });

    testWidgets('renders horizontal rule and blockquote', (tester) async {
      await pumpMarkdown(
        tester,
        'Before.\n\n---\n\n> **Note:** ties go to the youngest player.',
      );

      expect(find.byType(Divider), findsOneWidget);
      expect(
        find.textContaining('Note: ties go to the youngest player.'),
        findsOneWidget,
      );
    });

    testWidgets('renders italic, code and link as styled text', (tester) async {
      await pumpMarkdown(
        tester,
        'A *connected* chain uses `Days 1-10`, see [the rules](https://example.com).',
      );

      expect(
        find.textContaining('A connected chain uses Days 1-10, see the rules.'),
        findsOneWidget,
      );
      final spans = leafSpans(tester, find.textContaining('connected'));
      expect(
        spans.singleWhere((s) => s.text == 'connected').style?.fontStyle,
        FontStyle.italic,
      );
      expect(
        spans.singleWhere((s) => s.text == 'the rules').style?.decoration,
        TextDecoration.underline,
      );
    });

    testWidgets('skips YAML front matter from catalog rules', (tester) async {
      await pumpMarkdown(
        tester,
        '---\n'
        'title: "10 Days in Europe"\n'
        'bgg_id: 5867\n'
        '---\n'
        '\n'
        '## Components\n'
        '\n'
        '- Game Board',
      );

      expect(find.textContaining('bgg_id'), findsNothing);
      expect(find.textContaining('10 Days in Europe'), findsNothing);
      expect(find.text('Components'), findsOneWidget);
      expect(find.byType(Divider), findsNothing);
    });

    testWidgets('empty markdown renders nothing', (tester) async {
      await pumpMarkdown(tester, '   \n\n  ');

      expect(find.byType(Text), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('malformed markdown degrades to plain text', (tester) async {
      await pumpMarkdown(
        tester,
        '**unclosed bold and [a link]( and | not | a table |\n'
        'second line with player_count intact',
      );

      expect(tester.takeException(), isNull);
      expect(find.textContaining('unclosed bold'), findsOneWidget);
      expect(find.textContaining('player_count'), findsOneWidget);
    });

    testWidgets('renders in dark theme', (tester) async {
      await pumpMarkdown(
        tester,
        '## Preparação\n\nColoque o **tabuleiro** no centro.',
        theme: AppTheme.darkTheme,
      );

      expect(find.text('Preparação'), findsOneWidget);
      expect(
        find.textContaining('Coloque o tabuleiro no centro.'),
        findsOneWidget,
      );
    });
  });
}
