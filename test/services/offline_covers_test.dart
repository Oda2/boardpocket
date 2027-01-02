import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/models/wishlist_item.dart';
import 'package:boardpocket/data/services/backup_service.dart';
import 'package:boardpocket/data/services/cover_storage_service.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/wishlist_provider.dart';

import '../helpers/fake_repositories.dart';
import '../helpers/mock_database_interface.dart';

Game _game({String? imagePath}) {
  final now = DateTime(2026);
  return Game(
    id: 'g1',
    title: 'Catan',
    imagePath: imagePath,
    players: '3-4',
    time: '60m',
    category: 'Strategy',
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory docs;

  setUp(() async {
    docs = await Directory.systemTemp.createTemp('offline_covers_');
  });

  tearDown(() async {
    if (await docs.exists()) await docs.delete(recursive: true);
  });

  group('CoverStorageService remote covers', () {
    test('downloads a URL into covers/ with the URL extension', () async {
      final client = MockClient((request) async {
        expect(request.url.toString(), 'https://img.test/catan.png');
        return http.Response.bytes(
          [1, 2, 3, 4],
          200,
          headers: {'content-type': 'image/png'},
        );
      });
      final service = CoverStorageService(
        documentsDir: () async => docs.path,
        httpClient: client,
      );

      final stored = await service.cacheRemoteCover(
        'http://img.test/catan.png',
      );

      expect(stored, startsWith('covers/'));
      expect(stored, endsWith('.png'));
      expect(await File('${docs.path}/$stored').readAsBytes(), [1, 2, 3, 4]);
      expect(await service.readRelativeCover(stored!), [1, 2, 3, 4]);
    });

    test(
      'keeps local/data values and falls back to the URL on errors',
      () async {
        var calls = 0;
        final client = MockClient((request) async {
          calls++;
          if (request.url.path.contains('html')) {
            return http.Response(
              '<html>nope</html>',
              200,
              headers: {'content-type': 'text/html'},
            );
          }
          return http.Response('', 500);
        });
        final service = CoverStorageService(
          documentsDir: () async => docs.path,
          httpClient: client,
        );

        expect(await service.cacheRemoteCover(null), isNull);
        expect(await service.cacheRemoteCover('  '), '  ');
        expect(await service.cacheRemoteCover('covers/a.jpg'), 'covers/a.jpg');
        expect(
          await service.cacheRemoteCover('data:image/png;base64,AA=='),
          'data:image/png;base64,AA==',
        );
        expect(calls, 0);

        expect(
          await service.cacheRemoteCover('http://img.test/html'),
          'https://img.test/html',
        );
        expect(
          await service.cacheRemoteCover('https://img.test/fail.jpg'),
          'https://img.test/fail.jpg',
        );
        expect(calls, 2);
      },
    );

    test(
      'persists bytes with sanitized extension and restores data URIs',
      () async {
        final service = CoverStorageService(
          documentsDir: () async => docs.path,
        );
        final stored = await service.persistCoverBytes([9, 8], ext: 'webp');
        expect(stored, endsWith('.webp'));
        final odd = await service.persistCoverBytes([7], ext: '.exe');
        expect(odd, endsWith('.jpg'));

        final restored = await service.restoreCoverValue(
          'data:image/png;base64,${base64Encode([1, 2, 3])}',
        );
        expect(restored, startsWith('covers/'));
        expect(restored, endsWith('.png'));
        expect(await service.readRelativeCover(restored!), [1, 2, 3]);

        expect(
          await service.restoreCoverValue('covers/keep.png'),
          'covers/keep.png',
        );
        expect(await service.restoreCoverValue('data:image/png'), isNull);
        expect(
          await service.restoreCoverValue('data:image/png;base64,'),
          isNull,
        );
      },
    );
  });

  group('providers cache cover URLs locally', () {
    test(
      'GameProvider addGame/updateGame/addGames localize remote covers',
      () async {
        var calls = 0;
        final client = MockClient((request) async {
          calls++;
          return http.Response.bytes(
            [1, 2, 3],
            200,
            headers: {'content-type': 'image/jpeg'},
          );
        });
        final storage = CoverStorageService(
          documentsDir: () async => docs.path,
          httpClient: client,
        );
        final repo = MockGameRepository();
        final provider = GameProvider(
          repository: repo,
          coverStorageService: storage,
        );

        await provider.addGame(_game(imagePath: 'https://img.test/a.jpg'));
        var stored = (await repo.getAll()).single;
        expect(stored.imagePath, startsWith('covers/'));
        expect(await File('${docs.path}/${stored.imagePath}').exists(), isTrue);

        final second = _game(imagePath: 'https://img.test/b.jpg');
        await provider.updateGame(second);
        stored = (await repo.getById('g1'))!;
        expect(stored.imagePath, startsWith('covers/'));
        expect(calls, 2);

        await provider.addGames([
          _game(imagePath: 'https://img.test/c.jpg').copyWith(id: 'g3'),
          _game(imagePath: 'covers/local.jpg').copyWith(id: 'g4'),
        ]);
        expect((await repo.getById('g3'))!.imagePath, startsWith('covers/'));
        expect((await repo.getById('g4'))!.imagePath, 'covers/local.jpg');
        expect(calls, 3);
      },
    );

    test('failed cover download preserves the original URL', () async {
      final storage = CoverStorageService(
        documentsDir: () async => docs.path,
        httpClient: MockClient((_) async => http.Response('', 404)),
      );
      final repo = MockGameRepository();
      final provider = GameProvider(
        repository: repo,
        coverStorageService: storage,
      );
      await provider.addGame(_game(imagePath: 'https://img.test/miss.jpg'));
      expect(
        (await repo.getAll()).single.imagePath,
        'https://img.test/miss.jpg',
      );
    });

    test(
      'WishlistProvider caches the URL once and reuses it on update',
      () async {
        var calls = 0;
        final storage = CoverStorageService(
          documentsDir: () async => docs.path,
          httpClient: MockClient((_) async {
            calls++;
            return http.Response.bytes(
              [5, 6],
              200,
              headers: {'content-type': 'image/png'},
            );
          }),
        );
        final repo = MockWishlistRepository();
        final provider = WishlistProvider(
          repository: repo,
          coverStorageService: storage,
        );
        final item = WishlistItem(
          id: 'w1',
          title: 'Catan',
          imageUrl: 'https://img.test/wish.png',
          createdAt: DateTime(2026),
        );
        await provider.addItem(item);
        final added = provider.items.single;
        expect(added.imagePath, startsWith('covers/'));
        expect(added.imageUrl, 'https://img.test/wish.png');
        expect(calls, 1);

        await provider.updateItem(added.copyWith(title: 'Catan Updated'));
        expect(provider.items.single.imagePath, added.imagePath);
        expect(calls, 1);

        await provider.updateItem(
          provider.items.single.copyWith(imageUrl: 'https://img.test/new.png'),
        );
        expect(calls, 2);
        expect(provider.items.single.imagePath, startsWith('covers/'));
        expect(provider.items.single.imagePath, isNot(added.imagePath));
      },
    );
  });

  group('BackupService embeds and restores offline covers', () {
    test('round-trips covers across devices as data URIs', () async {
      final relative = await CoverStorageService(
        documentsDir: () async => docs.path,
      ).persistCoverBytes([1, 2, 3], ext: '.png');
      final db1 = MockDatabaseInterface();
      await db1.insertGame({
        'id': 'g1',
        'title': 'Catan',
        'image_path': relative,
      });
      final backup = await BackupService(
        db: db1,
        avatars: CoverStorageService(documentsDir: () async => docs.path),
      ).exportToJson();
      final decoded = jsonDecode(backup) as Map<String, dynamic>;
      final exportedPath =
          ((decoded['games'] as List).single as Map)['image_path'] as String;
      expect(exportedPath, startsWith('data:image/png;base64,'));
      expect(base64Decode(exportedPath.split(',').last), [1, 2, 3]);

      final docs2 = await Directory.systemTemp.createTemp('offline_covers2_');
      addTearDown(() async {
        if (await docs2.exists()) await docs2.delete(recursive: true);
      });
      final db2 = MockDatabaseInterface();
      await BackupService(
        db: db2,
        avatars: CoverStorageService(documentsDir: () async => docs2.path),
      ).importFromJson(backup);
      final restored = (await db2.getAllGames()).single['image_path'] as String;
      expect(restored, startsWith('covers/'));
      expect(restored, endsWith('.png'));
      expect(await File('${docs2.path}/$restored').readAsBytes(), [1, 2, 3]);
    });

    test('clears missing relative cover files on export and import', () async {
      final storage = CoverStorageService(documentsDir: () async => docs.path);
      final db = MockDatabaseInterface();
      await db.insertGame({
        'id': 'g1',
        'title': 'Catan',
        'image_path': 'covers/missing.jpg',
      });
      await db.insertWishlistItem({
        'id': 'w1',
        'title': 'Dixit',
        'image_path': 'covers/missing.jpg',
      });
      final service = BackupService(db: db, avatars: storage);
      final exported =
          jsonDecode(await service.exportToJson()) as Map<String, dynamic>;
      expect(((exported['games'] as List).single as Map)['image_path'], isNull);
      expect(
        ((exported['wishlist'] as List).single as Map)['image_path'],
        isNull,
      );

      final db2 = MockDatabaseInterface();
      await BackupService(db: db2, avatars: storage).importFromJson(
        jsonEncode({
          'version': 1,
          'games': [
            {'id': 'g1', 'image_path': 'covers/from_other_device.jpg'},
          ],
          'wishlist': [
            {'id': 'w1', 'image_path': 'covers/from_other_device.jpg'},
          ],
        }),
      );
      expect((await db2.getAllGames()).single['image_path'], isNull);
      expect((await db2.getAllWishlistItems()).single['image_path'], isNull);
    });
  });
}
