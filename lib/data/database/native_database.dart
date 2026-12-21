import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

import 'database_interface.dart';

class NativeDatabase implements DatabaseInterface, PlayRecordStore {
  Database? _database;
  static const String _dbName = 'boardpocket.db';

  @override
  Future<String> getDatabasePath() async {
    final db = await database;
    return db.path;
  }

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB(_dbName);
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 7,
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
    );
  }

  Future<void> _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE games ADD COLUMN wins INTEGER DEFAULT 0');
      await db.execute('ALTER TABLE games ADD COLUMN losses INTEGER DEFAULT 0');
    }
    if (oldVersion < 3) {
      // Duration of the most recent timed session, in milliseconds.
      await db.execute('ALTER TABLE games ADD COLUMN last_session_ms INTEGER');
    }
    if (oldVersion < 5) {
      // Offline catalog link + description/rules snapshots. Guarded by
      // PRAGMA like v4: fresh installs and partially-upgraded databases
      // must both end up with the columns, existing rows keep NULLs.
      final columns = await db.rawQuery('PRAGMA table_info(games)');
      final names = columns.map((c) => c['name']).toSet();
      for (final column in ['catalog_slug', 'description', 'rules_markdown']) {
        if (!names.contains(column)) {
          await db.execute('ALTER TABLE games ADD COLUMN $column TEXT');
        }
      }
    }
    if (oldVersion < 6) {
      // Dated play history. Existing counters stay as the summary;
      // only plays recorded from now on get a dated row.
      await db.execute('''
        CREATE TABLE IF NOT EXISTS play_records (
          id TEXT PRIMARY KEY,
          game_id TEXT NOT NULL,
          won INTEGER NOT NULL DEFAULT 0,
          played_at INTEGER NOT NULL
        )
      ''');
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_play_records_game '
        'ON play_records(game_id, played_at DESC)',
      );
    }
    if (oldVersion < 7) {
      // Timed-session duration on play history (schema v7).
      final columns = await db.rawQuery('PRAGMA table_info(play_records)');
      if (!columns.any((c) => c['name'] == 'duration_ms')) {
        await db.execute(
          'ALTER TABLE play_records ADD COLUMN duration_ms INTEGER',
        );
      }
    }
    if (oldVersion < 4) {
      // Fresh installs at v3 created `games` without last_session_ms
      // (it only existed in onUpgrade), so saving a game failed.
      // Add it when missing; upgraded installs already have it.
      final columns = await db.rawQuery('PRAGMA table_info(games)');
      final hasColumn = columns.any((c) => c['name'] == 'last_session_ms');
      if (!hasColumn) {
        await db.execute(
          'ALTER TABLE games ADD COLUMN last_session_ms INTEGER',
        );
      }
    }
  }

  Future<void> _createDB(Database db, int version) async {
    const idType = 'TEXT PRIMARY KEY';
    const textType = 'TEXT';
    const intType = 'INTEGER';
    const realType = 'REAL';

    await db.execute('''
      CREATE TABLE games (
        id $idType,
        title $textType NOT NULL,
        image_path $textType,
        players $textType NOT NULL,
        time $textType NOT NULL,
        category $textType NOT NULL,
        min_players $intType,
        max_players $intType,
        play_time $intType,
        last_session_ms $intType,
        complexity $realType,
        total_plays $intType DEFAULT 0,
        wins $intType DEFAULT 0,
        losses $intType DEFAULT 0,
        win_rate $realType DEFAULT 0.0,
        last_played $intType,
        catalog_slug $textType,
        description $textType,
        rules_markdown $textType,
        created_at $intType NOT NULL,
        updated_at $intType NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE play_records (
        id $idType,
        game_id $textType NOT NULL,
        won $intType NOT NULL DEFAULT 0,
        played_at $intType NOT NULL,
        duration_ms $intType
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_play_records_game '
      'ON play_records(game_id, played_at DESC)',
    );

    await db.execute('''
      CREATE TABLE wishlist (
        id $idType,
        title $textType NOT NULL,
        image_path $textType,
        image_url $textType,
        price $textType,
        purchase_url $textType,
        players $textType NOT NULL,
        time $textType NOT NULL,
        tag $textType,
        category $textType,
        created_at $intType NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE players (
        id $idType,
        name $textType NOT NULL,
        created_at $intType NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE settings (
        key $textType PRIMARY KEY,
        value $textType NOT NULL
      )
    ''');

    await db.insert('settings', {'key': 'dark_mode', 'value': 'true'});
    await db.insert('settings', {'key': 'language', 'value': 'en'});
    await db.insert('settings', {'key': 'initialized', 'value': 'true'});
  }

  @override
  Future<String> insertGame(Map<String, dynamic> game) async {
    final db = await database;
    await db.insert('games', game);
    return game['id'] as String;
  }

  @override
  Future<List<Map<String, dynamic>>> getAllGames() async {
    final db = await database;
    return await db.query('games', orderBy: 'created_at DESC');
  }

  @override
  Future<List<Map<String, dynamic>>> searchGames(String query) async {
    final db = await database;
    return await db.query(
      'games',
      where: 'title LIKE ?',
      whereArgs: ['%$query%'],
      orderBy: 'created_at DESC',
    );
  }

  @override
  Future<List<Map<String, dynamic>>> getGamesByCategory(String category) async {
    final db = await database;
    return await db.query(
      'games',
      where: 'category = ?',
      whereArgs: [category],
      orderBy: 'created_at DESC',
    );
  }

  @override
  Future<List<String>> getDistinctCategories() async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT DISTINCT category FROM games ORDER BY category ASC',
    );
    return result.map((e) => e['category'] as String).toList();
  }

  @override
  Future<Map<String, dynamic>?> getGameById(String id) async {
    final db = await database;
    final results = await db.query('games', where: 'id = ?', whereArgs: [id]);
    return results.isNotEmpty ? results.first : null;
  }

  @override
  Future<int> updateGame(String id, Map<String, dynamic> game) async {
    final db = await database;
    return await db.update('games', game, where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<int> deleteGame(String id) async {
    final db = await database;
    await db.delete('play_records', where: 'game_id = ?', whereArgs: [id]);
    return await db.delete('games', where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<String> insertPlayRecord(Map<String, dynamic> record) async {
    final db = await database;
    await db.insert('play_records', record);
    return record['id'] as String;
  }

  @override
  Future<List<Map<String, dynamic>>> getPlayRecords(String gameId) async {
    final db = await database;
    return await db.query(
      'play_records',
      where: 'game_id = ?',
      whereArgs: [gameId],
      orderBy: 'played_at DESC',
    );
  }

  @override
  Future<int> deletePlayRecord(String id) async {
    final db = await database;
    return await db.delete('play_records', where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<String> insertWishlistItem(Map<String, dynamic> item) async {
    final db = await database;
    await db.insert('wishlist', item);
    return item['id'] as String;
  }

  @override
  Future<List<Map<String, dynamic>>> getAllWishlistItems() async {
    final db = await database;
    return await db.query('wishlist', orderBy: 'created_at DESC');
  }

  @override
  Future<int> updateWishlistItem(String id, Map<String, dynamic> item) async {
    final db = await database;
    return await db.update('wishlist', item, where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<int> deleteWishlistItem(String id) async {
    final db = await database;
    return await db.delete('wishlist', where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<String> insertPlayer(Map<String, dynamic> player) async {
    final db = await database;
    await db.insert('players', player);
    return player['id'] as String;
  }

  @override
  Future<List<Map<String, dynamic>>> getAllPlayers() async {
    final db = await database;
    return await db.query('players', orderBy: 'created_at DESC');
  }

  @override
  Future<int> deletePlayer(String id) async {
    final db = await database;
    return await db.delete('players', where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<Map<String, dynamic>> exportAllData() async {
    final db = await database;

    final games = await db.query('games');
    final wishlist = await db.query('wishlist');
    final players = await db.query('players');
    final playRecords = await db.query('play_records');
    final settings = await db.query('settings');

    return {
      'games': games,
      'wishlist': wishlist,
      'players': players,
      'play_records': playRecords,
      'settings': settings,
      'export_date': DateTime.now().toIso8601String(),
      'version': 1,
    };
  }

  @override
  Future<void> importAllData(Map<String, dynamic> data) async {
    final db = await database;

    await db.transaction((txn) async {
      await txn.delete('games');
      await txn.delete('wishlist');
      await txn.delete('players');
      await txn.delete('play_records');
      await txn.delete('settings');

      if (data['games'] != null) {
        // Filter to columns this schema knows: old backups lack the
        // catalog columns (fine, they stay NULL) and a backup from a
        // newer app must not crash the import with unknown columns.
        final columns = await txn.rawQuery('PRAGMA table_info(games)');
        final known = columns.map((c) => c['name'] as String).toSet();
        for (final game in data['games'] as List) {
          final row = Map<String, dynamic>.from(game as Map)
            ..removeWhere((key, _) => !known.contains(key));
          await txn.insert('games', row);
        }
      }

      if (data['wishlist'] != null) {
        for (final item in data['wishlist'] as List) {
          await txn.insert('wishlist', item as Map<String, dynamic>);
        }
      }

      if (data['players'] != null) {
        for (final player in data['players'] as List) {
          await txn.insert('players', player as Map<String, dynamic>);
        }
      }

      if (data['play_records'] != null) {
        final columns = await txn.rawQuery('PRAGMA table_info(play_records)');
        final known = columns.map((c) => c['name'] as String).toSet();
        for (final record in data['play_records'] as List) {
          final row = Map<String, dynamic>.from(record as Map)
            ..removeWhere((key, _) => !known.contains(key));
          await txn.insert('play_records', row);
        }
      }

      if (data['settings'] != null) {
        for (final setting in data['settings'] as List) {
          await txn.insert('settings', setting as Map<String, dynamic>);
        }
      }
    });
  }

  @override
  Future<void> close() async {
    final db = await database;
    db.close();
  }
}
