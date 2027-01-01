import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:boardpocket/core/components/markdown_view.dart';
import 'package:boardpocket/core/theme/app_theme.dart';
import 'package:boardpocket/data/catalog/catalog_game.dart';
import 'package:boardpocket/data/models/score_rule.dart';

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

void main() {
  group('CatalogGame equality', () {
    const game = CatalogGame(
      name: 'Catan',
      slug: 'catan',
      descriptionEn: 'Trade and build.',
      descriptionPt: 'Negocie e construa.',
      rulesEn: '## Setup',
      rulesPt: '## Preparação',
      playerCountLabel: '3-4',
      playTimeLabel: '60 min',
      designer: 'Klaus Teuber',
      bggId: 13,
      year: 1995,
      country: 'Germany',
      coverUrl: 'https://example.com/catan.jpg',
      originalLanguage: 'de',
      verification: 'verified',
    );

    test('identical and field-equal instances are equal with same hash', () {
      const copy = CatalogGame(
        name: 'Catan',
        slug: 'catan',
        descriptionEn: 'Trade and build.',
        descriptionPt: 'Negocie e construa.',
        rulesEn: '## Setup',
        rulesPt: '## Preparação',
        playerCountLabel: '3-4',
        playTimeLabel: '60 min',
        designer: 'Klaus Teuber',
        bggId: 13,
        year: 1995,
        country: 'Germany',
        coverUrl: 'https://example.com/catan.jpg',
        originalLanguage: 'de',
        verification: 'verified',
      );

      expect(game == game, isTrue);
      expect(game, equals(copy));
      expect(game.hashCode, copy.hashCode);
      expect(<CatalogGame>{game}..add(copy), hasLength(1));
    });

    test('any differing field breaks equality', () {
      expect(game == const CatalogGame(name: 'Catan', slug: 'other'), isFalse);
      expect(
        game ==
            const CatalogGame(
              name: 'Catan',
              slug: 'catan',
              descriptionEn: 'Trade and build.',
              descriptionPt: 'Negocie e construa.',
              rulesEn: '## Setup',
              rulesPt: '## Preparação',
              playerCountLabel: '3-4',
              playTimeLabel: '60 min',
              designer: 'Klaus Teuber',
              bggId: 13,
              year: 1996,
              country: 'Germany',
              coverUrl: 'https://example.com/catan.jpg',
              originalLanguage: 'de',
              verification: 'verified',
            ),
        isFalse,
      );
      // ignore: unrelated_type_equality_checks
      expect(game == 'catan', isFalse);
    });

    test('remaining equality fields, aliases and scoring parsing', () {
      CatalogGame variant({
        String? country,
        String? coverUrl,
        String? originalLanguage,
        String? verification,
        List<String> aliases = const [],
        String? scoringRuleName,
        int? scoringTarget,
      }) {
        return CatalogGame(
          name: game.name,
          slug: game.slug,
          descriptionEn: game.descriptionEn,
          descriptionPt: game.descriptionPt,
          rulesEn: game.rulesEn,
          rulesPt: game.rulesPt,
          playerCountLabel: game.playerCountLabel,
          playTimeLabel: game.playTimeLabel,
          designer: game.designer,
          bggId: game.bggId,
          year: game.year,
          country: country ?? game.country,
          coverUrl: coverUrl ?? game.coverUrl,
          originalLanguage: originalLanguage ?? game.originalLanguage,
          verification: verification ?? game.verification,
          aliases: aliases,
          scoringRule: scoringRuleName == null
              ? null
              : CatalogGame.fromJson({
                  'nome': 'Scoring',
                  'slug': 'scoring',
                  'placar': {'regra': scoringRuleName, 'meta': scoringTarget},
                }).scoringRule,
          scoringTarget: scoringTarget,
        );
      }

      expect(game == variant(country: 'Brazil'), isFalse);
      expect(
        game == variant(coverUrl: 'https://example.com/other.jpg'),
        isFalse,
      );
      expect(game == variant(originalLanguage: 'en'), isFalse);
      expect(game == variant(verification: 'unverified'), isFalse);
      expect(game == variant(aliases: ['Catan']), isFalse);
      expect(
        game == variant(scoringRuleName: 'catan', scoringTarget: 10),
        isFalse,
      );
      expect(
        variant(scoringRuleName: 'catan', scoringTarget: 10) ==
            variant(scoringRuleName: 'catan', scoringTarget: 11),
        isFalse,
      );
      expect(
        variant(aliases: ['A', 'B']) == variant(aliases: ['A', 'C']),
        isFalse,
      );
      expect(variant(aliases: ['A']) == variant(aliases: ['A']), isTrue);

      final aliasesString = CatalogGame.fromJson({
        'nome': 'Alias Game',
        'slug': 'alias-game',
        'apelidos': '  Alias One  ',
      });
      expect(aliasesString.aliases, ['Alias One']);
      final emptyAliases = CatalogGame.fromJson({
        'nome': 'Alias Game',
        'slug': 'alias-game',
        'apelidos': '   ',
      });
      expect(emptyAliases.aliases, isEmpty);

      final keyedScoring = CatalogGame.fromJson({
        'nome': 'Scoring',
        'slug': 'scoring',
        'placar': {'tipo': 'soma_cartas', 'target_score': '150'},
      });
      expect(keyedScoring.scoringRule, ScoreRule.cards);
      expect(keyedScoring.scoringTarget, 150);
      final aliasScoring = CatalogGame.fromJson({
        'nome': 'Scoring',
        'slug': 'scoring',
        'placar': {'rule': 'personalizada', 'pontos': 25},
      });
      expect(aliasScoring.scoringRule, ScoreRule.custom);
      expect(aliasScoring.scoringTarget, 25);
      final flip = CatalogGame.fromJson({
        'nome': 'Scoring',
        'slug': 'scoring',
        'placar': {'regra': 'flip7', 'meta': 0},
      });
      expect(flip.scoringRule, ScoreRule.cards);
      expect(flip.scoringTarget, isNull);
      expect(
        CatalogGame.fromJson({
          'nome': 'Scoring',
          'slug': 'scoring',
          'placar': {'regra': 'desconhecida'},
        }).scoringRule,
        isNull,
      );
    });

    test('toString shows slug and name', () {
      expect(game.toString(), 'CatalogGame(catan, "Catan")');
    });
  });

  group('MarkdownView extra blocks', () {
    testWidgets('renders fenced code block literally', (tester) async {
      await pumpMarkdown(
        tester,
        'Roll:\n\n```\n1d6 + 2\n**not bold**\n```\n\nDone.',
      );

      expect(find.textContaining('1d6 + 2'), findsOneWidget);
      expect(find.textContaining('**not bold**'), findsOneWidget);
      expect(find.text('Done.'), findsOneWidget);
    });

    testWidgets('tolerates unclosed fence', (tester) async {
      await pumpMarkdown(tester, '```\nopen ended');

      expect(find.textContaining('open ended'), findsOneWidget);
    });

    testWidgets('renders blockquote with nested markdown', (tester) async {
      await pumpMarkdown(
        tester,
        '> **Note:** the robber blocks production.\n\nAfter.',
      );

      expect(find.textContaining('Note:'), findsOneWidget);
      expect(find.text('After.'), findsOneWidget);
    });

    testWidgets('renders h3/h4 headings in light and dark', (tester) async {
      await pumpMarkdown(tester, '### Trading\n\n#### Ports');
      expect(find.text('Trading'), findsOneWidget);
      expect(find.text('Ports'), findsOneWidget);

      await pumpMarkdown(
        tester,
        '### Trading\n\n#### Ports',
        theme: AppTheme.darkTheme,
      );
      expect(find.text('Trading'), findsOneWidget);
    });

    testWidgets('checkbox items show box glyphs without the marker', (
      tester,
    ) async {
      await pumpMarkdown(
        tester,
        '- [ ] Shuffle the deck\n- [x] Place the board\n- [X] Pick colors',
      );

      expect(find.textContaining('Shuffle the deck'), findsOneWidget);
      expect(find.textContaining('[ ]'), findsNothing);
      expect(find.textContaining('☐'), findsOneWidget);
      expect(find.textContaining('☑'), findsNWidgets(2));
    });

    testWidgets('wrapped list continuation joins the previous item', (
      tester,
    ) async {
      await pumpMarkdown(
        tester,
        '- Draw two cards\n  and keep one of them\n- End turn',
      );

      expect(
        find.textContaining('Draw two cards and keep one of them'),
        findsOneWidget,
      );
      expect(find.textContaining('End turn'), findsOneWidget);
    });

    testWidgets('image renders alt text, escapes and strikethrough work', (
      tester,
    ) async {
      await pumpMarkdown(
        tester,
        '![box cover](https://example.com/c.jpg) costs \\*5\\* '
        '~~gold~~ coins.',
      );

      expect(find.textContaining('box cover'), findsOneWidget);
      expect(find.textContaining('*5*'), findsOneWidget);
      expect(find.textContaining('gold'), findsOneWidget);
    });
  });
}
