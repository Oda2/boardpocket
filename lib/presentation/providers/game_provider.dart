import 'package:flutter/material.dart';

import '../../data/models/models.dart';
import '../../core/utils/category_normalize.dart';
import '../../data/repositories/interfaces/game_repository_interface.dart';
import 'recent_by_day.dart';

export 'recent_by_day.dart';

/// How the collection grid is ordered. [recent] is the default and
/// matches the "Mais recentes" pill in the approved mockup.
enum GameSort { recent, name, mostPlayed, complexity }

class GameProvider extends ChangeNotifier {
  /// Sentinel for "no category filter". Kept as the literal 'All' for
  /// backwards compatibility; the UI maps it to the localized label
  /// (previously the localized 'Todos' was stored and filtered the
  /// collection down to nothing in pt/es).
  static const String allCategories = 'All';

  final IGameRepository _repository;

  GameProvider({required IGameRepository repository})
    : _repository = repository;

  List<Game> _games = [];
  List<PlayRecord> _playRecords = [];
  List<String> _categories = [];
  String _selectedCategory = allCategories;
  GameSort _sort = GameSort.recent;
  String _searchQuery = '';
  bool _isLoading = false;
  Object? _error;

  /// P1-02: each load bumps the generation; a slower older load
  /// finishing later must not overwrite newer state, and nothing
  /// notifies after dispose.
  int _loadGeneration = 0;
  bool _disposed = false;

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _loadGeneration++;
    super.dispose();
  }

  List<Game> get games => _games;
  List<String> get categories => _categories;
  String get selectedCategory => _selectedCategory;
  String get searchQuery => _searchQuery;
  bool get isLoading => _isLoading;
  Object? get error => _error;
  GameSort get sort => _sort;

  /// True when a search query or a category filter is narrowing the grid.
  bool get hasActiveFilter =>
      _searchQuery.isNotEmpty || _selectedCategory != allCategories;

  /// Total recorded plays across the whole collection (header counter).
  int get totalPlays => _games.fold(0, (sum, g) => sum + g.totalPlays);

  /// Most recently played games, newest first (max [limit]).
  List<Game> recentlyPlayed({int limit = 5}) {
    final played = _games.where((g) => g.lastPlayed != null).toList()
      ..sort((a, b) => b.lastPlayed!.compareTo(a.lastPlayed!));
    return played.take(limit).toList();
  }

  /// Recently played grouped by calendar day (Hoje, Ontem, dates),
  /// one aggregated entry per game per day, newest day first.
  List<RecentDayGroup> get recentByDay =>
      groupRecentByDay(_games, _playRecords);

  List<Game> get filteredGames {
    var filtered = _games;

    if (_selectedCategory != allCategories) {
      // P2-13: match by normalized category, so a chip for
      // "Strategy" also shows games stored as "Estratégia"/"strategy".
      filtered = filtered
          .where((g) => sameCategory(g.category, _selectedCategory))
          .toList();
    }

    if (_searchQuery.isNotEmpty) {
      filtered = filtered
          .where(
            (g) => g.title.toLowerCase().contains(_searchQuery.toLowerCase()),
          )
          .toList();
    }

    return _sorted(filtered);
  }

  List<Game> _sorted(List<Game> games) {
    final sorted = [...games];
    switch (_sort) {
      case GameSort.recent:
        // Last played first; never-played games fall back to newest added.
        sorted.sort((a, b) {
          final byPlayed = (b.lastPlayed ?? DateTime(0)).compareTo(
            a.lastPlayed ?? DateTime(0),
          );
          return byPlayed != 0 ? byPlayed : b.createdAt.compareTo(a.createdAt);
        });
      case GameSort.name:
        sorted.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
      case GameSort.mostPlayed:
        sorted.sort((a, b) => b.totalPlays.compareTo(a.totalPlays));
      case GameSort.complexity:
        // Lightest first; unknown complexity goes last.
        sorted.sort(
          (a, b) => (a.complexity ?? double.infinity).compareTo(
            b.complexity ?? double.infinity,
          ),
        );
    }
    return sorted;
  }

  void setSort(GameSort sort) {
    _sort = sort;
    notifyListeners();
  }

  void clearFilters() {
    _selectedCategory = allCategories;
    _searchQuery = '';
    notifyListeners();
  }

  Future<void> loadGames() async {
    final generation = ++_loadGeneration;
    bool stale() => _disposed || generation != _loadGeneration;
    _isLoading = true;
    _error = null;
    _safeNotify();
    try {
      final games = await _repository.getAll();
      if (stale()) return;
      final records = await _loadPlayRecords(games);
      if (stale()) return;
      final categories = await _repository.getCategories();
      if (stale()) return;
      _games = games;
      _playRecords = records;
      // P1-15: '' is the neutral "no category" value (catalog
      // games); it must not become an empty filter chip.
      // P2-13: case/accent/locale variants collapse to one chip.
      _categories = dedupeCategories(categories);
    } catch (e) {
      if (!stale()) _error = e;
    } finally {
      if (!stale()) {
        _isLoading = false;
        _safeNotify();
      }
    }
  }

  Future<List<PlayRecord>> _loadPlayRecords(List<Game> games) async {
    // P1-04: one batch query when the repository supports it.
    if (_repository is BatchPlayHistoryRepository) {
      final playedIds = {
        for (final g in games)
          if (g.lastPlayed != null) g.id,
      };
      final all = await (_repository as BatchPlayHistoryRepository)
          .getAllPlayHistory();
      return all.where((r) => playedIds.contains(r.gameId)).toList();
    }
    if (_repository is! PlayHistoryRepository) return const [];
    final repo = _repository as PlayHistoryRepository;
    final histories = await Future.wait(
      games
          .where((g) => g.lastPlayed != null)
          .map((g) => repo.getPlayHistory(g.id)),
    );
    return [for (final h in histories) ...h];
  }

  Future<void> addGame(Game game) async {
    await _repository.create(game);
    await loadGames();
  }

  /// P1-17: batch add with a single reload at the end. Looping
  /// [addGame] reloaded the whole collection (games + history +
  /// categories) per item, making multi-select O(n²).
  Future<void> addGames(List<Game> games) async {
    if (games.isEmpty) return;
    if (_repository is BatchCreateRepository) {
      await (_repository as BatchCreateRepository).createAll(games);
    } else {
      for (final game in games) {
        await _repository.create(game);
      }
    }
    await loadGames();
  }

  Future<void> deleteGame(String id) async {
    await _repository.delete(id);
    await loadGames();
  }

  void setCategory(String category) {
    // P2-13: store the canonical representative (the 'All'
    // sentinel passes through untouched) so the selected chip
    // always matches an item in [categories].
    _selectedCategory = category == allCategories
        ? category
        : canonicalCategory(category);
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  Future<Game?> getGameById(String id) async {
    return await _repository.getById(id);
  }

  Future<void> recordPlay(String id, bool won, {int? durationMs}) async {
    await _repository.recordPlay(id, won, durationMs: durationMs);
    await loadGames();
  }

  Future<List<PlayRecord>> getPlayHistory(String gameId) async =>
      _repository is PlayHistoryRepository
      ? (_repository as PlayHistoryRepository).getPlayHistory(gameId)
      : const [];

  Future<void> deletePlayRecord(String gameId, PlayRecord record) async {
    if (_repository is PlayHistoryRepository) {
      await (_repository as PlayHistoryRepository).deletePlayRecord(
        gameId,
        record,
      );
    }
    await loadGames();
  }

  Future<void> updateGame(Game game) async {
    await _repository.update(game);
    await loadGames();
  }
}
