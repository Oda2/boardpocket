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
        PlayTransactionStore,
        ScoreStore,
        ScoreEditStore,
        PlayerUpdateStore,
        GameExpansionStore,
        ScoringPresetStore,
        MesaStore {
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

  @override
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
  @override
  Future<String> insertGame(Map<String, dynamic> game) async {
    final db = await database;
    return await db.insertGame(game);
  }

  @override
  Future<List<Map<String, dynamic>>> getAllGames() async {
    final db = await database;
    return await db.getAllGames();
  }

  @override
  Future<List<Map<String, dynamic>>> searchGames(String query) async {
    final db = await database;
    return await db.searchGames(query);
  }

  @override
  Future<List<Map<String, dynamic>>> getGamesByCategory(String category) async {
    final db = await database;
    return await db.getGamesByCategory(category);
  }

  @override
  Future<List<String>> getDistinctCategories() async {
    final db = await database;
    return await db.getDistinctCategories();
  }

  @override
  Future<Map<String, dynamic>?> getGameById(String id) async {
    final db = await database;
    return await db.getGameById(id);
  }

  @override
  Future<int> updateGame(String id, Map<String, dynamic> game) async {
    final db = await database;
    return await db.updateGame(id, game);
  }

  /// Catalog migration rename: rewrite catalog_slug references in the
  /// user's collection (wishlist has no catalog_slug). Collection rows
  /// themselves are never deleted by catalog updates.
  Future<void> renameCatalogSlugs(Map<String, String> renames) async {
    if (renames.isEmpty) return;
    for (final game in await getAllGames()) {
      final slug = game['catalog_slug']?.toString();
      final renamed = slug == null ? null : renames[slug];
      if (renamed != null) {
        await updateGame(game['id'].toString(), {
          ...game,
          'catalog_slug': renamed,
        });
      }
    }
  }

  @override
  Future<int> deleteGame(String id) async {
    final db = await database;
    return await db.deleteGame(id);
  }

  // Play history CRUD
  @override
  Future<String> insertPlayRecord(Map<String, dynamic> record) async {
    final db = await database;
    return db is PlayRecordStore
        ? await (db as PlayRecordStore).insertPlayRecord(record)
        : record['id'] as String;
  }

  @override
  Future<List<Map<String, dynamic>>> getPlayRecords(String gameId) async {
    final db = await database;
    return db is PlayRecordStore
        ? await (db as PlayRecordStore).getPlayRecords(gameId)
        : const [];
  }

  @override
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
  @override
  Future<String> insertWishlistItem(Map<String, dynamic> item) async {
    final db = await database;
    return await db.insertWishlistItem(item);
  }

  @override
  Future<List<Map<String, dynamic>>> getAllWishlistItems() async {
    final db = await database;
    return await db.getAllWishlistItems();
  }

  @override
  Future<int> updateWishlistItem(String id, Map<String, dynamic> item) async {
    final db = await database;
    return await db.updateWishlistItem(id, item);
  }

  @override
  Future<int> deleteWishlistItem(String id) async {
    final db = await database;
    return await db.deleteWishlistItem(id);
  }

  // Players CRUD
  @override
  Future<String> insertPlayer(Map<String, dynamic> player) async {
    final db = await database;
    return await db.insertPlayer(player);
  }

  @override
  Future<List<Map<String, dynamic>>> getAllPlayers() async {
    final db = await database;
    return await db.getAllPlayers();
  }

  @override
  Future<int> deletePlayer(String id) async {
    final db = await database;
    return await db.deletePlayer(id);
  }

  @override
  Future<int> updatePlayer(String id, Map<String, dynamic> player) async {
    final db = await database;
    if (db is PlayerUpdateStore) {
      return await (db as PlayerUpdateStore).updatePlayer(id, player);
    }
    // Fallback for stores without the capability: replace the row,
    // preserving id/created_at carried in [player].
    final removed = await db.deletePlayer(id);
    if (removed == 0) return 0;
    await db.insertPlayer(player);
    return 1;
  }

  ScoreStore get _scoreStore => _db as ScoreStore;

  @override
  Future<void> insertScoreSession(
    Map<String, dynamic> session,
    List<Map<String, dynamic>> players,
  ) async {
    await _ensureInitialized();
    return _scoreStore.insertScoreSession(session, players);
  }

  @override
  Future<List<Map<String, dynamic>>> getScoreSessions({String? status}) async {
    await _ensureInitialized();
    return _scoreStore.getScoreSessions(status: status);
  }

  @override
  Future<Map<String, dynamic>?> getScoreSession(String id) async {
    await _ensureInitialized();
    return _scoreStore.getScoreSession(id);
  }

  @override
  Future<List<Map<String, dynamic>>> getScoreSessionPlayers(
    String sessionId,
  ) async {
    await _ensureInitialized();
    return _scoreStore.getScoreSessionPlayers(sessionId);
  }

  @override
  Future<List<Map<String, dynamic>>> getScoreRounds(String sessionId) async {
    await _ensureInitialized();
    return _scoreStore.getScoreRounds(sessionId);
  }

  @override
  Future<List<Map<String, dynamic>>> getScoreEntries(String sessionId) async {
    await _ensureInitialized();
    return _scoreStore.getScoreEntries(sessionId);
  }

  @override
  Future<void> insertScoreRound(
    Map<String, dynamic> round,
    List<Map<String, dynamic>> entries,
  ) async {
    await _ensureInitialized();
    return _scoreStore.insertScoreRound(round, entries);
  }

  @override
  Future<int> deleteLastScoreRound(String sessionId) async {
    await _ensureInitialized();
    return _scoreStore.deleteLastScoreRound(sessionId);
  }

  @override
  Future<void> updateScoreSession(
    String id,
    Map<String, dynamic> session,
    List<Map<String, dynamic>> players,
  ) async {
    await _ensureInitialized();
    return _scoreStore.updateScoreSession(id, session, players);
  }

  @override
  Future<int> deleteScoreSession(String id) async {
    await _ensureInitialized();
    return _scoreStore.deleteScoreSession(id);
  }

  @override
  Future<List<Map<String, dynamic>>> getScoreAudit(String sessionId) async {
    await _ensureInitialized();
    return (_db as ScoreEditStore).getScoreAudit(sessionId);
  }

  @override
  Future<void> applyScoreEdit(
    String sessionId,
    Map<String, dynamic> session,
    List<Map<String, dynamic>> players,
    List<Map<String, dynamic>> rounds,
    List<Map<String, dynamic>> entries,
    List<Map<String, dynamic>> audit,
  ) async {
    await _ensureInitialized();
    return (_db as ScoreEditStore).applyScoreEdit(
      sessionId,
      session,
      players,
      rounds,
      entries,
      audit,
    );
  }

  @override
  Future<String> insertGameExpansion(Map<String, dynamic> expansion) async {
    final db = await database;
    if (db is! GameExpansionStore) {
      throw UnsupportedError('Expansions are not supported by this database');
    }
    return (db as GameExpansionStore).insertGameExpansion(expansion);
  }

  @override
  Future<List<Map<String, dynamic>>> getGameExpansions(String gameId) async {
    final db = await database;
    if (db is! GameExpansionStore) return const [];
    return (db as GameExpansionStore).getGameExpansions(gameId);
  }

  @override
  Future<int> deleteGameExpansion(String id) async {
    final db = await database;
    if (db is! GameExpansionStore) return 0;
    return (db as GameExpansionStore).deleteGameExpansion(id);
  }

  @override
  Future<int> updateGameExpansion(Map<String, dynamic> expansion) async {
    final db = await database;
    if (db is! GameExpansionStore) return 0;
    return (db as GameExpansionStore).updateGameExpansion(expansion);
  }

  @override
  Future<void> upsertScoringPreset(Map<String, dynamic> preset) async {
    final db = await database;
    if (db is! ScoringPresetStore) {
      throw UnsupportedError(
        'Scoring presets are not supported by this database',
      );
    }
    return (db as ScoringPresetStore).upsertScoringPreset(preset);
  }

  @override
  Future<List<Map<String, dynamic>>> getScoringPresets() async {
    final db = await database;
    if (db is! ScoringPresetStore) return const [];
    return (db as ScoringPresetStore).getScoringPresets();
  }

  @override
  Future<int> deleteScoringPreset(String slug) async {
    final db = await database;
    if (db is! ScoringPresetStore) return 0;
    return (db as ScoringPresetStore).deleteScoringPreset(slug);
  }

  MesaStore get _mesaStore => _db as MesaStore;

  @override
  Future<void> insertScheduledMatch(Map<String, dynamic> match) async {
    await _ensureInitialized();
    return _mesaStore.insertScheduledMatch(match);
  }

  @override
  Future<List<Map<String, dynamic>>> getScheduledMatches() async {
    await _ensureInitialized();
    return _mesaStore.getScheduledMatches();
  }

  @override
  Future<int> updateScheduledMatch(
    String id,
    Map<String, dynamic> match,
  ) async {
    await _ensureInitialized();
    return _mesaStore.updateScheduledMatch(id, match);
  }

  @override
  Future<int> deleteScheduledMatch(String id) async {
    await _ensureInitialized();
    return _mesaStore.deleteScheduledMatch(id);
  }

  @override
  Future<void> insertGameLoan(Map<String, dynamic> loan) async {
    await _ensureInitialized();
    return _mesaStore.insertGameLoan(loan);
  }

  @override
  Future<List<Map<String, dynamic>>> getGameLoans({String? gameId}) async {
    await _ensureInitialized();
    return _mesaStore.getGameLoans(gameId: gameId);
  }

  @override
  Future<int> updateGameLoan(String id, Map<String, dynamic> loan) async {
    await _ensureInitialized();
    return _mesaStore.updateGameLoan(id, loan);
  }

  @override
  Future<int> deleteGameLoan(String id) async {
    await _ensureInitialized();
    return _mesaStore.deleteGameLoan(id);
  }

  @override
  Future<void> insertMatchPhoto(Map<String, dynamic> photo) async {
    await _ensureInitialized();
    return _mesaStore.insertMatchPhoto(photo);
  }

  @override
  Future<List<Map<String, dynamic>>> getMatchPhotos(String sessionId) async {
    await _ensureInitialized();
    return _mesaStore.getMatchPhotos(sessionId);
  }

  @override
  Future<int> deleteMatchPhoto(String id) async {
    await _ensureInitialized();
    return _mesaStore.deleteMatchPhoto(id);
  }

  @override
  Future<void> insertGameExit(Map<String, dynamic> exit) async {
    await _ensureInitialized();
    return _mesaStore.insertGameExit(exit);
  }

  @override
  Future<List<Map<String, dynamic>>> getGameExits({String? gameId}) async {
    await _ensureInitialized();
    return _mesaStore.getGameExits(gameId: gameId);
  }

  @override
  Future<int> updateGameExit(String id, Map<String, dynamic> exit) async {
    await _ensureInitialized();
    return _mesaStore.updateGameExit(id, exit);
  }

  @override
  Future<int> deleteGameExit(String id) async {
    await _ensureInitialized();
    return _mesaStore.deleteGameExit(id);
  }

  // Settings - handled by SettingsRepository with SharedPreferences now
  Future<String?> getSetting(String key) async {
    return null;
  }

  Future<int> setSetting(String key, String value) async {
    return 0;
  }

  // Backup/Restore
  @override
  Future<Map<String, dynamic>> exportAllData() async {
    final db = await database;
    return await db.exportAllData();
  }

  @override
  Future<void> importAllData(Map<String, dynamic> data) async {
    final db = await database;
    return await db.importAllData(data);
  }

  @override
  Future close() async {
    if (!_initialized) return;
    final db = await database;
    return await db.close();
  }
}
