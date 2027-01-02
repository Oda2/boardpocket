import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

import '../../core/utils/category_normalize.dart';
import '../../core/utils/price_format.dart';
import 'database_interface.dart';

class NativeDatabase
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
  Database? _database;
  Future<Database>? _databaseFuture;
  final String _dbName;

  /// [dbName] is injectable so migration tests can use a throwaway
  /// file instead of racing other tests over the real database.
  NativeDatabase({this._dbName = 'boardpocket.db'});

  @override
  Future<String> getDatabasePath() async {
    final db = await database;
    return db.path;
  }

  Future<Database> get database {
    if (_database != null) return Future.value(_database);
    // P0-01: concurrent first calls share one open future.
    return _databaseFuture ??= _initDB(_dbName)
        .then((db) {
          _database = db;
          return db;
        })
        .catchError((Object e) {
          _databaseFuture = null;
          throw e;
        });
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 19,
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
    if (oldVersion < 8) {
      // Manual wishlist prices (schema v8): current + target in cents
      // and the append-only price history as JSON. PRAGMA-guarded like
      // v5/v7 so partially-upgraded databases converge.
      final columns = await db.rawQuery('PRAGMA table_info(wishlist)');
      final names = columns.map((c) => c['name']).toSet();
      for (final column in [
        'current_price_cents INTEGER',
        'target_price_cents INTEGER',
        'price_history TEXT',
      ]) {
        if (!names.contains(column.split(' ').first)) {
          await db.execute('ALTER TABLE wishlist ADD COLUMN $column');
        }
      }
      // Backfill the current price from the legacy free-text price
      // when it is a recognizable amount; the text itself is kept.
      // Guarded: a partially-created wishlist may lack `price` too.
      final rows = !names.contains('price')
          ? const <Map<String, Object?>>[]
          : await db.query(
              'wishlist',
              columns: ['id', 'price'],
              where: 'current_price_cents IS NULL AND price IS NOT NULL',
            );
      for (final row in rows) {
        final cents = parsePriceToCents(row['price'] as String);
        if (cents != null) {
          await db.update(
            'wishlist',
            {'current_price_cents': cents},
            where: 'id = ?',
            whereArgs: [row['id']],
          );
        }
      }
    }
    if (oldVersion < 9) {
      await _createScoreTables(db);
      final columns = await db.rawQuery('PRAGMA table_info(players)');
      if (!columns.any((c) => c['name'] == 'is_owner')) {
        await db.execute(
          'ALTER TABLE players ADD COLUMN is_owner INTEGER NOT NULL DEFAULT 0',
        );
      }
    }
    if (oldVersion < 10) {
      // v10: tracked games outside the collection, neutral play records
      // (score matches without an owner win/loss) and per-session
      // scoring dynamics. PRAGMA-guarded so partial upgrades converge.
      final gameColumns = await db.rawQuery('PRAGMA table_info(games)');
      if (!gameColumns.any((c) => c['name'] == 'is_owned')) {
        await db.execute(
          'ALTER TABLE games ADD COLUMN is_owned INTEGER NOT NULL DEFAULT 1',
        );
      }
      final playColumns = await db.rawQuery('PRAGMA table_info(play_records)');
      if (!playColumns.any((c) => c['name'] == 'outcome_recorded')) {
        await db.execute(
          'ALTER TABLE play_records ADD COLUMN outcome_recorded '
          'INTEGER NOT NULL DEFAULT 1',
        );
      }
      final sessionColumns = await db.rawQuery(
        'PRAGMA table_info(score_sessions)',
      );
      if (!sessionColumns.any((c) => c['name'] == 'scoring_rule')) {
        await db.execute(
          'ALTER TABLE score_sessions ADD COLUMN scoring_rule '
          "TEXT NOT NULL DEFAULT 'standard'",
        );
      }
    }
    if (oldVersion < 11) {
      // v11: person avatars (Robohash URL, durable local photo or
      // data URI on web). PRAGMA-guarded so partial upgrades converge.
      final playerColumns = await db.rawQuery('PRAGMA table_info(players)');
      if (!playerColumns.any((c) => c['name'] == 'avatar')) {
        await db.execute('ALTER TABLE players ADD COLUMN avatar TEXT');
      }
    }
    if (oldVersion < 12) {
      // v12: free-form custom scoring items (JSON) and team/group
      // assignment per session player. PRAGMA-guarded like v11.
      final sessionColumns = await db.rawQuery(
        'PRAGMA table_info(score_sessions)',
      );
      if (!sessionColumns.any((c) => c['name'] == 'scoring_config')) {
        await db.execute(
          'ALTER TABLE score_sessions ADD COLUMN scoring_config TEXT',
        );
      }
      final scorePlayerColumns = await db.rawQuery(
        'PRAGMA table_info(score_session_players)',
      );
      if (!scorePlayerColumns.any((c) => c['name'] == 'group_index')) {
        await db.execute(
          'ALTER TABLE score_session_players ADD COLUMN group_index INTEGER',
        );
      }
    }
    if (oldVersion < 13) {
      // v13: friend-owned games ("De amigos") carry the owner's name,
      // and match corrections keep an append-only audit trail.
      final gameColumns = await db.rawQuery('PRAGMA table_info(games)');
      if (!gameColumns.any((c) => c['name'] == 'owner_name')) {
        await db.execute('ALTER TABLE games ADD COLUMN owner_name TEXT');
      }
      await _createScoreAuditTable(db);
    }
    if (oldVersion < 14) {
      final columns = await db.rawQuery('PRAGMA table_info(wishlist)');
      if (!columns.any((c) => c['name'] == 'priority')) {
        await db.execute(
          'ALTER TABLE wishlist ADD COLUMN priority INTEGER DEFAULT 0',
        );
      }
    }
    if (oldVersion < 15) {
      // v15: match timer toggle + optional table judge, per-player
      // withdrawal during a match, and the future game difficulty
      // field (0 = not mapped yet). PRAGMA-guarded so partial
      // upgrades converge.
      final sessionColumns = await db.rawQuery(
        'PRAGMA table_info(score_sessions)',
      );
      final sessionNames = sessionColumns.map((c) => c['name']).toSet();
      if (!sessionNames.contains('track_time')) {
        await db.execute(
          'ALTER TABLE score_sessions ADD COLUMN track_time '
          'INTEGER NOT NULL DEFAULT 1',
        );
      }
      if (!sessionNames.contains('judge_name')) {
        await db.execute(
          'ALTER TABLE score_sessions ADD COLUMN judge_name TEXT',
        );
      }
      final scorePlayerColumns = await db.rawQuery(
        'PRAGMA table_info(score_session_players)',
      );
      if (!scorePlayerColumns.any((c) => c['name'] == 'withdrawn_round')) {
        await db.execute(
          'ALTER TABLE score_session_players ADD COLUMN withdrawn_round '
          'INTEGER',
        );
      }
      final gameColumns = await db.rawQuery('PRAGMA table_info(games)');
      if (!gameColumns.any((c) => c['name'] == 'difficulty')) {
        await db.execute(
          'ALTER TABLE games ADD COLUMN difficulty '
          'INTEGER NOT NULL DEFAULT 0',
        );
      }
    }
    if (oldVersion < 16) {
      // v16: game expansions relationship table and the data-driven
      // custom scoring preset table (user rows).
      await _createExpansionTables(db);
      await _createRulePresetTable(db);
    }
    if (oldVersion < 17) {
      // v17: Ludopedia game id persisted for optional play sharing.
      final columns = await db.rawQuery('PRAGMA table_info(games)');
      if (!columns.any((c) => c['name'] == 'ludopedia_id')) {
        await db.execute('ALTER TABLE games ADD COLUMN ludopedia_id INTEGER');
      }
    }
    if (oldVersion < 18) {
      // v18: scheduled matches, game loans, match photos, game
      // exits ("Já tive") and the per-turn match timer.
      await _createMesaTables(db);
      final gameColumns = await db.rawQuery('PRAGMA table_info(games)');
      if (!gameColumns.any((c) => c['name'] == 'is_former')) {
        await db.execute(
          'ALTER TABLE games ADD COLUMN is_former '
          'INTEGER NOT NULL DEFAULT 0',
        );
      }
      final sessionColumns = await db.rawQuery(
        'PRAGMA table_info(score_sessions)',
      );
      final sessionNames = sessionColumns.map((c) => c['name']).toSet();
      if (!sessionNames.contains('timer_mode')) {
        await db.execute(
          'ALTER TABLE score_sessions ADD COLUMN timer_mode TEXT',
        );
      }
      if (!sessionNames.contains('turn_seconds')) {
        await db.execute(
          'ALTER TABLE score_sessions ADD COLUMN turn_seconds INTEGER',
        );
      }
      final playerColumns = await db.rawQuery(
        'PRAGMA table_info(score_session_players)',
      );
      final playerNames = playerColumns.map((c) => c['name']).toSet();
      if (!playerNames.contains('turn_total_ms')) {
        await db.execute(
          'ALTER TABLE score_session_players ADD COLUMN turn_total_ms '
          'INTEGER NOT NULL DEFAULT 0',
        );
      }
      if (!playerNames.contains('turn_count')) {
        await db.execute(
          'ALTER TABLE score_session_players ADD COLUMN turn_count '
          'INTEGER NOT NULL DEFAULT 0',
        );
      }
    }
    if (oldVersion < 19) {
      // v19: acquisition date + price paid (cost-per-play stats).
      // PRAGMA-guarded so partial upgrades converge; existing rows
      // keep NULLs (unknown), never an invented date/price.
      final gameColumns = await db.rawQuery('PRAGMA table_info(games)');
      final names = gameColumns.map((c) => c['name']).toSet();
      if (!names.contains('acquired_at')) {
        await db.execute('ALTER TABLE games ADD COLUMN acquired_at INTEGER');
      }
      if (!names.contains('purchase_price_cents')) {
        await db.execute(
          'ALTER TABLE games ADD COLUMN purchase_price_cents INTEGER',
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
        ludopedia_id $intType,
        description $textType,
        rules_markdown $textType,
        is_owned $intType NOT NULL DEFAULT 1,
        owner_name $textType,
        is_former $intType NOT NULL DEFAULT 0,
        difficulty $intType NOT NULL DEFAULT 0,
        acquired_at $intType,
        purchase_price_cents $intType,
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
        duration_ms $intType,
        outcome_recorded $intType NOT NULL DEFAULT 1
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
        created_at $intType NOT NULL,
        current_price_cents $intType,
        target_price_cents $intType,
        price_history $textType,
        priority $intType DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE players (
        id $idType,
        name $textType NOT NULL,
        created_at $intType NOT NULL,
        is_owner $intType NOT NULL DEFAULT 0,
        avatar $textType
      )
    ''');

    await _createScoreTables(db);
    await _createMesaTables(db);
    await _createExpansionTables(db);
    await _createRulePresetTable(db);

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

  Future<void> _createScoreTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS score_sessions (
        id TEXT PRIMARY KEY, game_id TEXT, game_title TEXT NOT NULL,
        mode TEXT NOT NULL, target_score INTEGER, total_rounds INTEGER,
        tie_break TEXT NOT NULL DEFAULT 'shared',
        allow_negative INTEGER NOT NULL DEFAULT 1,
        scoring_rule TEXT NOT NULL DEFAULT 'standard',
        scoring_config TEXT,
        track_time INTEGER NOT NULL DEFAULT 1,
        timer_mode TEXT, turn_seconds INTEGER,
        judge_name TEXT,
        status TEXT NOT NULL DEFAULT 'active', winner_player_id TEXT,
        started_at INTEGER NOT NULL, finished_at INTEGER,
        play_record_id TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS score_session_players (
        session_id TEXT NOT NULL, player_id TEXT NOT NULL,
        player_name TEXT NOT NULL, seat_order INTEGER NOT NULL,
        final_total INTEGER, placement INTEGER, eliminated_round INTEGER,
        withdrawn_round INTEGER, group_index INTEGER,
        turn_total_ms INTEGER NOT NULL DEFAULT 0,
        turn_count INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (session_id, player_id)
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS score_rounds (
        id TEXT PRIMARY KEY, session_id TEXT NOT NULL,
        round_number INTEGER NOT NULL, created_at INTEGER NOT NULL,
        UNIQUE (session_id, round_number)
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS score_entries (
        round_id TEXT NOT NULL, player_id TEXT NOT NULL,
        points INTEGER NOT NULL, PRIMARY KEY (round_id, player_id)
      )
    ''');
    await _createScoreAuditTable(db);
    await db.execute('''
      CREATE TABLE IF NOT EXISTS score_presets (
        game_id TEXT PRIMARY KEY, mode TEXT NOT NULL,
        target_score INTEGER, total_rounds INTEGER,
        tie_break TEXT NOT NULL, allow_negative INTEGER NOT NULL,
        quick_points TEXT
      )
    ''');
  }

  @override
  Future<void> insertScoreSession(
    Map<String, dynamic> session,
    List<Map<String, dynamic>> players,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.insert('score_sessions', session);
      for (final player in players) {
        await txn.insert('score_session_players', player);
      }
    });
  }

  @override
  Future<List<Map<String, dynamic>>> getScoreSessions({String? status}) async {
    final db = await database;
    return db.query(
      'score_sessions',
      where: status == null ? null : 'status = ?',
      whereArgs: status == null ? null : [status],
      orderBy: 'started_at DESC',
    );
  }

  @override
  Future<Map<String, dynamic>?> getScoreSession(String id) async {
    final db = await database;
    final rows = await db.query(
      'score_sessions',
      where: 'id = ?',
      whereArgs: [id],
    );
    return rows.isEmpty ? null : rows.first;
  }

  @override
  Future<List<Map<String, dynamic>>> getScoreSessionPlayers(
    String sessionId,
  ) async {
    final db = await database;
    return db.query(
      'score_session_players',
      where: 'session_id = ?',
      whereArgs: [sessionId],
      orderBy: 'seat_order ASC',
    );
  }

  @override
  Future<List<Map<String, dynamic>>> getScoreRounds(String sessionId) async {
    final db = await database;
    return db.query(
      'score_rounds',
      where: 'session_id = ?',
      whereArgs: [sessionId],
      orderBy: 'round_number ASC',
    );
  }

  @override
  Future<List<Map<String, dynamic>>> getScoreEntries(String sessionId) async {
    final db = await database;
    return db.rawQuery(
      'SELECT e.* FROM score_entries e JOIN score_rounds r ON r.id = e.round_id WHERE r.session_id = ?',
      [sessionId],
    );
  }

  @override
  Future<void> insertScoreRound(
    Map<String, dynamic> round,
    List<Map<String, dynamic>> entries,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.insert('score_rounds', round);
      for (final entry in entries) {
        await txn.insert('score_entries', entry);
      }
    });
  }

  @override
  Future<int> deleteLastScoreRound(String sessionId) async {
    final db = await database;
    return db.transaction((txn) async {
      final rows = await txn.query(
        'score_rounds',
        where: 'session_id = ?',
        whereArgs: [sessionId],
        orderBy: 'round_number DESC',
        limit: 1,
      );
      if (rows.isEmpty) return 0;
      final id = rows.first['id'];
      await txn.delete('score_entries', where: 'round_id = ?', whereArgs: [id]);
      return txn.delete('score_rounds', where: 'id = ?', whereArgs: [id]);
    });
  }

  @override
  Future<void> updateScoreSession(
    String id,
    Map<String, dynamic> session,
    List<Map<String, dynamic>> players,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.update(
        'score_sessions',
        session,
        where: 'id = ?',
        whereArgs: [id],
      );
      for (final player in players) {
        await txn.update(
          'score_session_players',
          player,
          where: 'session_id = ? AND player_id = ?',
          whereArgs: [id, player['player_id']],
        );
      }
    });
  }

  @override
  Future<int> deleteScoreSession(String id) async {
    final db = await database;
    return db.transaction((txn) async {
      final rounds = await txn.query(
        'score_rounds',
        columns: ['id'],
        where: 'session_id = ?',
        whereArgs: [id],
      );
      for (final round in rounds) {
        await txn.delete(
          'score_entries',
          where: 'round_id = ?',
          whereArgs: [round['id']],
        );
      }
      await txn.delete(
        'score_rounds',
        where: 'session_id = ?',
        whereArgs: [id],
      );
      await txn.delete(
        'score_session_players',
        where: 'session_id = ?',
        whereArgs: [id],
      );
      await txn.delete('score_audit', where: 'session_id = ?', whereArgs: [id]);
      await txn.delete(
        'match_photos',
        where: 'session_id = ?',
        whereArgs: [id],
      );
      return txn.delete('score_sessions', where: 'id = ?', whereArgs: [id]);
    });
  }

  Future<void> _createExpansionTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS game_expansions (
        id TEXT PRIMARY KEY,
        game_id TEXT NOT NULL,
        name TEXT NOT NULL,
        description TEXT,
        is_owned INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL
      )
    ''');
    final columns = await db.rawQuery('PRAGMA table_info(game_expansions)');
    if (!columns.any((c) => c['name'] == 'is_owned')) {
      await db.execute(
        'ALTER TABLE game_expansions ADD COLUMN is_owned '
        'INTEGER NOT NULL DEFAULT 0',
      );
    }
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_game_expansions_game '
      'ON game_expansions(game_id)',
    );
  }

  Future<void> _createRulePresetTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS game_rules_custom (
        slug TEXT PRIMARY KEY,
        data TEXT NOT NULL,
        built_in INTEGER NOT NULL DEFAULT 0,
        updated_at INTEGER NOT NULL
      )
    ''');
  }

  Future<void> _createScoreAuditTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS score_audit (
        id TEXT PRIMARY KEY, session_id TEXT NOT NULL,
        changed_at INTEGER NOT NULL, field TEXT NOT NULL,
        before_value TEXT NOT NULL, after_value TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_score_audit_session '
      'ON score_audit(session_id, changed_at ASC)',
    );
  }

  @override
  Future<List<Map<String, dynamic>>> getScoreAudit(String sessionId) async {
    final db = await database;
    return db.query(
      'score_audit',
      where: 'session_id = ?',
      whereArgs: [sessionId],
      orderBy: 'changed_at ASC',
    );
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
    final db = await database;
    await db.transaction((txn) async {
      await txn.update(
        'score_sessions',
        session,
        where: 'id = ?',
        whereArgs: [sessionId],
      );
      final oldRounds = await txn.query(
        'score_rounds',
        columns: ['id'],
        where: 'session_id = ?',
        whereArgs: [sessionId],
      );
      for (final round in oldRounds) {
        await txn.delete(
          'score_entries',
          where: 'round_id = ?',
          whereArgs: [round['id']],
        );
      }
      await txn.delete(
        'score_rounds',
        where: 'session_id = ?',
        whereArgs: [sessionId],
      );
      await txn.delete(
        'score_session_players',
        where: 'session_id = ?',
        whereArgs: [sessionId],
      );
      for (final player in players) {
        await txn.insert('score_session_players', player);
      }
      for (final round in rounds) {
        await txn.insert('score_rounds', round);
      }
      for (final entry in entries) {
        await txn.insert('score_entries', entry);
      }
      for (final row in audit) {
        await txn.insert('score_audit', row);
      }
    });
  }

  @override
  Future<String> insertGameExpansion(Map<String, dynamic> expansion) async {
    final db = await database;
    await db.insert('game_expansions', expansion);
    return expansion['id'] as String;
  }

  @override
  Future<List<Map<String, dynamic>>> getGameExpansions(String gameId) async {
    final db = await database;
    return db.query(
      'game_expansions',
      where: 'game_id = ?',
      whereArgs: [gameId],
      orderBy: 'created_at ASC',
    );
  }

  @override
  Future<int> deleteGameExpansion(String id) async {
    final db = await database;
    return db.delete('game_expansions', where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<int> updateGameExpansion(Map<String, dynamic> expansion) async {
    final db = await database;
    return db.update(
      'game_expansions',
      expansion,
      where: 'id = ?',
      whereArgs: [expansion['id']],
    );
  }

  @override
  Future<void> upsertScoringPreset(Map<String, dynamic> preset) async {
    final db = await database;
    await db.insert(
      'game_rules_custom',
      preset,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<List<Map<String, dynamic>>> getScoringPresets() async {
    final db = await database;
    return db.query('game_rules_custom', orderBy: 'updated_at ASC');
  }

  @override
  Future<int> deleteScoringPreset(String slug) async {
    final db = await database;
    return db.delete('game_rules_custom', where: 'slug = ?', whereArgs: [slug]);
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
    // P2-13: SQLite cannot fold accents/locale variants, so match
    // in Dart ("Estratégia" is found by "Strategy"). Collections
    // are personal-sized; correctness beats the index here.
    final rows = await db.query('games', orderBy: 'created_at DESC');
    return rows
        .where((r) => sameCategory('${r['category'] ?? ''}', category))
        .toList();
  }

  @override
  Future<List<String>> getDistinctCategories() async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT DISTINCT category FROM games ORDER BY category ASC',
    );
    // P2-13: one chip per category, variants collapsed.
    return dedupeCategories(result.map((e) => e['category'] as String? ?? ''));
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
    // P0-04: cascade in one transaction.
    return db.transaction((txn) async {
      await txn.delete('play_records', where: 'game_id = ?', whereArgs: [id]);
      await txn.delete('game_loans', where: 'game_id = ?', whereArgs: [id]);
      await txn.delete('game_exits', where: 'game_id = ?', whereArgs: [id]);
      await txn.delete(
        'game_expansions',
        where: 'game_id = ?',
        whereArgs: [id],
      );
      return txn.delete('games', where: 'id = ?', whereArgs: [id]);
    });
  }

  @override
  Future<void> recordPlayAtomic(
    Map<String, dynamic> record,
    String gameId,
    Map<String, dynamic> updatedGame,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.insert('play_records', record);
      await txn.update(
        'games',
        updatedGame,
        where: 'id = ?',
        whereArgs: [gameId],
      );
    });
  }

  @override
  Future<int> deletePlayRecordAtomic(
    String recordId,
    String gameId,
    Map<String, dynamic> updatedGame,
  ) async {
    final db = await database;
    return db.transaction((txn) async {
      final removed = await txn.delete(
        'play_records',
        where: 'id = ?',
        whereArgs: [recordId],
      );
      if (removed > 0) {
        await txn.update(
          'games',
          updatedGame,
          where: 'id = ?',
          whereArgs: [gameId],
        );
      }
      return removed;
    });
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

  /// P1-04: one query for the whole history (no N+1 per game).
  @override
  Future<List<Map<String, dynamic>>> getAllPlayRecords() async {
    final db = await database;
    return await db.query('play_records', orderBy: 'played_at DESC');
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
  Future<int> updatePlayer(String id, Map<String, dynamic> player) async {
    final db = await database;
    // Only the roster row changes: score_session_players keeps its
    // name snapshot, so past matches are untouched.
    return await db.update('players', player, where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<Map<String, dynamic>> exportAllData() async {
    final db = await database;

    final games = await db.query('games');
    final wishlist = await db.query('wishlist');
    final players = await db.query('players');
    final playRecords = await db.query('play_records');
    final settings = await db.query('settings');
    final scoreSessions = await db.query('score_sessions');
    final scorePlayers = await db.query('score_session_players');
    final scoreRounds = await db.query('score_rounds');
    final scoreEntries = await db.query('score_entries');
    final scorePresets = await db.query('score_presets');
    final scoreAudit = await db.query('score_audit');
    final gameExpansions = await db.query('game_expansions');
    final gameRulesCustom = await db.query('game_rules_custom');
    final scheduledMatches = await db.query('scheduled_matches');
    final gameLoans = await db.query('game_loans');
    final matchPhotos = await db.query('match_photos');
    final gameExits = await db.query('game_exits');

    return {
      'games': games,
      'wishlist': wishlist,
      'players': players,
      'play_records': playRecords,
      'settings': settings,
      'score_sessions': scoreSessions,
      'score_session_players': scorePlayers,
      'score_rounds': scoreRounds,
      'score_entries': scoreEntries,
      'score_presets': scorePresets,
      'score_audit': scoreAudit,
      'game_expansions': gameExpansions,
      'game_rules_custom': gameRulesCustom,
      'scheduled_matches': scheduledMatches,
      'game_loans': gameLoans,
      'match_photos': matchPhotos,
      'game_exits': gameExits,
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
      await txn.delete('score_entries');
      await txn.delete('score_rounds');
      await txn.delete('score_session_players');
      await txn.delete('score_sessions');
      await txn.delete('score_presets');
      await txn.delete('score_audit');
      await txn.delete('game_expansions');
      await txn.delete('game_rules_custom');
      await txn.delete('scheduled_matches');
      await txn.delete('game_loans');
      await txn.delete('match_photos');
      await txn.delete('game_exits');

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

      // Same column filtering as games: a backup from a newer app
      // (unknown columns) or an older one (missing price columns,
      // which stay NULL) must import without crashing.
      Future<void> importFiltered(String table, Object? rows) async {
        if (rows == null) return;
        final columns = await txn.rawQuery('PRAGMA table_info($table)');
        final known = columns.map((c) => c['name'] as String).toSet();
        for (final entry in rows as List) {
          final row = Map<String, dynamic>.from(entry as Map)
            ..removeWhere((key, _) => !known.contains(key));
          await txn.insert(table, row);
        }
      }

      await importFiltered('wishlist', data['wishlist']);
      await importFiltered('players', data['players']);

      if (data['play_records'] != null) {
        final columns = await txn.rawQuery('PRAGMA table_info(play_records)');
        final known = columns.map((c) => c['name'] as String).toSet();
        for (final record in data['play_records'] as List) {
          final row = Map<String, dynamic>.from(record as Map)
            ..removeWhere((key, _) => !known.contains(key));
          await txn.insert('play_records', row);
        }
      }

      await importFiltered('settings', data['settings']);
      await importFiltered('score_sessions', data['score_sessions']);
      await importFiltered(
        'score_session_players',
        data['score_session_players'],
      );
      await importFiltered('score_rounds', data['score_rounds']);
      await importFiltered('score_entries', data['score_entries']);
      await importFiltered('score_presets', data['score_presets']);
      await importFiltered('score_audit', data['score_audit']);
      await importFiltered('game_expansions', data['game_expansions']);
      await importFiltered('game_rules_custom', data['game_rules_custom']);
      await importFiltered('scheduled_matches', data['scheduled_matches']);
      await importFiltered('game_loans', data['game_loans']);
      await importFiltered('match_photos', data['match_photos']);
      await importFiltered('game_exits', data['game_exits']);
    });
  }

  Future<void> _createMesaTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS scheduled_matches (
        id TEXT PRIMARY KEY, game_id TEXT, game_title TEXT NOT NULL,
        scheduled_at INTEGER NOT NULL,
        duration_minutes INTEGER NOT NULL DEFAULT 120,
        location TEXT, notes TEXT,
        player_ids TEXT, player_names TEXT,
        status TEXT NOT NULL DEFAULT 'scheduled', session_id TEXT,
        created_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS game_loans (
        id TEXT PRIMARY KEY, game_id TEXT NOT NULL,
        borrower_name TEXT NOT NULL, borrower_player_id TEXT,
        loaned_at INTEGER NOT NULL, returned_at INTEGER,
        description TEXT, created_at INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_game_loans_game '
      'ON game_loans(game_id, returned_at)',
    );
    await db.execute('''
      CREATE TABLE IF NOT EXISTS match_photos (
        id TEXT PRIMARY KEY, session_id TEXT NOT NULL,
        file_path TEXT NOT NULL, created_at INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_match_photos_session '
      'ON match_photos(session_id, created_at ASC)',
    );
    await db.execute('''
      CREATE TABLE IF NOT EXISTS game_exits (
        id TEXT PRIMARY KEY, game_id TEXT NOT NULL,
        kind TEXT NOT NULL DEFAULT 'sold', exited_at INTEGER NOT NULL,
        amount_cents INTEGER, description TEXT, returned_at INTEGER,
        created_at INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_game_exits_game '
      'ON game_exits(game_id, exited_at DESC)',
    );
  }

  @override
  Future<void> insertScheduledMatch(Map<String, dynamic> match) async {
    final db = await database;
    await db.insert('scheduled_matches', match);
  }

  @override
  Future<List<Map<String, dynamic>>> getScheduledMatches() async {
    final db = await database;
    return db.query('scheduled_matches', orderBy: 'scheduled_at ASC');
  }

  @override
  Future<int> updateScheduledMatch(
    String id,
    Map<String, dynamic> match,
  ) async {
    final db = await database;
    return db.update(
      'scheduled_matches',
      match,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  @override
  Future<int> deleteScheduledMatch(String id) async {
    final db = await database;
    return db.delete('scheduled_matches', where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<void> insertGameLoan(Map<String, dynamic> loan) async {
    final db = await database;
    await db.insert('game_loans', loan);
  }

  @override
  Future<List<Map<String, dynamic>>> getGameLoans({String? gameId}) async {
    final db = await database;
    return db.query(
      'game_loans',
      where: gameId == null ? null : 'game_id = ?',
      whereArgs: gameId == null ? null : [gameId],
      orderBy: 'loaned_at DESC',
    );
  }

  @override
  Future<int> updateGameLoan(String id, Map<String, dynamic> loan) async {
    final db = await database;
    return db.update('game_loans', loan, where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<int> deleteGameLoan(String id) async {
    final db = await database;
    return db.delete('game_loans', where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<void> insertMatchPhoto(Map<String, dynamic> photo) async {
    final db = await database;
    await db.insert('match_photos', photo);
  }

  @override
  Future<List<Map<String, dynamic>>> getMatchPhotos(String sessionId) async {
    final db = await database;
    return db.query(
      'match_photos',
      where: 'session_id = ?',
      whereArgs: [sessionId],
      orderBy: 'created_at ASC',
    );
  }

  @override
  Future<int> deleteMatchPhoto(String id) async {
    final db = await database;
    return db.delete('match_photos', where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<void> insertGameExit(Map<String, dynamic> exit) async {
    final db = await database;
    await db.insert('game_exits', exit);
  }

  @override
  Future<List<Map<String, dynamic>>> getGameExits({String? gameId}) async {
    final db = await database;
    return db.query(
      'game_exits',
      where: gameId == null ? null : 'game_id = ?',
      whereArgs: gameId == null ? null : [gameId],
      orderBy: 'exited_at DESC',
    );
  }

  @override
  Future<int> updateGameExit(String id, Map<String, dynamic> exit) async {
    final db = await database;
    return db.update('game_exits', exit, where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<int> deleteGameExit(String id) async {
    final db = await database;
    return db.delete('game_exits', where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<void> close() async {
    final db = _database;
    _database = null;
    _databaseFuture = null;
    await db?.close();
  }
}
