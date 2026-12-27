import 'dart:convert';
import 'dart:io';

import 'package:boardpocket/data/catalog/catalog_service.dart';
import 'package:boardpocket/data/database/database_interface.dart';
import 'package:boardpocket/data/models/score_rule.dart';
import 'package:boardpocket/data/services/backup_service.dart';
import 'package:boardpocket/data/services/card_recognition.dart';
import 'package:boardpocket/data/services/cover_storage_service.dart';
import 'package:boardpocket/data/services/score_rules.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

RecognizedTextBlock _block(
  String text,
  double l,
  double t,
  double r,
  double b,
) => RecognizedTextBlock(text, left: l, top: t, right: r, bottom: b);

class _MemorySnapshotStore implements CatalogSnapshotStore {
  CatalogSnapshotMeta? storedMeta;
  @override
  Future<CatalogSnapshotMeta?> meta() async => storedMeta;
  @override
  Future<List<int>?> readFullBase() async => null;
  @override
  Future<List<int>?> readIndex() async => null;
  @override
  Future<void> save({
    required List<int> fullBase,
    required List<int> index,
    required CatalogSnapshotMeta meta,
  }) async => storedMeta = meta;
  @override
  Future<void> delete() async => storedMeta = null;
}

class _MemoryOverlayStore implements CatalogOverlayStore {
  CatalogOverlay overlay = CatalogOverlay(version: 0);
  @override
  Future<CatalogOverlay> load() async => overlay;
  @override
  Future<void> save(CatalogOverlay value) async => overlay = value;
}

Map<String, dynamic> _manifest(List<int> full, List<int> index) => {
  'catalog_version': 2,
  'schema': 1,
  'migrations': [],
  'snapshot': {
    'version': 2,
    'games': 2,
    'full_base': {
      'file': 'snapshot/games.json.br',
      'bytes': full.length,
      'sha256': sha256Hex(full),
    },
    'index': {
      'file': 'snapshot/index.json.br',
      'bytes': index.length,
      'sha256': sha256Hex(index),
    },
  },
};

