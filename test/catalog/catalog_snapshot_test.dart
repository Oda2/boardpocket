import 'dart:convert';
import 'dart:io';

import 'package:boardpocket/data/catalog/catalog_service.dart';
import 'package:boardpocket/data/services/onboarding_service.dart';
import 'package:brotli/brotli.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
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

  group('snapshot store and stream edge cases', () {
    test('CatalogSnapshotMeta json round trip and tolerance', () {
      final meta = CatalogSnapshotMeta(
        version: 3,
        games: 42,
        bytes: 1234,
        downloadedAt: DateTime.utc(2026, 1, 2, 3, 4),
      );
      final restored = CatalogSnapshotMeta.fromJson(meta.toJson())!;
      expect(restored.version, 3);
      expect(restored.games, 42);
      expect(restored.bytes, 1234);
      expect(restored.downloadedAt, DateTime.utc(2026, 1, 2, 3, 4));
      final defaults = CatalogSnapshotMeta.fromJson({'version': 1})!;
      expect(defaults.games, 0);
      expect(defaults.bytes, 0);
      expect(defaults.downloadedAt, isNull);
      expect(CatalogSnapshotMeta.fromJson({}), isNull);
    });

    test(
      'FileCatalogSnapshotStore saves, reads, rejects and deletes',
      () async {
        SharedPreferences.setMockInitialValues({});
        final dir = await Directory.systemTemp.createTemp('bp_snapshot_');
        try {
          final store = FileCatalogSnapshotStore(
            documentsDir: () async => dir.path,
          );
          expect(await store.meta(), isNull);
          expect(await store.readFullBase(), isNull);
          expect(await store.readIndex(), isNull);
          final meta = CatalogSnapshotMeta(
            version: 2,
            games: 2,
            bytes: 4,
            downloadedAt: DateTime.utc(2026),
          );
          await store.save(fullBase: [1, 2], index: [3, 4], meta: meta);
          expect((await store.meta())!.version, 2);
          expect(await store.readFullBase(), [1, 2]);
          expect(await store.readIndex(), [3, 4]);

          // Corrupt prefs JSON is ignored.
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('catalog_snapshot_meta_v1', 'not-json');
          expect(await store.meta(), isNull);

          // Valid JSON without a version is ignored.
          await prefs.setString('catalog_snapshot_meta_v1', '{"games":2}');
          expect(await store.meta(), isNull);

          // Meta present but files gone is not a base.
          await prefs.setString(
            'catalog_snapshot_meta_v1',
            jsonEncode(meta.toJson()),
          );
          await File(p.join(dir.path, 'catalog', 'games.json.br')).delete();
          expect(await store.meta(), isNull);

          await store.save(fullBase: [1], index: [2], meta: meta);
          await store.delete();
          expect(await store.meta(), isNull);
          expect(await store.readFullBase(), isNull);
          expect(await store.readIndex(), isNull);
        } finally {
          if (await dir.exists()) await dir.delete(recursive: true);
        }
      },
    );

    test('download reports HTTP errors and stream failures', () async {
      final manifest = _manifest();
      final badFile = MockClient((request) async {
        if (request.url.path.endsWith('manifest.json')) {
          return http.Response(jsonEncode(manifest), 200);
        }
        return http.Response('missing', 404);
      });
      await expectLater(
        CatalogBaseDownloadService(
          client: badFile,
          store: _MemorySnapshotStore(),
          overlayStore: _MemoryOverlayStore(),
          baseUrl: 'https://example.com/catalog/',
          fallbackBaseUrls: const [],
        ).download(),
        throwsA(
          isA<CatalogUpdateException>().having(
            (e) => e.message,
            'message',
            contains('HTTP 404'),
          ),
        ),
      );

      final failingStream = _StreamClient(
        manifest: manifest,
        streamFactory: (_) => Stream.error(StateError('broken stream')),
      );
      await expectLater(
        CatalogBaseDownloadService(
          client: failingStream,
          store: _MemorySnapshotStore(),
          overlayStore: _MemoryOverlayStore(),
          baseUrl: 'https://example.com/catalog/',
          fallbackBaseUrls: const [],
        ).download(),
        throwsA(isA<StateError>()),
      );

      final checkFails = MockClient((_) async => http.Response('nope', 500));
      await expectLater(
        CatalogBaseDownloadService(
          client: checkFails,
          store: _MemorySnapshotStore(),
          overlayStore: _MemoryOverlayStore(),
          baseUrl: 'https://example.com/catalog/',
          fallbackBaseUrls: const [],
        ).checkSnapshot(),
        throwsA(isA<CatalogUpdateException>()),
      );
    });

    test('download cancels while streaming or on completion', () async {
      final manifest = _manifest();
      final cancel = CatalogDownloadCancel();
      final cancelClient = _StreamClient(
        manifest: manifest,
        streamFactory: (_) => Stream.fromIterable([
          [1, 2],
          [3, 4],
        ]),
      );
      await expectLater(
        CatalogBaseDownloadService(
          client: cancelClient,
          store: _MemorySnapshotStore(),
          overlayStore: _MemoryOverlayStore(),
          baseUrl: 'https://example.com/catalog/',
          fallbackBaseUrls: const [],
        ).download(cancel: cancel, onProgress: (_, _) => cancel.cancel()),
        throwsA(isA<CatalogDownloadCancelled>()),
      );

      final lateCancel = CatalogDownloadCancel();
      final lateClient = _StreamClient(
        manifest: manifest,
        streamFactory: (_) => Stream.fromIterable([
          [1, 2],
        ]),
      );
      await expectLater(
        CatalogBaseDownloadService(
          client: lateClient,
          store: _MemorySnapshotStore(),
          overlayStore: _MemoryOverlayStore(),
          baseUrl: 'https://example.com/catalog/',
          fallbackBaseUrls: const [],
        ).download(
          cancel: lateCancel,
          onProgress: (_, _) => lateCancel.cancel(),
        ),
        throwsA(isA<CatalogDownloadCancelled>()),
      );
    });
  });
}

class _StreamClient extends http.BaseClient {
  final Map<String, dynamic> manifest;
  final Stream<List<int>> Function(http.BaseRequest request) streamFactory;

  _StreamClient({required this.manifest, required this.streamFactory});

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request.url.path.endsWith('manifest.json')) {
      final body = utf8.encode(jsonEncode(manifest));
      return http.StreamedResponse(
        Stream.value(body),
        200,
        contentLength: body.length,
        request: request,
      );
    }
    return http.StreamedResponse(
      streamFactory(request),
      200,
      contentLength: 4,
      request: request,
    );
  }
}
