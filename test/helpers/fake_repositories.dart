import 'package:material_ui/material_ui.dart';

/// In-memory fake repositories for tests.
///
/// These used to live in lib/core/di/dependency_injection.dart; they moved
/// here in etapa 6 so production code ships no test doubles.
import 'package:boardpocket/core/utils/category_normalize.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/models/player.dart';
import 'package:boardpocket/data/models/play_record.dart';
import 'package:boardpocket/data/models/wishlist_item.dart';
import 'package:boardpocket/data/repositories/interfaces/game_repository_interface.dart';
import 'package:boardpocket/data/repositories/interfaces/player_repository_interface.dart';
import 'package:boardpocket/data/repositories/interfaces/wishlist_repository_interface.dart';
import 'package:boardpocket/data/repositories/settings_repository.dart';

class MockGameRepository implements IGameRepository, TrackedPlayRepository {
  final List<Game> _games = [];
  final List<PlayRecord> playRecords = [];

  @override
  Future<Game> create(Game game) async {
    _games.add(game);
    return game;
  }

  @override
  Future<List<Game>> getAll() async => List.from(_games);

  @override
  Future<List<Game>> search(String query) async {
    return _games
        .where((g) => g.title.toLowerCase().contains(query.toLowerCase()))
        .toList();
  }

  @override
  Future<List<Game>> getByCategory(String category) async {
    // Mirrors the real databases (P2-13 normalized matching).
    return _games.where((g) => sameCategory(g.category, category)).toList();
  }

  @override
  Future<List<String>> getCategories() async {
    return dedupeCategories(_games.map((g) => g.category));
  }

  @override
  Future<Game?> getById(String id) async {
    try {
      return _games.firstWhere((g) => g.id == id);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> update(Game game) async {
    final index = _games.indexWhere((g) => g.id == game.id);
    if (index >= 0) _games[index] = game;
  }

  @override
  Future<void> delete(String id) async {
    _games.removeWhere((g) => g.id == id);
  }

  @override
  Future<void> recordPlay(String id, bool won, {int? durationMs}) async {
    await recordTrackedPlay(id, won, durationMs: durationMs);
  }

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
        ? game.copyWith(totalPlays: game.totalPlays + 1, lastPlayed: now)
        : (won ? game.recordWin() : game.recordLoss());
    await update(updated);
    playRecords.add(
      PlayRecord(
        id: 'play-${playRecords.length}',
        gameId: id,
        won: won ?? false,
        playedAt: now,
        durationMs: durationMs,
        outcomeRecorded: won != null,
      ),
    );
    return updated;
  }
}

class MockWishlistRepository implements IWishlistRepository {
  final List<WishlistItem> _items = [];

  @override
  Future<WishlistItem> create(WishlistItem item) async {
    _items.add(item);
    return item;
  }

  @override
  Future<List<WishlistItem>> getAll() async => List.from(_items);

  @override
  Future<WishlistItem?> getById(String id) async {
    try {
      return _items.firstWhere((i) => i.id == id);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> update(WishlistItem item) async {
    final index = _items.indexWhere((i) => i.id == item.id);
    if (index >= 0) _items[index] = item;
  }

  @override
  Future<void> delete(String id) async {
    _items.removeWhere((i) => i.id == id);
  }
}

class MockPlayerRepository implements IPlayerRepository {
  final List<Player> _players = [];

  @override
  Future<Player> create(Player player) async {
    _players.add(player);
    return player;
  }

  @override
  Future<List<Player>> getAll() async => List.from(_players);

  @override
  Future<void> delete(String id) async {
    _players.removeWhere((p) => p.id == id);
  }
}

class MockSettingsRepository implements SettingsRepository {
  bool _isDarkMode = true;
  String _language = 'en';
  String userName = '';
  String ludopediaToken = '';

  @override
  Future<ThemeMode> getThemeMode() async =>
      _isDarkMode ? ThemeMode.dark : ThemeMode.light;

  @override
  Future<void> setThemeMode(ThemeMode value) async {
    _isDarkMode = value == ThemeMode.dark;
  }

  @override
  Future<bool> getDarkMode() async => _isDarkMode;

  @override
  Future<void> setDarkMode(bool value) async {
    _isDarkMode = value;
  }

  @override
  Future<String> getLanguage() async => _language;

  @override
  Future<void> setLanguage(String value) async {
    _language = value;
  }

  @override
  Future<String> getUserName() async => userName;
  @override
  Future<void> setUserName(String value) async => userName = value.trim();
  @override
  Future<String> getLudopediaToken() async => ludopediaToken;
  @override
  Future<void> setLudopediaToken(String value) async =>
      ludopediaToken = value.trim();

  bool ludopediaPlaySyncEnabled = false;
  @override
  Future<bool> getLudopediaPlaySyncEnabled() async => ludopediaPlaySyncEnabled;
  @override
  Future<void> setLudopediaPlaySyncEnabled(bool value) async =>
      ludopediaPlaySyncEnabled = value;
}
