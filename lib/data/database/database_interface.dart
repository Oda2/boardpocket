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

/// Optional capability: updating a registered person (rename /
/// owner flag) without touching score history snapshots. Separate
/// from [DatabaseInterface] so existing implementations and test
/// doubles keep compiling; real databases implement both.
abstract class PlayerUpdateStore {
  Future<int> updatePlayer(String id, Map<String, dynamic> player);
}

/// Score keeping storage (schema v9).
abstract class ScoreStore {
  Future<void> insertScoreSession(
    Map<String, dynamic> session,
    List<Map<String, dynamic>> players,
  );
  Future<List<Map<String, dynamic>>> getScoreSessions({String? status});
  Future<Map<String, dynamic>?> getScoreSession(String id);
  Future<List<Map<String, dynamic>>> getScoreSessionPlayers(String sessionId);
  Future<List<Map<String, dynamic>>> getScoreRounds(String sessionId);
  Future<List<Map<String, dynamic>>> getScoreEntries(String sessionId);
  Future<void> insertScoreRound(
    Map<String, dynamic> round,
    List<Map<String, dynamic>> entries,
  );
  Future<int> deleteLastScoreRound(String sessionId);
  Future<void> updateScoreSession(
    String id,
    Map<String, dynamic> session,
    List<Map<String, dynamic>> players,
  );
  Future<int> deleteScoreSession(String id);
}

/// Optional capability (schema v13): match corrections with audit.
/// Replaces a session's players/rounds/entries and appends audit
/// rows in ONE atomic operation, so an edit never lands half-applied
/// or without its before -> after record.
abstract class ScoreEditStore {
  Future<List<Map<String, dynamic>>> getScoreAudit(String sessionId);
  Future<void> applyScoreEdit(
    String sessionId,
    Map<String, dynamic> session,
    List<Map<String, dynamic>> players,
    List<Map<String, dynamic>> rounds,
    List<Map<String, dynamic>> entries,
    List<Map<String, dynamic>> audit,
  );
}

/// Optional capability (schema v16): expansions linked to a game
/// (relationship table `game_expansions`). Separate from
/// [DatabaseInterface] so small test doubles keep compiling.
abstract class GameExpansionStore {
  Future<String> insertGameExpansion(Map<String, dynamic> expansion);
  Future<List<Map<String, dynamic>>> getGameExpansions(String gameId);
  Future<int> deleteGameExpansion(String id);
  Future<int> updateGameExpansion(Map<String, dynamic> expansion);
}

/// Optional capability (schema v16): user-saved scoring presets
/// (`game_rules_custom` table). Built-in presets come from the bundled
/// asset + catalog migration overlay; this table stores user rows.
abstract class ScoringPresetStore {
  Future<void> upsertScoringPreset(Map<String, dynamic> preset);
  Future<List<Map<String, dynamic>>> getScoringPresets();
  Future<int> deleteScoringPreset(String slug);
}

/// Optional capability (schema v18): scheduled matches, game loans
/// and match photos. Separate from [DatabaseInterface] so small test
/// doubles keep compiling; real databases implement it too.
abstract class MesaStore {
  Future<void> insertScheduledMatch(Map<String, dynamic> match);
  Future<List<Map<String, dynamic>>> getScheduledMatches();
  Future<int> updateScheduledMatch(String id, Map<String, dynamic> match);
  Future<int> deleteScheduledMatch(String id);

  Future<void> insertGameLoan(Map<String, dynamic> loan);
  Future<List<Map<String, dynamic>>> getGameLoans({String? gameId});
  Future<int> updateGameLoan(String id, Map<String, dynamic> loan);
  Future<int> deleteGameLoan(String id);

  Future<void> insertMatchPhoto(Map<String, dynamic> photo);
  Future<List<Map<String, dynamic>>> getMatchPhotos(String sessionId);
  Future<int> deleteMatchPhoto(String id);

  Future<void> insertGameExit(Map<String, dynamic> exit);
  Future<List<Map<String, dynamic>>> getGameExits({String? gameId});
  Future<int> updateGameExit(String id, Map<String, dynamic> exit);
  Future<int> deleteGameExit(String id);
}
