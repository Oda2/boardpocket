abstract class DatabaseInterface {
  Future<String> getDatabasePath();
  Future<String> insertGame(Map<String, dynamic> game);
  Future<List<Map<String, dynamic>>> getAllGames();
  Future<List<Map<String, dynamic>>> searchGames(String query);
  Future<List<Map<String, dynamic>>> getGamesByCategory(String category);
  Future<List<String>> getDistinctCategories();
  Future<Map<String, dynamic>?> getGameById(String id);
  Future<int> updateGame(String id, Map<String, dynamic> game);
  Future<int> deleteGame(String id);

  Future<String> insertWishlistItem(Map<String, dynamic> item);
  Future<List<Map<String, dynamic>>> getAllWishlistItems();
  Future<int> updateWishlistItem(String id, Map<String, dynamic> item);
  Future<int> deleteWishlistItem(String id);

  Future<String> insertPlayer(Map<String, dynamic> player);
  Future<List<Map<String, dynamic>>> getAllPlayers();
  Future<int> deletePlayer(String id);

  Future<Map<String, dynamic>> exportAllData();
  Future<void> importAllData(Map<String, dynamic> data);

  Future<void> close();
}

/// Optional capability: dated play history storage (schema v6).
/// Separate from [DatabaseInterface] so existing implementations and
/// test doubles keep compiling; real databases implement both.
abstract class PlayRecordStore {
  Future<String> insertPlayRecord(Map<String, dynamic> record);
  Future<List<Map<String, dynamic>>> getPlayRecords(String gameId);
  Future<int> deletePlayRecord(String id);
}

/// Optional capability (P1-04): every play record in ONE query, so
/// loading the collection is not N+1 `getPlayRecords` calls.
abstract class PlayRecordBatchStore {
  /// All play records, newest first.
  Future<List<Map<String, dynamic>>> getAllPlayRecords();
}

/// Optional capability: play history + game counters in ONE atomic
/// operation (P0-04). A failure midway must leave neither an orphan
/// play record nor diverged counters.
abstract class PlayTransactionStore {
  Future<void> recordPlayAtomic(
    Map<String, dynamic> record,
    String gameId,
    Map<String, dynamic> updatedGame,
  );
  Future<int> deletePlayRecordAtomic(
    String recordId,
    String gameId,
    Map<String, dynamic> updatedGame,
  );
}
