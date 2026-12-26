import 'dart:convert';

import 'package:boardpocket/data/catalog/catalog_service.dart';
import 'package:boardpocket/data/services/onboarding_service.dart';
import 'package:brotli/brotli.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _indexJson = '''
[
  {"nome":"Catan","slug":"catan","capa":"https://example.com/c.jpg",
   "jogadores":"3-4","tempo":"60 min","ano":1995},
  {"nome":"Dixit","slug":"dixit","jogadores":"3-6","tempo":"30 min"}
]
''';

const _fullJson = '''
[
  {"nome":"Catan","slug":"catan",
   "descricao":{"en":"Trade.","ptbr":"Negocie."},
   "regras_markdown":{"en":"## Setup","ptbr":"## Preparação"},
   "link_capa":"https://example.com/c.jpg"},
  {"nome":"Dixit","slug":"dixit",
   "descricao":{"en":"Dream.","ptbr":"Sonhe."},
   "regras_markdown":{"en":"## Rules","ptbr":"## Regras"}}
]
''';

List<int> _br(String raw) => brotli.encode(utf8.encode(raw));

class _MemorySnapshotStore implements CatalogSnapshotStore {
  List<int>? fullBase;
  List<int>? index;
  CatalogSnapshotMeta? storedMeta;

  @override
  Future<CatalogSnapshotMeta?> meta() async => storedMeta;
  @override
  Future<List<int>?> readFullBase() async => fullBase;
  @override
  Future<List<int>?> readIndex() async => index;
  @override
  Future<void> save({
    required List<int> fullBase,
    required List<int> index,
    required CatalogSnapshotMeta meta,
  }) async {
    this.fullBase = fullBase;
    this.index = index;
    storedMeta = meta;
  }

  @override
  Future<void> delete() async {
    fullBase = null;
    index = null;
    storedMeta = null;
  }
}

class _MemoryOverlayStore implements CatalogOverlayStore {
  CatalogOverlay overlay = CatalogOverlay();
  @override
  Future<CatalogOverlay> load() async => overlay.copy();
  @override
  Future<void> save(CatalogOverlay o) async => overlay = o.copy();
}

Map<String, dynamic> _manifest({
  int snapshotVersion = 2,
  int catalogVersion = 2,
  bool withSnapshot = true,
  String? fullSha,
}) {
  final full = _br(_fullJson);
  final index = _br(_indexJson);
  return {
    'catalog_version': catalogVersion,
    'schema': 1,
    'migrations': <dynamic>[],
    'snapshot': withSnapshot
        ? {
            'version': snapshotVersion,
            'games': 2,
            'full_base': {
              'file': 'snapshot/games.json.br',
              'bytes': full.length,
              'sha256': fullSha ?? sha256Hex(full),
            },
            'index': {
              'file': 'snapshot/index.json.br',
              'bytes': index.length,
              'sha256': sha256Hex(index),
            },
          }
        : null,
  };
}

http.Client _client(
  Map<String, dynamic> manifest, {
  void Function(String path)? onRequest,
}) {
  return MockClient((request) async {
    onRequest?.call(request.url.path);
    if (request.url.path.endsWith('manifest.json')) {
      return http.Response(jsonEncode(manifest), 200);
    }
    if (request.url.path.endsWith('snapshot/games.json.br')) {
      return http.Response.bytes(_br(_fullJson), 200);
    }
    if (request.url.path.endsWith('snapshot/index.json.br')) {
      return http.Response.bytes(_br(_indexJson), 200);
    }
    return http.Response('not found', 404);
  });
}

CatalogBaseDownloadService _service(
  http.Client client,
  _MemorySnapshotStore store,
  _MemoryOverlayStore overlay,
) => CatalogBaseDownloadService(
  client: client,
  store: store,
  overlayStore: overlay,
  baseUrl: 'https://example.com/catalog/',
);

void main() {
  group('manifest snapshot', () {
    test('parses snapshot entry with declared size', () {
      final manifest = CatalogManifest.parse(_manifest());
      expect(manifest.snapshot!.version, 2);
      expect(manifest.snapshot!.games, 2);
      expect(manifest.snapshot!.totalBytes, greaterThan(0));
    });

    test('null snapshot stays null; foreign file is rejected', () {
      expect(
        CatalogManifest.parse(_manifest(withSnapshot: false)).snapshot,
        isNull,
      );
      final bad = _manifest();
      ((bad['snapshot'] as Map)['full_base'] as Map)['file'] = '../evil.br';
      expect(() => CatalogManifest.parse(bad), throwsFormatException);
    });
  });

  group('states without / with base', () {
    test('no base: search works from index, fullGame has no rules', () async {
      final service = CatalogService(
        loader: () async => _indexJson,
        snapshotStore: _MemorySnapshotStore(),
        overlayStore: _MemoryOverlayStore(),
      );
      await service.load();
      expect(service.search('cat').single.slug, 'catan');
      expect(await service.hasFullBase(), isFalse);
      final catan = await service.fullGame('catan');
      expect(catan!.rulesPt, isEmpty);
      expect(catalogBaseState(null), CatalogBaseState.notDownloaded);
    });

    test('with base: fullGame serves rules, state ready/outdated', () async {
      final store = _MemorySnapshotStore();
      await store.save(
        fullBase: _br(_fullJson),
        index: _br(_indexJson),
        meta: const CatalogSnapshotMeta(version: 2, games: 2, bytes: 10),
      );
      final service = CatalogService(
        loader: () async => '[]',
        snapshotStore: store,
        overlayStore: _MemoryOverlayStore(),
      );
      // Snapshot index wins over the (here empty) bundled index.
      final games = await service.load();
      expect(games, hasLength(2));
      expect(await service.hasFullBase(), isTrue);
      expect(
        (await service.fullGame('catan'))!.rulesPt,
        contains('Preparação'),
      );
      expect(service.catalogVersion, 2);
      expect(
        catalogBaseState(store.storedMeta, manifestCatalogVersion: 2),
        CatalogBaseState.ready,
      );
      expect(
        catalogBaseState(store.storedMeta, manifestCatalogVersion: 5),
        CatalogBaseState.outdated,
      );
    });
  });

  group('download', () {
    test(
      'downloads, verifies, promotes; overlay >= snapshot discarded',
      () async {
        final store = _MemorySnapshotStore();
        final overlay = _MemoryOverlayStore()
          ..overlay = CatalogOverlay(
            version: 1,
            upserts: {
              'old': {'nome': 'Old', 'slug': 'old'},
            },
          );
        var progressTotal = 0;
        final result = await _service(
          _client(_manifest()),
          store,
          overlay,
        ).download(onProgress: (received, total) => progressTotal = total);
        expect(result.meta.version, 2);
        expect(result.catalogVersion, 2);
        expect(progressTotal, result.meta.bytes);
        expect(store.storedMeta, isNotNull);
        expect(overlay.overlay.version, 2);
        expect(overlay.overlay.upserts, isEmpty);
      },
    );

    test('overlay ahead of snapshot is preserved (never regresses)', () async {
      final store = _MemorySnapshotStore();
      final overlay = _MemoryOverlayStore()
        ..overlay = CatalogOverlay(
          version: 7,
          upserts: {
            'newer': {'nome': 'Newer', 'slug': 'newer'},
          },
        );
      final result = await _service(
        _client(_manifest()),
        store,
        overlay,
      ).download();
      expect(result.meta.version, 2);
      expect(result.catalogVersion, 7);
      expect(overlay.overlay.upserts.keys, ['newer']);
    });

    test('hash mismatch changes nothing', () async {
      final store = _MemorySnapshotStore();
      final overlay = _MemoryOverlayStore();
      await expectLater(
        _service(
          _client(_manifest(fullSha: '0' * 64)),
          store,
          overlay,
        ).download(),
        throwsA(isA<CatalogUpdateException>()),
      );
      expect(store.storedMeta, isNull);
      expect(overlay.overlay.version, 0);
    });

    test('cancel changes nothing', () async {
      final store = _MemorySnapshotStore();
      final cancel = CatalogDownloadCancel()..cancel();
      await expectLater(
        _service(
          _client(_manifest()),
          store,
          _MemoryOverlayStore(),
        ).download(cancel: cancel),
        throwsA(isA<CatalogDownloadCancelled>()),
      );
      expect(store.storedMeta, isNull);
    });

    test('no snapshot published is an honest error', () async {
      await expectLater(
        _service(
          _client(_manifest(withSnapshot: false)),
          _MemorySnapshotStore(),
          _MemoryOverlayStore(),
        ).download(),
        throwsA(
          isA<CatalogUpdateException>().having(
            (e) => e.message,
            'message',
            contains('no snapshot'),
          ),
        ),
      );
    });

    test('older snapshot than downloaded base is refused', () async {
      final store = _MemorySnapshotStore()
        ..storedMeta = const CatalogSnapshotMeta(
          version: 9,
          games: 2,
          bytes: 10,
        );
      await expectLater(
        _service(_client(_manifest()), store, _MemoryOverlayStore()).download(),
        throwsA(isA<CatalogUpdateException>()),
      );
      expect(store.storedMeta!.version, 9);
    });

    test('checkSnapshot only fetches the manifest', () async {
      final paths = <String>[];
      final snapshot = await _service(
        _client(_manifest(), onRequest: paths.add),
        _MemorySnapshotStore(),
        _MemoryOverlayStore(),
      ).checkSnapshot();
      expect(snapshot!.version, 2);
      expect(paths, hasLength(1));
      expect(paths.single, endsWith('manifest.json'));
    });
  });

  group('onboarding decision', () {
    test('fresh install gets the tutorial', () {
      expect(
        OnboardingService.decide(
          onboardingDone: false,
          noticeDone: false,
          hasExistingData: false,
          hasFullBase: false,
        ),
        OnboardingDecision.tutorial,
      );
    });

    test('existing user without base gets the one-time notice', () {
      expect(
        OnboardingService.decide(
          onboardingDone: false,
          noticeDone: false,
          hasExistingData: true,
          hasFullBase: false,
        ),
        OnboardingDecision.upgradeNotice,
      );
    });

    test('seen flags / downloaded base mean silence', () {
      for (final decision in [
        OnboardingService.decide(
          onboardingDone: true,
          noticeDone: false,
          hasExistingData: false,
          hasFullBase: false,
        ),
        OnboardingService.decide(
          onboardingDone: false,
          noticeDone: true,
          hasExistingData: true,
          hasFullBase: false,
        ),
        OnboardingService.decide(
          onboardingDone: false,
          noticeDone: false,
          hasExistingData: true,
          hasFullBase: true,
        ),
      ]) {
        expect(decision, OnboardingDecision.none);
      }
    });

    test('check reads prefs + collection; marking done silences it', () async {
      SharedPreferences.setMockInitialValues({});
      final service = OnboardingService(snapshotStore: _MemorySnapshotStore());
      expect(
        await service.check(hasCollection: false),
        OnboardingDecision.tutorial,
      );
      expect(
        await service.check(hasCollection: true),
        OnboardingDecision.upgradeNotice,
      );
      await service.markNoticeDone();
      expect(await service.check(hasCollection: true), OnboardingDecision.none);
    });
  });
}