void main() {
  group('OCR corner duplicates', () {
    test('opposite corner indices of one card count once', () {
      final result = CardRecognitionParser.parseBlocks([
        _block('7', 10, 10, 40, 50), // top-left corner
        _block('SEVEN', 60, 90, 160, 130),
        _block('7', 180, 220, 210, 260), // bottom-right corner
      ]);
      expect(result.cards.map((c) => c.value), [7]);
      expect(result.score!.bust, isFalse);
    });

    test('two same cards side by side still bust', () {
      final result = CardRecognitionParser.parseBlocks([
        _block('7', 10, 10, 40, 50),
        _block('7', 200, 12, 230, 52),
      ]);
      expect(result.cards, hasLength(2));
      expect(result.score!.bust, isTrue);
    });

    test('without() removes a misread card', () {
      final result = CardRecognitionParser.parse(['3', '3', '5']);
      expect(result.score!.bust, isTrue);
      expect(result.without(1).score!.points, 8);
    });
  });

  group('generic card sum vs Flip 7', () {
    test('simple sum has no bust and no bonus', () {
      expect(ScoreRules.simpleCardSum('3, 3, 5'), 11);
      expect(ScoreRules.simpleCardSum('0,1,2,3,4,5,6'), 21);
      expect(ScoreRules.simpleCardSum('3, 5, x2, +4'), 20);
      final result = CardRecognitionParser.parse(['3', '3']);
      expect(result.simplePoints, 6);
      expect(result.score!.points, 0); // Flip 7 bust stays Flip 7
    });
  });

  group('scoreCards validation', () {
    test('accepts extended operators and rejects absurd values/duplicates', () {
      expect(ScoreRules.scoreCards('3, +999'), isNull);
      expect(ScoreRules.scoreCards('3, +15')!.points, 18);
      expect(ScoreRules.scoreCards('3, +3')!.points, 6);
      expect(ScoreRules.scoreCards('101'), isNull);
      expect(ScoreRules.scoreCards('3, x2, x2'), isNull);
      expect(ScoreRules.scoreCards('3, +10, x2')!.points, 16);
    });
  });

  group('fallback preset', () {
    test('Catan expansions do not inherit the base preset', () {
      expect(
        ScoreRules.fallbackPresetFor(title: 'Catan')!.rule,
        ScoreRule.catan,
      );
      expect(ScoreRules.fallbackPresetFor(title: 'Catan: Seafarers'), isNull);
      expect(ScoreRules.fallbackPresetFor(slug: 'catan-seafarers'), isNull);
    });
  });

  group('snapshot mirror + progress', () {
    test('checkSnapshot falls back to the mirror', () async {
      final full = utf8.encode('full');
      final index = utf8.encode('idx');
      final client = MockClient((request) async {
        if (request.url.host == 'raw.example') {
          return http.Response('blocked', 403);
        }
        return http.Response(jsonEncode(_manifest(full, index)), 200);
      });
      final service = CatalogBaseDownloadService(
        client: client,
        store: _MemorySnapshotStore(),
        overlayStore: _MemoryOverlayStore(),
        baseUrl: 'https://raw.example/catalog/',
        fallbackBaseUrls: const ['https://cdn.example/catalog/'],
      );
      expect((await service.checkSnapshot())!.version, 2);
    });

    test('progress never exceeds the declared total', () async {
      final full = List<int>.filled(100, 1);
      final index = List<int>.filled(50, 2);
      final manifest = _manifest(full, index);
      // Declared total smaller than the real stream (drift/mirror).
      ((manifest['snapshot'] as Map)['full_base'] as Map)['bytes'] = 10;
      final client = MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('manifest.json')) {
          return http.Response(jsonEncode(manifest), 200);
        }
        if (path.endsWith('games.json.br')) {
          return http.Response.bytes(full, 200);
        }
        return http.Response.bytes(index, 200);
      });
      final seen = <(int, int)>[];
      final service = CatalogBaseDownloadService(
        client: client,
        store: _MemorySnapshotStore(),
        overlayStore: _MemoryOverlayStore(),
        baseUrl: 'https://example.com/catalog/',
        fallbackBaseUrls: const [],
      );
      // Size mismatch aborts, but progress must stay clamped.
      await expectLater(
        service.download(onProgress: (r, t) => seen.add((r, t))),
        throwsA(isA<CatalogUpdateException>()),
      );
      expect(seen, isNotEmpty);
      for (final (received, total) in seen) {
        expect(received, lessThanOrEqualTo(total));
      }
    });
  });

  group('avatar backup round-trip', () {
    test('local avatar embeds as data URI and restores to a file', () async {
      final docs = await Directory.systemTemp.createTemp('avatar_backup');
      addTearDown(() => docs.delete(recursive: true));
      final storage = CoverStorageService(documentsDir: () async => docs.path);
      final stored = await storage.persistAvatarBytes([1, 2, 3, 4]);
      expect(stored, startsWith('avatars/'));

      Map<String, dynamic>? imported;
      final db = _FakeDb(
        exportData: {
          'version': 1,
          'players': [
            {'id': 'p1', 'name': 'Ana', 'avatar': stored},
            {'id': 'p2', 'name': 'Bob', 'avatar': 'avatars/missing.png'},
          ],
        },
        onImport: (data) => imported = data,
      );
      final service = BackupService(db: db, avatars: storage);
      final json = await service.exportToJson();
      final decoded = jsonDecode(json) as Map<String, dynamic>;
      final players = decoded['players'] as List;
      expect((players[0] as Map)['avatar'], startsWith('data:image/png'));
      expect((players[1] as Map)['avatar'], isNull);

      await service.importFromJson(json);
      final restored = (imported!['players'] as List)[0] as Map;
      expect(restored['avatar'], startsWith('avatars/'));
      expect(await storage.readRelativeAvatar(restored['avatar'] as String), [
        1,
        2,
        3,
        4,
      ]);
    });
  });
}

class _FakeDb implements DatabaseInterface {
  _FakeDb({required this.exportData, required this.onImport});
  final Map<String, dynamic> exportData;
  final void Function(Map<String, dynamic>) onImport;

  @override
  Future<Map<String, dynamic>> exportAllData() async =>
      jsonDecode(jsonEncode(exportData)) as Map<String, dynamic>;
  @override
  Future<void> importAllData(Map<String, dynamic> data) async => onImport(data);
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}
