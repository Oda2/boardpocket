import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:boardpocket/data/database/native_database.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/models/wishlist_item.dart';
import 'package:boardpocket/data/repositories/interfaces/game_repository_interface.dart';
import 'package:boardpocket/data/repositories/interfaces/wishlist_repository_interface.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/wishlist_provider.dart';

Game _game() => Game(
  id: 'g1',
  title: 'Catan',
  imagePath: '/cover.png',
  players: '3-4',
  time: '60m',
  category: 'Strategy',
  minPlayers: 3,
  complexity: 2.5,
  lastSessionMs: 90000,
  winRate: 50,
  lastPlayed: DateTime(2026, 12, 1),
  createdAt: DateTime(2026, 1, 1),
  updatedAt: DateTime(2026, 1, 1),
);

class _ThrowingGameRepository implements IGameRepository {
  @override
  Future<List<Game>> getAll() async => throw Exception('db down');
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ThrowingWishlistRepository implements IWishlistRepository {
  @override
  Future<List<WishlistItem>> getAll() async => throw Exception('db down');
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('copyWith clears nullable fields', () {
    test('Game.copyWith(imagePath: null) removes the cover', () {
      final cleared = _game().copyWith(
        imagePath: null,
        minPlayers: null,
        complexity: null,
        lastSessionMs: null,
        lastPlayed: null,
      );
      expect(cleared.imagePath, isNull);
      expect(cleared.minPlayers, isNull);
      expect(cleared.complexity, isNull);
      expect(cleared.lastSessionMs, isNull);
      expect(cleared.lastPlayed, isNull);
      // Untouched fields survive.
      expect(cleared.title, 'Catan');
      expect(_game().copyWith(title: 'X').imagePath, '/cover.png');
    });

    test('WishlistItem.copyWith(price: null) clears price and URLs', () {
      final item = WishlistItem(
        id: 'w1',
        title: 'Gloomhaven',
        imageUrl: 'https://example.com/a.png',
        price: '100',
        purchaseUrl: 'https://example.com/buy',
        createdAt: DateTime(2026, 1, 1),
      );
      final cleared = item.copyWith(
        imageUrl: null,
        price: null,
        purchaseUrl: null,
      );
      expect(cleared.imageUrl, isNull);
      expect(cleared.price, isNull);
      expect(cleared.purchaseUrl, isNull);
      expect(item.copyWith(title: 'X').price, '100');
    });
  });

  group('providers surface load errors instead of loading forever', () {
    test('GameProvider', () async {
      final provider = GameProvider(repository: _ThrowingGameRepository());
      await provider.loadGames();
      expect(provider.isLoading, isFalse);
      expect(provider.error, isNotNull);
    });

    test('WishlistProvider', () async {
      final provider = WishlistProvider(
        repository: _ThrowingWishlistRepository(),
      );
      await provider.loadItems();
      expect(provider.isLoading, isFalse);
      expect(provider.error, isNotNull);
    });
  });

  group('fresh-install schema', () {
    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      SharedPreferences.setMockInitialValues({});
    });

    test('games table has last_session_ms and accepts Game.toMap()', () async {
      // Own fresh file: DatabaseHelper.instance shares boardpocket.db
      // with database_helper_test, which runs in parallel and clears
      // the games table — the row inserted here could vanish before
      // the query below (PR #29 CI failure). A throwaway file is
      // also what "fresh install" actually means.
      final path = join(await getDatabasesPath(), 'critical_fixes_fresh.db');
      await deleteDatabase(path);
      final db = await NativeDatabase(dbName: 'critical_fixes_fresh.db')
          .database;
      final columns = await db.rawQuery('PRAGMA table_info(games)');
      expect(
        columns.any((c) => c['name'] == 'last_session_ms'),
        isTrue,
        reason: 'fresh installs must create last_session_ms',
      );
      final game = _game().copyWith(id: 'fresh-install-game');
      await db.delete('games', where: 'id = ?', whereArgs: [game.id]);
      await db.insert('games', game.toMap());
      final rows = await db.query(
        'games',
        where: 'id = ?',
        whereArgs: [game.id],
      );
      expect(rows.single['last_session_ms'], 90000);
      await db.delete('games', where: 'id = ?', whereArgs: [game.id]);
      await db.close();
      await deleteDatabase(path);
    });
  });
}
