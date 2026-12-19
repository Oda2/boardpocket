import 'package:flutter_test/flutter_test.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:boardpocket/data/services/store_search.dart';

void main() {
  group('StoreSearch URLs', () {
    test('google appends "board game" to the query', () {
      final uri = StoreSearch.google('Catan');
      expect(uri.host, 'www.google.com');
      expect(uri.path, '/search');
      expect(uri.queryParameters['q'], 'Catan board game');
    });

    test('amazon uses the Brazilian storefront by default', () {
      final uri = StoreSearch.amazon('Catan');
      expect(uri.host, 'www.amazon.com.br');
      expect(uri.path, '/s');
      expect(uri.queryParameters['k'], 'Catan');
    });

    test('amazon can target the US storefront', () {
      expect(StoreSearch.amazon('Catan', brazil: false).host, 'www.amazon.com');
    });

    test('mercado livre searches via path slug', () {
      final uri = StoreSearch.mercadoLivre('Catan');
      expect(uri.host, 'lista.mercadolivre.com.br');
      expect(uri.path, '/catan');
    });

    test('board game geek searches board games specifically', () {
      final uri = StoreSearch.boardGameGeek('Dixit');
      expect(uri.host, 'boardgamegeek.com');
      expect(uri.path, '/geeksearch.php');
      expect(uri.queryParameters['action'], 'search');
      expect(uri.queryParameters['objecttype'], 'boardgame');
      expect(uri.queryParameters['q'], 'Dixit');
    });

    test('every entry trims the title', () {
      for (final entry in StoreSearch.entries) {
        expect(entry.build('  Catan  ').query, isNot(contains('  ')));
      }
    });

    test('titles are slugified for mercado livre', () {
      final uri = StoreSearch.mercadoLivre('Jogo da Vida & Cia');
      expect(uri.path, '/jogo-da-vida-cia');
    });

    test('accented titles survive the round trip', () {
      const title = 'Jogo da Vida — Êxtensão';
      expect(StoreSearch.google(title).queryParameters['q'], contains('Vida'));
      expect(StoreSearch.mercadoLivre(title).path, startsWith('/jogo-da-vida'));
    });
  });

  group('StoreSearch.entries', () {
    test('offers the four storefronts', () {
      expect(
        StoreSearch.entries.map((e) => e.id),
        containsAll(['google', 'amazon', 'mercadolivre', 'bgg', 'bga']),
      );
    });

    test('ids are unique', () {
      final ids = StoreSearch.entries.map((e) => e.id).toSet();
      expect(ids.length, StoreSearch.entries.length);
    });

    test('every entry has a label and an icon', () {
      for (final entry in StoreSearch.entries) {
        expect(entry.label, isNotEmpty, reason: entry.id);
        expect(entry.icon, isNotNull, reason: entry.id);
      }
    });

    test('byId finds each entry and rejects unknown ids', () {
      for (final entry in StoreSearch.entries) {
        expect(StoreSearch.byId(entry.id), same(entry));
      }
      expect(StoreSearch.byId('nope'), isNull);
    });

    test('board game arena searches the game list', () {
      final uri = StoreSearch.boardGameArena('Dixit');
      expect(uri.host, 'boardgamearena.net');
      expect(uri.path, '/game/list');
      expect(uri.queryParameters['search'], 'Dixit');
    });

    test('every entry builds an absolute https url', () {
      for (final entry in StoreSearch.entries) {
        final uri = entry.build('Catan');
        expect(uri.hasScheme, isTrue, reason: entry.id);
        expect(uri.scheme, 'https', reason: entry.id);
        expect(uri.host, isNotEmpty, reason: entry.id);
      }
    });
  });

  group('normalizePurchaseUrl', () {
    test('prepends https to schemeless links', () {
      expect(
        StoreSearch.normalizePurchaseUrl('amazon.com.br/dp/B00')?.toString(),
        'https://amazon.com.br/dp/B00',
      );
    });
    test('keeps valid and rejects junk', () {
      expect(
        StoreSearch.normalizePurchaseUrl('http://loja.com/x')?.scheme,
        'http',
      );
      expect(StoreSearch.normalizePurchaseUrl(''), isNull);
      expect(StoreSearch.normalizePurchaseUrl(null), isNull);
      expect(StoreSearch.normalizePurchaseUrl('not a url'), isNull);
      expect(StoreSearch.normalizePurchaseUrl('javascript:alert(1)'), isNull);
    });
  });

  group('openExternal fallback', () {
    test('falls back to platformDefault when external refused', () async {
      final modes = <LaunchMode>[];
      final ok = await StoreSearch.openExternal(
        Uri.https('example.com'),
        launcher: (uri, mode) async {
          modes.add(mode);
          return mode == LaunchMode.platformDefault;
        },
      );
      expect(ok, isTrue);
      expect(modes, [
        LaunchMode.externalApplication,
        LaunchMode.platformDefault,
      ]);
    });
    test('returns false when every mode fails', () async {
      final ok = await StoreSearch.openExternal(
        Uri.https('example.com'),
        launcher: (uri, mode) async => throw Exception('no browser'),
      );
      expect(ok, isFalse);
    });
  });
}
