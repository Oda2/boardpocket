import '../database/database_helper.dart';
import '../database/database_interface.dart';
import '../models/game.dart';
import '../models/game_expansion.dart';
import '../models/play_record.dart';

import 'package:uuid/uuid.dart';

import 'interfaces/game_repository_interface.dart';

class GameRepository
    implements
        IGameRepository,
        PlayHistoryRepository,
        BatchPlayHistoryRepository,
        BatchCreateRepository,
        TrackedPlayRepository,
        GameExpansionRepository {
  final DatabaseInterface _db;

  GameRepository({DatabaseInterface? databaseHelper})
    : _db = databaseHelper ?? DatabaseHelper.instance;

  @override
  Future<Game> create(Game game) async {
    await _db.insertGame(game.toMap());
    return game;
  }

  /// P1-17: inserts every game; the provider reloads only once
  /// after this returns (previously one full reload per game).
  @override
  Future<void> createAll(List<Game> games) async {
    for (final game in games) {
      await _db.insertGame(game.toMap());
    }
  }

  @override
  Future<List<Game>> getAll() async {
    final maps = await _db.getAllGames();
    return maps.map((map) => Game.fromMap(map)).toList();
  }

  @override
  Future<List<Game>> search(String query) async {
    final maps = await _db.searchGames(query);
    return maps.map((map) => Game.fromMap(map)).toList();
  }

  @override
  Future<List<Game>> getByCategory(String category) async {
    final maps = await _db.getGamesByCategory(category);
    return maps.map((map) => Game.fromMap(map)).toList();
  }

  @override
  Future<List<String>> getCategories() async {
    return await _db.getDistinctCategories();
  }

  @override
  Future<Game?> getById(String id) async {
    final map = await _db.getGameById(id);
    return map != null ? Game.fromMap(map) : null;
  }

  @override
  Future<void> update(Game game) async {
    final updatedGame = game.copyWith(updatedAt: DateTime.now());
    await _db.updateGame(game.id, updatedGame.toMap());
  }

  @override
  Future<void> delete(String id) async {
    await _db.deleteGame(id);
  }

  @override
  Future<void> recordPlay(String id, bool won, {int? durationMs}) async {
    await recordTrackedPlay(id, won, durationMs: durationMs);
  }

  /// Records a play for [id]. When [won] is null the play still counts
  /// toward totalPlays and lastPlayed, but is stored as a neutral
  /// history entry that leaves wins/losses untouched.
  @override
  Future<Game?> recordTrackedPlay(
    String id,
    bool? won, {
    int? durationMs,
  }) async {
    final game = await getById(id);
    if (game == null) return null;
    final now = DateTime.now();
    final updated = won == null
        ? game.copyWith(
            totalPlays: game.totalPlays + 1,
            lastPlayed: now,
            updatedAt: now,
          )
        : (won ? game.recordWin() : game.recordLoss()).copyWith(
            lastPlayed: now,
            updatedAt: now,
          );
    final record = PlayRecord(
      id: const Uuid().v4(),
      gameId: id,
      won: won ?? false,
      playedAt: now,
      durationMs: durationMs,
      outcomeRecorded: won != null,
    ).toMap();
    // P0-04: history row + counters atomically when supported.
    if (_db is PlayTransactionStore) {
      await (_db as PlayTransactionStore).recordPlayAtomic(
        record,
        id,
        updated.toMap(),
      );
    } else {
      if (_db is PlayRecordStore) {
        await (_db as PlayRecordStore).insertPlayRecord(record);
      }
      await update(updated);
    }
    return updated;
  }

  @override
  Future<List<PlayRecord>> getPlayHistory(String gameId) async {
    if (_db is! PlayRecordStore) return const [];
    final maps = await (_db as PlayRecordStore).getPlayRecords(gameId);
    return maps.map(PlayRecord.fromMap).toList();
  }

  /// P1-04: one batch query instead of one per played game.
  @override
  Future<List<PlayRecord>> getAllPlayHistory() async {
    if (_db is! PlayRecordBatchStore) return const [];
    final maps = await (_db as PlayRecordBatchStore).getAllPlayRecords();
    return maps.map(PlayRecord.fromMap).toList();
  }

  @override
  Future<void> deletePlayRecord(String gameId, PlayRecord record) async {
    final game = await getById(gameId);
    if (game == null) return;
    if (_db is! PlayRecordStore) return;
    final wins = record.outcomeRecorded && record.won && game.wins > 0
        ? game.wins - 1
        : game.wins;
    final losses = record.outcomeRecorded && !record.won && game.losses > 0
        ? game.losses - 1
        : game.losses;
    final total = game.totalPlays > 0 ? game.totalPlays - 1 : 0;
    final remaining = (await getPlayHistory(gameId))
        .where((r) => r.id != record.id)
        .toList();
    DateTime? lastPlayed;
    if (total == 0) {
      lastPlayed = null;
    } else if (remaining.isNotEmpty &&
        (game.lastPlayed == null ||
            !record.playedAt.isBefore(game.lastPlayed!))) {
      lastPlayed = remaining.first.playedAt;
    } else {
      // Legacy plays (before dated history) keep their lastPlayed.
      lastPlayed = game.lastPlayed;
    }
    final updated = game.copyWith(
      wins: wins,
      losses: losses,
      totalPlays: total,
      winRate: game.calculateWinRateWith(wins, losses),
      lastPlayed: lastPlayed,
      updatedAt: DateTime.now(),
    );
    // P0-04: delete + counter recalculation atomically.
    if (_db is PlayTransactionStore) {
      await (_db as PlayTransactionStore).deletePlayRecordAtomic(
        record.id,
        gameId,
        updated.toMap(),
      );
    } else {
      final removed = await (_db as PlayRecordStore).deletePlayRecord(
        record.id,
      );
      if (removed > 0) await update(updated);
    }
  }

  @override
  Future<GameExpansion> createExpansion(GameExpansion expansion) async {
    if (_db is GameExpansionStore) {
      await (_db as GameExpansionStore).insertGameExpansion(expansion.toMap());
    }
    return expansion;
  }

  @override
  Future<List<GameExpansion>> getExpansions(String gameId) async {
    if (_db is! GameExpansionStore) return const [];
    final maps = await (_db as GameExpansionStore).getGameExpansions(gameId);
    return maps.map(GameExpansion.fromMap).toList();
  }

  @override
  Future<void> deleteExpansion(String id) async {
    if (_db is GameExpansionStore) {
      await (_db as GameExpansionStore).deleteGameExpansion(id);
    }
  }

  @override
  Future<void> updateExpansion(GameExpansion expansion) async {
    if (_db is GameExpansionStore) {
      await (_db as GameExpansionStore).updateGameExpansion(expansion.toMap());
    }
  }
}
