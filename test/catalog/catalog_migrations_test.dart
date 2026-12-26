import 'dart:convert';

import 'package:boardpocket/data/catalog/catalog_service.dart';
import 'package:brotli/brotli.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _MemoryStore implements CatalogOverlayStore {
  CatalogOverlay overlay = CatalogOverlay();
  @override
  Future<CatalogOverlay> load() async => overlay.copy();
  @override
  Future<void> save(CatalogOverlay o) async => overlay = o.copy();
}

Map<String, dynamic> _game(String slug, String name) => {
  'nome': name,
  'slug': slug,
  'descricao': {'en': '', 'ptbr': ''},
  'regras_markdown': {'en': '', 'ptbr': ''},
  'link_capa': 'https://example.com/$slug.jpg',
};

void main() {
  group('applyMigrationOps', () {
    test('upsert/delete/rename stage into overlay', () {
      final overlay = CatalogOverlay();
      final renames = applyMigrationOps(overlay, {
        'version': 1,
        'schema': 1,
        'ops': [
          {'op': 'upsert', 'game': _game('flip-7', 'Flip 7')},
          {'op': 'delete', 'slug': 'old-game', 'reason': 'dup'},
          {'op': 'rename', 'from': 'catan-old', 'to': 'catan'},
        ],
      }, expectedVersion: 1);
      expect(overlay.version, 1);
      expect(overlay.upserts.keys, ['flip-7']);
      expect(overlay.deletes, containsAll(['old-game', 'catan-old']));
      expect(renames, {'catan-old': 'catan'});
    });

    test('invalid game aborts (bad slug / http cover)', () {
      expect(
        () => applyMigrationOps(CatalogOverlay(), {
          'version': 1,
          'ops': [
            {
              'op': 'upsert',
              'game': {..._game('Bad Slug', 'X')},
            },
          ],
        }, expectedVersion: 1),
        throwsFormatException,
      );
      expect(
        () => applyMigrationOps(CatalogOverlay(), {
          'version': 1,
          'ops': [
            {
              'op': 'upsert',
              'game': {..._game('ok', 'X'), 'link_capa': 'http://x/y.jpg'},
            },
          ],
        }, expectedVersion: 1),
        throwsFormatException,
      );
    });

    test('wrong version / newer schema rejected', () {
      expect(
        () => applyMigrationOps(CatalogOverlay(), {
          'version': 2,
          'ops': [],
        }, expectedVersion: 1),
        throwsFormatException,
      );
      expect(
        () => applyMigrationOps(CatalogOverlay(), {
          'version': 1,
          'schema': 99,
          'ops': [],
        }, expectedVersion: 1),
        throwsFormatException,
      );
    });
  });

  test('mergeOverlay deletes, renames seed and upserts', () {
    final seed = [
      CatalogGame.fromJson(_game('catan-old', 'Catan')),
      CatalogGame.fromJson(_game('gone', 'Gone')),
      CatalogGame.fromJson(_game('azul', 'Azul')),
    ];
    final overlay = CatalogOverlay(version: 1);
    applyMigrationOps(overlay, {
      'version': 1,
      'ops': [
        {'op': 'delete', 'slug': 'gone'},
        {'op': 'rename', 'from': 'catan-old', 'to': 'catan'},
        {'op': 'upsert', 'game': _game('flip-7', 'Flip 7')},
      ],
    }, expectedVersion: 1);
    final merged = mergeOverlay(seed, overlay);
    expect(merged.map((g) => g.slug), ['azul', 'catan', 'flip-7']);
  });

  group('CatalogUpdateService (manual only)', () {
    late _MemoryStore store;
    late List<int> migrationBytes;
    late Map<String, dynamic> manifest;

    setUp(() {
      store = _MemoryStore();
      migrationBytes = brotli.encode(
        utf8.encode(
          jsonEncode({
            'version': 1,
            'name': 'add-flip7',
            'schema': 1,
            'ops': [
              {'op': 'upsert', 'game': _game('flip-7', 'Flip 7')},
            ],
          }),
        ),
      );
      manifest = {
        'catalog_version': 1,
        'schema': 1,
        'migrations': [
          {
            'version': 1,
            'file': 'migrations/0001.json.br',
            'bytes': migrationBytes.length,
            'sha256': sha256Hex(migrationBytes),
            'games_added': 1,
            'games_updated': 0,
            'games_deleted': 0,
          },
        ],
      };
    });

    CatalogUpdateService service({bool corrupt = false}) {
      return CatalogUpdateService(
        store: store,
        appVersion: '0.6.0',
        client: MockClient((request) async {
          if (request.url.path.endsWith('manifest.json')) {
            return http.Response(jsonEncode(manifest), 200);
          }
          final bytes = List<int>.of(migrationBytes);
          if (corrupt) bytes[0] ^= 0xff;
          return http.Response.bytes(bytes, 200);
        }),
      );
    }

    test('check reads manifest only and plans counts', () async {
      final plan = await service().checkForUpdate();
      expect(plan.fromVersion, 0);
      expect(plan.toVersion, 1);
      expect(plan.added, 1);
      expect(plan.downloadBytes, migrationBytes.length);
      expect(store.overlay.version, 0); // nothing applied by checking
    });

    test('apply verifies hash and persists once', () async {
      final s = service();
      final plan = await s.checkForUpdate();
      final overlay = await s.applyUpdate(plan);
      expect(overlay.version, 1);
      expect(store.overlay.upserts.keys, ['flip-7']);
      final again = await s.checkForUpdate();
      expect(again.isUpToDate, isTrue);
    });

    test('corrupt download leaves previous version intact', () async {
      final plan = await service().checkForUpdate();
      await expectLater(
        service(corrupt: true).applyUpdate(plan),
        throwsA(isA<CatalogUpdateException>()),
      );
      expect(store.overlay.version, 0);
      expect(store.overlay.upserts, isEmpty);
    });

    test('manifest rejects files outside migrations/', () {
      expect(
        () => CatalogManifest.parse({
          'catalog_version': 1,
          'migrations': [
            {'version': 1, 'file': '../evil.json.br'},
          ],
        }),
        throwsFormatException,
      );
    });
  });
}
