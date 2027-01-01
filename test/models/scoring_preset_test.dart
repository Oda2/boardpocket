import 'package:boardpocket/data/models/score_rule.dart';
import 'package:boardpocket/data/models/scoring_preset.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LocalizedText', () {
    test('parses strings, maps, aliases and fallbacks', () {
      final fromString = LocalizedText.fromJson('Catan');
      expect(fromString.forLanguage('en'), 'Catan');
      expect(fromString.forLanguage('pt-BR'), 'Catan');
      expect(fromString.forLanguage('es-ES'), 'Catan');

      final aliased = LocalizedText.fromJson({
        'pt-br': ' Olá ',
        'PT': 'ignored duplicate',
        'es_es': 'Hola',
        'en-us': 'Hello',
        'de': 'Hallo',
      });
      expect(aliased.values['ptbr'], 'ignored duplicate');
      expect(aliased.values['ptbr'], isNotNull);
      expect(aliased.forLanguage('es'), 'Hola');
      expect(aliased.forLanguage('en'), 'Hello');
      expect(aliased.forLanguage('fr'), 'Hello');
      expect(aliased.values['de'], 'Hallo');

      final onlyOther = LocalizedText.fromJson({'fr': 'Bonjour'});
      expect(onlyOther.values['en'], 'Bonjour');
      expect(onlyOther.values['ptbr'], 'Bonjour');
      expect(onlyOther.values['es'], 'Bonjour');
      expect(onlyOther.forLanguage('pt'), 'Bonjour');
      expect(onlyOther.forLanguage('es'), 'Bonjour');

      final emptyMap = LocalizedText.fromJson({
        'en': '  ',
        'pt': '',
      }, fallback: 'Fallback');
      expect(emptyMap.values.values, everyElement('Fallback'));
      final notMap = LocalizedText.fromJson(42, fallback: 'Other');
      expect(notMap.forLanguage('en'), 'Other');

      const empty = LocalizedText({});
      expect(empty.forLanguage('pt'), '');
      expect(empty.forLanguage('es'), '');
      expect(empty.forLanguage('en'), '');
      expect(empty.isEmpty, isTrue);
      expect(const LocalizedText({'en': 'x'}).isEmpty, isFalse);
    });

    test('supports equality, hashing and unmodifiable JSON', () {
      const a = LocalizedText({'en': 'Hi', 'ptbr': 'Oi'});
      const b = LocalizedText({'ptbr': 'Oi', 'en': 'Hi'});
      const shorter = LocalizedText({'en': 'Hi'});
      const different = LocalizedText({'en': 'Hello', 'ptbr': 'Oi'});
      expect(a, a);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(shorter));
      expect(a, isNot(different));
      expect(a, isNot('not a localized text'));
      final json = a.toJson();
      expect(json, {'en': 'Hi', 'ptbr': 'Oi'});
      expect(() => json['en'] = 'changed', throwsUnsupportedError);
    });
  });

  group('PresetCategory', () {
    test('parses valid categories and rejects malformed ones', () {
      final category = PresetCategory.fromJson({
        'id': ' city ',
        'pontos': '2',
        'rotulo': {'en': 'City', 'pt-br': 'Cidade'},
      });
      expect(category.id, 'city');
      expect(category.points, 2);
      expect(category.toCategory('pt').label, 'Cidade');
      expect(category.toJson(), {
        'id': 'city',
        'pontos': 2,
        'rotulo': {'en': 'City', 'ptbr': 'Cidade', 'es': 'City'},
      });

      final aliases = PresetCategory.fromJson({
        'id': 'road',
        'points': 1,
        'label': 'Road',
      });
      expect(aliases.points, 1);
      expect(aliases.label.forLanguage('en'), 'Road');

      expect(
        () => PresetCategory.fromJson({'id': ' ', 'pontos': 1}),
        throwsFormatException,
      );
      expect(
        () => PresetCategory.fromJson({'id': 'city', 'pontos': 'x'}),
        throwsFormatException,
      );
      expect(
        () => PresetCategory.fromJson({'id': 'city'}),
        throwsFormatException,
      );

      expect(category, category);
      expect(category, isNot(aliases));
      expect(category, isNot('category'));
      expect(
        category.hashCode,
        PresetCategory.fromJson(category.toJson()).hashCode,
      );
    });
  });

  group('ScoringPreset', () {
    test('parses aliases, categories, game link and all rule names', () {
      final preset = ScoringPreset.fromJson({
        'slug': 'card-game',
        'name': {'en': 'Card Game', 'pt': 'Jogo de Cartas'},
        'description': 'Sum cards',
        'rule': 'flip-7',
        'target': '200',
        'entrada': 'cards_and_input',
        'icone': 'train',
        'jogo': {
          'slug': ' flip-7 ',
          'nome': {'en': 'Flip 7'},
        },
        'categories': [
          {'id': 'bonus', 'points': 10, 'label': 'Bonus'},
        ],
        'builtIn': false,
      });
      expect(preset.rule, ScoreRule.cards);
      expect(preset.target, 200);
      expect(preset.cardInputMode, CardInputMode.cardsAndInput);
      expect(preset.gameSlug, 'flip-7');
      expect(preset.gameTitle, 'Flip 7');
      expect(preset.icon, 'train');
      expect(preset.builtIn, isFalse);
      expect(preset.nameFor('pt'), 'Jogo de Cartas');
      expect(preset.descriptionFor('en'), 'Sum cards');
      expect(preset.categoriesFor('pt').single.label, 'Bonus');

      final rules = {
        'padrao': ScoreRule.standard,
        'points': ScoreRule.standard,
        'menor': ScoreRule.lowest,
        'lowest_wins': ScoreRule.lowest,
        'catan': ScoreRule.catan,
        'cartas': ScoreRule.cards,
        'flip7': ScoreRule.cards,
        'personalizada': ScoreRule.custom,
        'custom': ScoreRule.custom,
      };
      for (final entry in rules.entries) {
        final parsed = ScoringPreset.fromJson({
          'slug': 'preset-${entry.key.replaceAll('_', '-')}',
          'nome': 'Preset',
          'regra': entry.key,
        });
        expect(parsed.rule, entry.value);
      }

      final gameString = ScoringPreset.fromJson({
        'slug': 'game-string',
        'nome': 'Game',
        'regra': 'standard',
        'game': 'azul',
        'card_input_mode': 'cards_only',
      });
      expect(gameString.gameSlug, 'azul');
      expect(gameString.cardInputMode, CardInputMode.cardsOnly);

      final gameMapString = ScoringPreset.fromJson({
        'slug': 'game-map',
        'nome': 'Game',
        'regra': 'standard',
        'jogo': {'slug': 'catan', 'name': ' Catan '},
        'input_mode': 'cards',
      });
      expect(gameMapString.gameSlug, 'catan');
      expect(gameMapString.gameTitle, 'Catan');

      final explicit = ScoringPreset.fromJson({
        'slug': 'explicit',
        'nome': 'Game',
        'regra': 'standard',
        'jogo_slug': 'ticket-to-ride',
        'jogo_nome': 'Ticket to Ride',
        'jogo': {'slug': 'ignored', 'nome': 'Ignored'},
        'meta': 0,
      });
      expect(explicit.gameSlug, 'ticket-to-ride');
      expect(explicit.gameTitle, 'Ticket to Ride');
      expect(explicit.target, isNull);
      expect(explicit.builtIn, isTrue);
    });

    test('rejects invalid payloads', () {
      expect(
        () => ScoringPreset.fromJson({
          'slug': 'Bad Slug!',
          'nome': 'Name',
          'regra': 'standard',
        }),
        throwsFormatException,
      );
      expect(
        () => ScoringPreset.fromJson({'slug': 'missing-rule', 'nome': 'Name'}),
        throwsFormatException,
      );
      expect(
        () => ScoringPreset.fromJson({
          'slug': 'bad-rule',
          'nome': 'Name',
          'regra': 'unknown',
        }),
        throwsFormatException,
      );
      expect(
        () => ScoringPreset.fromJson({'slug': 'no-name', 'regra': 'standard'}),
        throwsFormatException,
      );
      expect(
        () => ScoringPreset.fromJson({
          'slug': 'bad-category',
          'nome': 'Name',
          'regra': 'custom',
          'categorias': ['not-a-map'],
        }),
        throwsFormatException,
      );
    });

    test('serializes rows and round-trips maps, JSON and maps fallback', () {
      final preset = ScoringPreset.fromJson({
        'slug': 'catan',
        'nome': 'Catan',
        'regra': 'catan',
        'meta': 10,
        'categorias': [
          {'id': 'city', 'pontos': 2, 'rotulo': 'City'},
        ],
        'entrada': 'cards',
        'jogo_slug': 'catan',
        'jogo_nome': 'Catan',
      });
      final json = preset.toJson();
      expect(json['slug'], 'catan');
      expect(json['meta'], 10);
      expect(json['entrada'], 'cards');
      expect(preset.copyWith(icon: 'castle').toJson()['icone'], 'castle');
      expect(preset.copyWith(icon: null).icon, isNull);
      expect(json['jogo_slug'], 'catan');
      expect(json['jogo_nome'], 'Catan');
      expect(ScoringPreset.fromJson(json), preset);
      expect(ScoringPreset.fromJson(preset.toJson()).hashCode, preset.hashCode);

      final row = preset.toRowMap();
      expect(row['slug'], 'catan');
      expect(row['built_in'], 1);
      expect(row['updated_at'], isA<int>());
      expect(ScoringPreset.fromRowMap(row), preset);

      final fromMapData = ScoringPreset.fromRowMap({
        'slug': 'map-data',
        'data': {'slug': 'ignored', 'nome': 'Map', 'regra': 'standard'},
        'built_in': true,
      });
      expect(fromMapData.slug, 'map-data');
      expect(fromMapData.builtIn, isTrue);

      final flat = ScoringPreset.fromRowMap({
        'slug': 'flat',
        'nome': 'Flat',
        'regra': 'standard',
        'built_in': 1,
      });
      expect(flat.slug, 'flat');
      expect(flat.builtIn, isTrue);

      final rowBuiltIn = ScoringPreset.fromRowMap({
        'slug': 'row-built',
        'data': '{"slug":"row-built","nome":"Row","regra":"standard"}',
      }, builtIn: true);
      expect(rowBuiltIn.builtIn, isTrue);

      final legacyRow = ScoringPreset.fromRowMap({
        'slug': 'legacy',
        'data': '{"nome":"Legacy","regra":"standard"}',
      });
      expect(legacyRow.slug, 'legacy');

      expect(
        () => ScoringPreset.fromRowMap({'slug': 'bad', 'data': '[1,2,3]'}),
        throwsFormatException,
      );
    });

    test('copyWith handles every field and explicit null clearing', () {
      final base = ScoringPreset.fromJson({
        'slug': 'base',
        'nome': 'Base',
        'descricao': 'Description',
        'regra': 'custom',
        'meta': 50,
        'entrada': 'cards',
        'jogo_slug': 'game',
        'jogo_nome': 'Game',
        'categorias': [
          {'id': 'a', 'pontos': 1, 'rotulo': 'A'},
        ],
      });
      final copied = base.copyWith(
        slug: 'copy',
        name: const LocalizedText({'en': 'Copy'}),
        description: const LocalizedText({'en': 'New'}),
        rule: ScoreRule.standard,
        target: null,
        categories: const [],
        cardInputMode: CardInputMode.inputOnly,
        gameSlug: null,
        gameTitle: null,
        builtIn: false,
      );
      expect(copied.slug, 'copy');
      expect(copied.name.forLanguage('en'), 'Copy');
      expect(copied.description.forLanguage('en'), 'New');
      expect(copied.rule, ScoreRule.standard);
      expect(copied.target, isNull);
      expect(copied.categories, isEmpty);
      expect(copied.cardInputMode, CardInputMode.inputOnly);
      expect(copied.gameSlug, isNull);
      expect(copied.gameTitle, isNull);
      expect(copied.builtIn, isFalse);
      expect(base.copyWith(), base);
      expect(base.copyWith(target: 99).target, 99);
      expect(base.copyWith(gameSlug: 'other').gameSlug, 'other');
      expect(base.copyWith(gameTitle: 'Other').gameTitle, 'Other');
      expect(base.toString(), 'ScoringPreset(base)');
    });

    test('equality compares every field and category list', () {
      final base = ScoringPreset.fromJson({
        'slug': 'base',
        'nome': 'Base',
        'descricao': 'Desc',
        'regra': 'custom',
        'meta': 10,
        'entrada': 'cards',
        'jogo_slug': 'game',
        'jogo_nome': 'Game',
        'categorias': [
          {'id': 'a', 'pontos': 1, 'rotulo': 'A'},
          {'id': 'b', 'pontos': 2, 'rotulo': 'B'},
        ],
        'builtIn': true,
      });
      expect(base, base);
      expect(base, ScoringPreset.fromJson(base.toJson()));
      expect(base, isNot('not a preset'));
      final variants = [
        base.copyWith(slug: 'other'),
        base.copyWith(name: const LocalizedText({'en': 'Other'})),
        base.copyWith(description: const LocalizedText({'en': 'Other'})),
        base.copyWith(rule: ScoreRule.standard),
        base.copyWith(target: 20),
        base.copyWith(cardInputMode: CardInputMode.inputOnly),
        base.copyWith(icon: 'train'),
        base.copyWith(gameSlug: 'other'),
        base.copyWith(gameTitle: 'Other'),
        base.copyWith(builtIn: false),
        base.copyWith(categories: const []),
        base.copyWith(
          categories: [
            const PresetCategory(
              id: 'a',
              points: 99,
              label: LocalizedText({'en': 'A'}),
            ),
            base.categories[1],
          ],
        ),
      ];
      for (final variant in variants) {
        expect(base, isNot(variant));
      }
    });
  });
}
