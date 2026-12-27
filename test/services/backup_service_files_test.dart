import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:share_plus/share_plus.dart';
import 'package:share_plus_platform_interface/share_plus_platform_interface.dart'
    show SharePlatform;

import 'package:boardpocket/data/services/backup_service.dart';

import '../helpers/mock_database_interface.dart';

class _FakeSharePlatform extends SharePlatform {
  ShareParams? params;

  @override
  Future<ShareResult> share(ShareParams params) async {
    this.params = params;
    return const ShareResult('ok', ShareResultStatus.success);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late MockDatabaseInterface mockDb;
  late BackupService service;
  final fakeShare = _FakeSharePlatform();

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('boardpocket_backup_');
    mockDb = MockDatabaseInterface();
    service = BackupService(db: mockDb);
    SharePlatform.instance = fakeShare;
    fakeShare.params = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => tempDir.path,
        );
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          null,
        );
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('exportToFile writes a timestamped JSON backup to documents', () async {
    await mockDb.insertGame({'id': '1', 'title': 'Catan'});

    await service.exportToFile();

    final files = tempDir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.contains('boardpocket_backup_'))
        .toList();
    expect(files, hasLength(1));
    final decoded =
        jsonDecode(await files.single.readAsString()) as Map<String, dynamic>;
    expect((decoded['games'] as List).single['title'], 'Catan');
  });

  test('exportToJson clears missing relative avatar files', () async {
    await mockDb.insertPlayer({
      'id': 'p1',
      'name': 'Ana',
      'avatar': 'avatars/missing.jpg',
    });
    final decoded =
        jsonDecode(await service.exportToJson()) as Map<String, dynamic>;
    expect((decoded['players'] as List).single['avatar'], isNull);
  });

  test('shareBackup writes the JSON file and shares it', () async {
    await mockDb.insertGame({'id': '1', 'title': 'Takenoko'});

    await service.shareBackup();

    final shared = File('${tempDir.path}/boardpocket_backup.json');
    expect(await shared.exists(), isTrue);
    final decoded =
        jsonDecode(await shared.readAsString()) as Map<String, dynamic>;
    expect((decoded['games'] as List).single['title'], 'Takenoko');
    expect(fakeShare.params?.subject, 'BoardPocket Backup');
    expect(fakeShare.params?.files?.single.path, shared.path);
  });

  test('shareDatabase shares the database file path', () async {
    await service.shareDatabase();

    expect(fakeShare.params?.subject, 'BoardPocket Database Backup');
    expect(fakeShare.params?.files?.single.path, '/mock/path');
  });

  test(
    'importFromFile reports failed when the picker is unavailable',
    () async {
      // No file_picker platform handler is registered in tests, so picking
      // throws and the service must report failure instead of crashing.
      expect(await service.importFromFile(), BackupImportResult.failed);
    },
  );
}
