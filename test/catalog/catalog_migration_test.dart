import 'package:boardpocket/data/database/native_database.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('v4 -> v5 adds catalog columns and keeps existing games', () async {
    // Own file: sharing boardpocket.db races the database_helper
    // suite, which runs in parallel against the same path.
    final path = join(await getDatabasesPath(), 'catalog_migration.db');
    await deleteDatabase(path);

    // Recreate a v4 database with one pre-catalog game.
    final old = await openDatabase(
      path,
      version: 4,
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE games (
            id TEXT PRIMARY KEY, title TEXT NOT NULL, image_path TEXT,
            players TEXT NOT NULL, time TEXT NOT NULL,
            category TEXT NOT NULL, min_players INTEGER,
            max_players INTEGER, play_time INTEGER,
            last_session_ms INTEGER, complexity REAL,
            total_plays INTEGER DEFAULT 0, wins INTEGER DEFAULT 0,
            losses INTEGER DEFAULT 0, win_rate REAL DEFAULT 0.0,
            last_played INTEGER, created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
        await db.execute(
          'CREATE TABLE wishlist (id TEXT PRIMARY KEY, title TEXT, '
          'created_at INTEGER)',
        );
        await db.execute(
          'CREATE TABLE players (id TEXT PRIMARY KEY, name TEXT, '
          'created_at INTEGER)',
        );
        await db.execute(
          'CREATE TABLE settings (key TEXT PRIMARY KEY, value TEXT)',
        );
      },
    );
    await old.insert('games', {
      'id': 'old-game',
      'title': 'Catan',
      'players': '3-4',
      'time': '60m',
      'category': 'Strategy',
      'created_at': 1,
      'updated_at': 1,
    });
    await old.close();

    final native = NativeDatabase(dbName: 'catalog_migration.db');
    final db = await native.database;
    final columns = await db.rawQuery('PRAGMA table_info(games)');
    final names = columns.map((c) => c['name']).toSet();
    expect(
      names,
      containsAll(['catalog_slug', 'description', 'rules_markdown']),
    );

    final rows = await db.query('games');
    expect(rows.single['title'], 'Catan');
    expect(rows.single['catalog_slug'], isNull);

    // New catalog fields round-trip, and an old-style backup row
    // (without catalog keys) still imports.
    final now = DateTime(2026, 12, 18);
    final game = Game(
      id: 'catalog-game',
      title: '10 Days in Europe',
      players: '2-4',
      time: '20-30 min',
      category: 'Family',
      catalogSlug: '10-days-in-europe',
      description: '{"en":"Route game."}',
      rulesMarkdown: '{"en":"## Setup"}',
      createdAt: now,
      updatedAt: now,
    );
    await native.insertGame(game.toMap());
    final loaded = await native.getGameById('catalog-game');
    expect(loaded?['catalog_slug'], '10-days-in-europe');

    await native.importAllData({
      'games': [
        {
          'id': 'backup-game',
          'title': 'Azul',
          'players': '2-4',
          'time': '45m',
          'category': 'Abstract',
          'created_at': 2,
          'updated_at': 2,
          'unknown_future_column': 'ignored',
        },
      ],
      'wishlist': [],
      'players': [],
      'settings': [],
    });
    final imported = await native.getAllGames();
    expect(imported.single['title'], 'Azul');
    expect(imported.single['catalog_slug'], isNull);

    await db.close();
    await deleteDatabase(path);
  });
}
