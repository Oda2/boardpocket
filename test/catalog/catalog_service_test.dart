import 'dart:convert';

import 'package:boardpocket/data/catalog/catalog_service.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> gameJson({
  String nome = 'Catan',
  String? slug = 'catan',
  Map<String, String> descricao = const {'en': 'EN desc', 'ptbr': 'PT desc'},
  String? rulesEn,
  String? rulesPt,
  Object? ano = 1995,
  String pais = 'Germany',
  String capa = 'https://example.com/catan.jpg',
  String idioma = 'de',
  String verificacao = 'verified',
}) {
  return {
    'nome': nome,
    'slug': ?slug,
    'descricao': descricao,
    'regras_markdown': {
      'en':
          rulesEn ??
          '---\n'
              'title: "$nome"\n'
              'bgg_id: 13\n'
              'player_count: "3-4"\n'
              'play_time: "60-120 min"\n'
              'designer: "Klaus Teuber"\n'
              'verification: "verified"\n'
              '---\n\n\n## Setup\n\nPlace the tiles.',
      'ptbr':
          rulesPt ??
          '---\n'
              'player_count: "3-4"\n'
              'play_time: "60-120 min"\n'
              '---\n\n## Preparação\n\nPosicione as peças.',
    },
    'ano_lancamento': ano,
    'pais': pais,
    'link_capa': capa,
    'idioma_original': idioma,
    'verificacao': verificacao,
  };
}

CatalogGame gameWithFrontmatter(String frontmatterLines) {
  return CatalogGame.fromJson(
    gameJson(rulesEn: '---\n$frontmatterLines\n---\n\nBody.', rulesPt: ''),
  );
}

