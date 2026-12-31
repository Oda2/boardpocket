import '../../models/game.dart';
import '../../models/game_expansion.dart';
import '../../models/play_record.dart';

abstract class IGameRepository {
  Future<Game> create(Game game);
  Future<List<Game>> getAll();
  Future<List<Game>> search(String query);
  Future<List<Game>> getByCategory(String category);
  Future<List<String>> getCategories();
  Future<Game?> getById(String id);
  Future<void> update(Game game);
  Future<void> delete(String id);
  Future<void> recordPlay(String id, bool won, {int? durationMs});
}

/// Optional capability: dated play history. Separate from
/// [IGameRepository] so existing implementations/test doubles keep
/// compiling; the real repository implements both.
abstract class PlayHistoryRepository {
  /// Dated play history, newest first.
  Future<List<PlayRecord>> getPlayHistory(String gameId);

  /// Removes one play and fixes the game counters.
  Future<void> deletePlayRecord(String gameId, PlayRecord record);
}

/// Optional capability (P1-17): create many games in one call so the
/// provider reloads once instead of per item. Separate from
/// [IGameRepository] so existing implementations/test doubles keep
/// compiling; the real repository implements it.
abstract class BatchCreateRepository {
  Future<void> createAll(List<Game> games);
}

/// Optional capability (P1-04): whole dated history in one query.
abstract class BatchPlayHistoryRepository {
  /// Every play record, newest first.
  Future<List<PlayRecord>> getAllPlayHistory();
}

/// Optional capability: record a play whose win/loss may be unknown.
/// Score matches without an owner player still count as plays, but
/// neutral outcomes do not alter wins/losses or win rate.
abstract class TrackedPlayRepository {
  Future<Game?> recordTrackedPlay(String id, bool? won, {int? durationMs});
}

/// Optional capability (schema v16): expansions linked to a game.
abstract class GameExpansionRepository {
  Future<GameExpansion> createExpansion(GameExpansion expansion);
  Future<List<GameExpansion>> getExpansions(String gameId);
  Future<void> deleteExpansion(String id);
  Future<void> updateExpansion(GameExpansion expansion);
}
