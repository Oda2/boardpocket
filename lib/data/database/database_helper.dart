import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import 'database_interface.dart';
import 'native_database.dart';
import 'web_database.dart';

class DatabaseHelper
    implements
        DatabaseInterface,
        PlayRecordStore,
        PlayRecordBatchStore,
        PlayTransactionStore {
  static DatabaseHelper? _testInstance;

  static final DatabaseHelper instance = DatabaseHelper._init();

  DatabaseInterface? _db;
  Database? _nativeDb;
  bool _initialized = false;
  Future<void>? _initFuture;

  DatabaseHelper();

  DatabaseHelper._init();

  factory DatabaseHelper.withInterface(DatabaseInterface interfaceImpl) {
    final db = DatabaseHelper();
    db._db = interfaceImpl;
    db._initialized = true;
    db._initFuture = Future.value();
    return db;
  }

  static void setTestInstance(DatabaseHelper instance) {
    _testInstance = instance;
  }

  static DatabaseHelper get testInstance {
    return _testInstance ?? instance;
  }

  Future<void> _ensureInitialized() {
    if (_initialized) return Future.value();
    // P0-01: concurrent first calls share ONE initialization future,
    // so _db is assigned exactly once.
    return _initFuture ??= _initialize().catchError((Object e) {
      _initFuture = null; // allow a later retry after a failed init
      throw e;
    });
  }

  Future<void> _initialize() async {
    if (kIsWeb) {
      _db = WebDatabase();
    } else {
      final native = NativeDatabase();
      _nativeDb = await native.database;
      _db = native;
    }
    _initialized = true;
  }

  Future<String> getDatabasePath() async {
    if (kIsWeb) {
      throw Exception('Use memory storage on web');
    }
    return 'boardpocket.db';
  }

  Future<DatabaseInterface> get database async {
    await _ensureInitialized();
    return _db!;
  }

  Future<Database?> get rawDatabase async {
    await _ensureInitialized();
    return _nativeDb;
  }

  // Games CRUD
  Future<String> insertGame(Map<String, dynamic> game) async {
    final db = await database;
    return await db.insertGame(game);
  }

  Future<List<Map<String, dynamic>>> getAllGames() async {
    final db = await database;
    return await db.getAllGames();
  }

  Future<List<Map<String, dynamic>>> searchGames(String query) async {
    final db = await database;
    return await db.searchGames(query);
  }

  Future<List<Map<String, dynamic>>> getGamesByCategory(String category) async {
    final db = await database;
    return await db.getGamesByCategory(category);
  }

  Future<List<String>> getDistinctCategories() async {
    final db = await database;
    return await db.getDistinctCategories();
  }

  Future<Map<String, dynamic>?> getGameById(String id) async {
    final db = await database;
    return await db.getGameById(id);
  }

  Future<int> updateGame(String id, Map<String, dynamic> game) async {
    final db = await database;
    return await db.updateGame(id, game);
  }

  Future<int> deleteGame(String id) async {
    final db = await database;
    return await db.deleteGame(id);
  }

  // Play history CRUD
  Future<String> insertPlayRecord(Map<String, dynamic> record) async {
    final db = await database;
    return db is PlayRecordStore
        ? await (db as PlayRecordStore).insertPlayRecord(record)
        : record['id'] as String;
  }

  Future<List<Map<String, dynamic>>> getPlayRecords(String gameId) async {
    final db = await database;
    return db is PlayRecordStore
        ? await (db as PlayRecordStore).getPlayRecords(gameId)
        : const [];
  }

  Future<int> deletePlayRecord(String id) async {
    final db = await database;
    return db is PlayRecordStore
        ? await (db as PlayRecordStore).deletePlayRecord(id)
        : 0;
  }

  @override
  Future<List<Map<String, dynamic>>> getAllPlayRecords() async {
    final db = await database;
    return db is PlayRecordBatchStore
        ? await (db as PlayRecordBatchStore).getAllPlayRecords()
        : const [];
  }

  @override
  Future<void> recordPlayAtomic(
    Map<String, dynamic> record,
    String gameId,
    Map<String, dynamic> updatedGame,
  ) async {
    final db = await database;
    if (db is PlayTransactionStore) {
      await (db as PlayTransactionStore).recordPlayAtomic(
        record,
        gameId,
        updatedGame,
      );
    } else {
      if (db is PlayRecordStore) {
        await (db as PlayRecordStore).insertPlayRecord(record);
      }
      await db.updateGame(gameId, updatedGame);
    }
  }

  @override
  Future<int> deletePlayRecordAtomic(
    String recordId,
    String gameId,
    Map<String, dynamic> updatedGame,
  ) async {
    final db = await database;
    if (db is PlayTransactionStore) {
      return (db as PlayTransactionStore).deletePlayRecordAtomic(
        recordId,
        gameId,
        updatedGame,
      );
    }
    if (db is! PlayRecordStore) return 0;
    final removed = await (db as PlayRecordStore).deletePlayRecord(recordId);
    if (removed > 0) await db.updateGame(gameId, updatedGame);
    return removed;
  }

  // Wishlist CRUD
  Future<String> insertWishlistItem(Map<String, dynamic> item) async {
    final db = await database;
    return await db.insertWishlistItem(item);
  }

  Future<List<Map<String, dynamic>>> getAllWishlistItems() async {
    final db = await database;
    return await db.getAllWishlistItems();
  }

  Future<int> updateWishlistItem(String id, Map<String, dynamic> item) async {
    final db = await database;
    return await db.updateWishlistItem(id, item);
  }

  Future<int> deleteWishlistItem(String id) async {
    final db = await database;
    return await db.deleteWishlistItem(id);
  }

  // Players CRUD
  Future<String> insertPlayer(Map<String, dynamic> player) async {
    final db = await database;
    return await db.insertPlayer(player);
  }

  Future<List<Map<String, dynamic>>> getAllPlayers() async {
    final db = await database;
    return await db.getAllPlayers();
  }

  Future<int> deletePlayer(String id) async {
    final db = await database;
    return await db.deletePlayer(id);
  }

  // Settings - handled by SettingsRepository with SharedPreferences now
  Future<String?> getSetting(String key) async {
    return null;
  }

  Future<int> setSetting(String key, String value) async {
    return 0;
  }

  // Backup/Restore
  Future<Map<String, dynamic>> exportAllData() async {
    final db = await database;
    return await db.exportAllData();
  }

  Future<void> importAllData(Map<String, dynamic> data) async {
    final db = await database;
    return await db.importAllData(data);
  }

  Future close() async {
    if (!_initialized) return;
    final db = await database;
    return await db.close();
  }
}