void main() {
  group('CatalogGame.fromJson', () {
    test('parses fields and strips frontmatter from rules', () {
      final game = CatalogGame.fromJson(gameJson());

      expect(game.name, 'Catan');
      expect(game.slug, 'catan');
      expect(game.descriptionEn, 'EN desc');
      expect(game.descriptionPt, 'PT desc');
      expect(game.rulesEn, '## Setup\n\nPlace the tiles.');
      expect(game.rulesPt, '## Preparação\n\nPosicione as peças.');
      expect(game.rulesEn, isNot(contains('player_count')));
      expect(game.playerCountLabel, '3-4');
      expect(game.playTimeLabel, '60-120 min');
      expect(game.designer, 'Klaus Teuber');
      expect(game.bggId, 13);
      expect(game.year, 1995);
      expect(game.country, 'Germany');
      expect(game.coverUrl, 'https://example.com/catan.jpg');
      expect(game.originalLanguage, 'de');
      expect(game.verification, 'verified');
    });

    test('reads frontmatter from ptbr when en has none', () {
      final game = CatalogGame.fromJson(
        gameJson(
          rulesEn: '## Setup\n\nNo frontmatter here.',
          rulesPt: "---\nplayer_count: '2-5'\ndesigner: Alguém\n---\n\nCorpo.",
        ),
      );

      expect(game.playerCountLabel, '2-5');
      expect(game.designer, 'Alguém');
      expect(game.rulesEn, '## Setup\n\nNo frontmatter here.');
      expect(game.rulesPt, 'Corpo.');
    });

    test('unclosed frontmatter is left untouched', () {
      final game = CatalogGame.fromJson(
        gameJson(
          rulesEn: '---\nplayer_count: "2"\nNo closing fence.',
          rulesPt: '',
        ),
      );

      expect(game.playerCountLabel, isNull);
      expect(game.rulesEn, contains('No closing fence.'));
    });

    test('empty optional fields become null; slug derived from name', () {
      final game = CatalogGame.fromJson(
        gameJson(
          nome: 'Ticket to Ride!',
          slug: null,
          ano: null,
          pais: '',
          capa: '',
          idioma: '',
          verificacao: '',
          rulesEn: 'Body only.',
          rulesPt: '',
        ),
      );

      expect(game.slug, 'ticket-to-ride');
      expect(game.year, isNull);
      expect(game.country, isNull);
      expect(game.coverUrl, isNull);
      expect(game.originalLanguage, isNull);
      expect(game.verification, isNull);
      expect(game.bggId, isNull);
    });

    test('accepts numeric-string year and verification from frontmatter', () {
      final game = CatalogGame.fromJson(gameJson(ano: '2004', verificacao: ''));

      expect(game.year, 2004);
      expect(game.verification, 'verified'); // from frontmatter
    });
  });

  group('player count parsing', () {
    test('range, open-ended, single and tolerant labels', () {
      var game = gameWithFrontmatter('player_count: "2-4"');
      expect(game.minPlayers, 2);
      expect(game.maxPlayers, 4);

      game = gameWithFrontmatter('player_count: "2+"');
      expect(game.minPlayers, 2);
      expect(game.maxPlayers, isNull);

      game = gameWithFrontmatter('player_count: "1"');
      expect(game.minPlayers, 1);
      expect(game.maxPlayers, 1);

      game = gameWithFrontmatter('player_count: "2-4 jogadores"');
      expect(game.minPlayers, 2);
      expect(game.maxPlayers, 4);

      game = gameWithFrontmatter('player_count: "até 6"');
      expect(game.minPlayers, isNull);
      expect(game.maxPlayers, 6);
    });

    test('missing/unparseable label yields nulls', () {
      final game = gameWithFrontmatter('player_count: "varies"');
      expect(game.minPlayers, isNull);
      expect(game.maxPlayers, isNull);
      expect(const CatalogGame(name: 'X', slug: 'x').minPlayers, isNull);
    });
  });

  group('play time parsing', () {
    test('minutes, ranges (rounded average) and hours', () {
      expect(gameWithFrontmatter('play_time: "20-30 min"').playTimeMinutes, 25);
      expect(gameWithFrontmatter('play_time: "45 min"').playTimeMinutes, 45);
      expect(gameWithFrontmatter('play_time: "1-2 h"').playTimeMinutes, 90);
      expect(gameWithFrontmatter('play_time: "1h30"').playTimeMinutes, 90);
      expect(
        gameWithFrontmatter('play_time: "30-45 minutos"').playTimeMinutes,
        38, // 37.5 rounds to 38
      );
      expect(gameWithFrontmatter('play_time: "90"').playTimeMinutes, 90);
    });

    test('missing/unparseable label yields null', () {
      expect(
        gameWithFrontmatter('play_time: "varies"').playTimeMinutes,
        isNull,
      );
      expect(const CatalogGame(name: 'X', slug: 'x').playTimeMinutes, isNull);
    });
  });

  group('localized description/rules', () {
    test('pt variants pick ptbr; en/es/others pick en', () {
      final game = CatalogGame.fromJson(gameJson());

      expect(game.localizedDescription('pt'), 'PT desc');
      expect(game.localizedDescription('pt-BR'), 'PT desc');
      expect(game.localizedDescription('en'), 'EN desc');
      expect(game.localizedDescription('es'), 'EN desc');
      expect(game.localizedDescription('fr'), 'EN desc');
      expect(game.localizedRules('pt'), contains('Preparação'));
      expect(game.localizedRules('es'), contains('Setup'));
    });

    test('falls back to the other language when empty', () {
      final game = CatalogGame.fromJson(
        gameJson(
          descricao: const {'en': '', 'ptbr': 'Só PT'},
          rulesEn: '',
          rulesPt: '---\nplayer_count: "2"\n---\n\nSó regras PT.',
        ),
      );

      expect(game.localizedDescription('en'), 'Só PT');
      expect(game.localizedDescription('es'), 'Só PT');
      expect(game.localizedRules('en'), 'Só regras PT.');
    });
  });

  group('normalizeForSearch', () {
    test('removes diacritics, case and punctuation', () {
      expect(normalizeForSearch('Edição: Ação!'), 'edicao acao');
      expect(normalizeForSearch('CATAN'), 'catan');
      expect(normalizeForSearch('10-days-in-europe'), '10 days in europe');
      expect(normalizeForSearch('Niño Ümlaut Çedilla'), 'nino umlaut cedilla');
      expect(normalizeForSearch('  espaços   duplos '), 'espacos duplos');
      // Decomposed accent (e + combining acute) also normalizes.
      expect(normalizeForSearch('cafe\u0301'), 'cafe');
    });
  });

  group('CatalogService', () {
    String catalogJson() => jsonEncode([
      gameJson(nome: 'Zombicide', slug: 'zombicide'),
      gameJson(nome: 'Edição Especial', slug: 'edicao-especial'),
      gameJson(nome: 'Catan', slug: 'catan'),
      gameJson(nome: 'Catan Junior', slug: 'catan-junior'),
      gameJson(nome: 'The Settlers of Catan', slug: 'settlers-of-catan'),
      gameJson(nome: 'Recatanado', slug: 'recatanado'),
    ]);

    test('load parses, sorts by name and caches the future', () async {
      var calls = 0;
      final service = CatalogService(
        loader: () async {
          calls++;
          return catalogJson();
        },
      );

      expect(service.isLoaded, isFalse);
      expect(service.search('catan'), isEmpty); // not loaded yet
      expect(service.bySlug('catan'), isNull);

      final first = await service.load();
      final second = await service.load();

      expect(calls, 1);
      expect(identical(first, second), isTrue);
      expect(service.isLoaded, isTrue);
      expect(first.map((g) => g.name), [
        'Catan',
        'Catan Junior',
        'Edição Especial',
        'Recatanado',
        'The Settlers of Catan',
        'Zombicide',
      ]);
      expect(service.games.length, 6);
    });

    test(
      'search ranks prefix > word start > substring, ties by name',
      () async {
        final service = CatalogService(loader: () async => catalogJson());
        await service.load();

        expect(service.search('catan').map((g) => g.name), [
          'Catan', // prefix
          'Catan Junior', // prefix
          'The Settlers of Catan', // word start
          'Recatanado', // substring
        ]);
      },
    );

    test('search ignores accents and case, matches slug too', () async {
      final service = CatalogService(loader: () async => catalogJson());
      await service.load();

      expect(service.search('edicao').single.name, 'Edição Especial');
      expect(service.search('EDIÇÃO').single.name, 'Edição Especial');
      expect(service.search('zombicide').single.name, 'Zombicide');
      // Multi-word: all words present, any order.
      expect(service.search('junior catan').single.name, 'Catan Junior');
    });

    test('empty query returns first N by name; limit is honored', () async {
      final service = CatalogService(loader: () async => catalogJson());
      await service.load();

      expect(service.search('', limit: 2).map((g) => g.name), [
        'Catan',
        'Catan Junior',
      ]);
      expect(service.search('   ').length, 6);
      expect(service.search('catan', limit: 1).single.name, 'Catan');
      expect(service.search('catan', limit: 0), isEmpty);
      expect(service.search('inexistente'), isEmpty);
    });

    test('bySlug is exact and case-insensitive', () async {
      final service = CatalogService(loader: () async => catalogJson());
      await service.load();

      expect(service.bySlug('catan-junior')?.name, 'Catan Junior');
      expect(service.bySlug('CATAN')?.name, 'Catan');
      expect(service.bySlug('catan-junior-2'), isNull);
    });

    test(
      'invalid/empty JSON and loader failure resolve to empty catalog',
      () async {
        for (final raw in ['', '   ', 'not json {', '{"a":1}', '[]']) {
          final service = CatalogService(loader: () async => raw);
          expect(await service.load(), isEmpty, reason: 'raw: "$raw"');
          expect(service.isLoaded, isTrue);
          expect(service.search('catan'), isEmpty);
        }

        final failing = CatalogService(
          loader: () async => throw StateError('asset missing'),
        );
        expect(await failing.load(), isEmpty);
      },
    );

    test('skips malformed entries, keeps valid ones', () async {
      final raw = jsonEncode([
        42,
        {'slug': 'sem-nome'},
        gameJson(nome: 'Azul', slug: 'azul'),
      ]);
      final service = CatalogService(loader: () async => raw);

      final games = await service.load();
      expect(games.single.name, 'Azul');
    });

    test('loadFullBaseParts concatenates parts in order', () async {
      final parts = {
        // P1-06: parts must form valid base64 (length % 4 == 0).
        CatalogService.fullPartPath(1): 'aaaa',
        CatalogService.fullPartPath(2): 'bbbb',
        CatalogService.fullPartPath(3): 'cccc',
      };
      final joined = await loadFullBaseParts((path) async {
        final part = parts[path];
        if (part == null) throw StateError('missing $path');
        return part;
      });
      expect(joined, 'aaaabbbbcccc');
    });

    test('loadFullBaseParts rethrows when part01 is missing', () async {
      await expectLater(
        loadFullBaseParts((path) async => throw StateError('missing')),
        throwsStateError,
      );
    });

    test('assetPath points at the bundled catalog', () {
      expect(CatalogService.assetPath, 'assets/database/index.json');
      expect(
        CatalogService.fullPartPath(1),
        'assets/database/games.json.gz.b64.part01',
      );
      expect(
        CatalogService.fullPartPath(12),
        'assets/database/games.json.gz.b64.part12',
      );
    });
  });
}
