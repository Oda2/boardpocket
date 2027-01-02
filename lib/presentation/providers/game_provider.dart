import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../data/models/models.dart';
import '../../core/utils/category_normalize.dart';
import '../../data/repositories/interfaces/game_repository_interface.dart';
import '../../data/repositories/mesa_repository.dart';
import '../../data/services/cover_storage_service.dart';
import '../../data/services/game_expansions_seed.dart';
import '../../data/services/ludopedia_play_sync_service.dart';
import '../../data/services/ludopedia_service.dart';
import '../../data/services/ludopedia_sync_service.dart';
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

  /// Sentinel category for games that belong to friends ("De
  /// amigos"): tracked and playable, never part of the shelf count.
  static const String friendsCategory = '__friends__';

  /// Sentinel category for owned games currently on loan
  /// ("Emprestado"): still on the shelf count, ribbon on the cover.
  static const String loanedCategory = '__loaned__';

  /// Sentinel category for games the user used to own ("Já tive"):
  /// sold/donated, preserved for history, outside the shelf count.
  static const String formerCategory = '__former__';

  final IGameRepository _repository;
  final LudopediaPlaySyncService? playSyncService;
  final CoverStorageService _coverStorage;

  final MesaRepository? mesaRepository;

  GameProvider({
    required this._repository,
    this.playSyncService,
    this.mesaRepository,
    CoverStorageService? coverStorageService,
  }) : _coverStorage = coverStorageService ?? CoverStorageService();

  LudopediaPlaySyncResult? _lastPlaySyncResult;
  Future<void>? _pendingPlaySync;

  /// Last play-sharing outcome (or null before any play). Useful for
  /// diagnostics and tests; never blocks local play recording.
  LudopediaPlaySyncResult? get lastLudopediaPlaySyncResult =>
      _lastPlaySyncResult;

  /// The in-flight background play sync, when one was queued.
  Future<void>? get pendingLudopediaPlaySync => _pendingPlaySync;

  /// Owned collection only; [_allGames] also includes games tracked
  /// from the score keeper without adding them to the collection.
  List<Game> _games = [];
  List<Game> _allGames = [];
  List<PlayRecord> _playRecords = [];
  static int _trackedSequence = 0;
  static int _expansionSequence = 0;
  List<String> _categories = [];
  String _selectedCategory = allCategories;
  GameSort _sort = GameSort.recent;
  String _searchQuery = '';
  int? _playerCount;
  int? _maxMinutes;
  bool _neverPlayedOnly = false;
  bool _recentlyAddedOnly = false;
  double? _maxComplexity;
  int? _notPlayedMonths;
  bool _onlyOwned = true;
  String? _friendOwner;
  Set<String> _loanedGameIds = {};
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

  /// The user's owned collection.
  List<Game> get games => _games;

  /// Every tracked game, owned or played outside the collection.
  List<Game> get allGames => _allGames;

  /// Dated play history loaded for the tracked games, newest first.
  List<PlayRecord> get playRecords => List.unmodifiable(_playRecords);

  /// Games played/registered through the score keeper that are not
  /// part of the collection, newest played first.
  /// Owned games with an active loan.
  List<Game> get loanedGames =>
      _games.where((g) => _loanedGameIds.contains(g.id)).toList();

  Set<String> get loanedGameIds => Set.unmodifiable(_loanedGameIds);
  bool isLoaned(String gameId) => _loanedGameIds.contains(gameId);

  /// Games the user used to own ("Já tive"), newest exit first by
  /// updated_at as a proxy until the exit row is loaded in detail.
  List<Game> get formerGames {
    final former = _allGames.where((g) => g.isFormer).toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return former;
  }

  List<Game> get outsideCollectionGames {
    final tracked = _allGames.where((g) => !g.isOwned && !g.isFormer).toList()
      ..sort((a, b) {
        final byPlayed = (b.lastPlayed ?? DateTime(0)).compareTo(
          a.lastPlayed ?? DateTime(0),
        );
        return byPlayed != 0 ? byPlayed : b.createdAt.compareTo(a.createdAt);
      });
    return tracked;
  }

  List<String> get categories => _categories;
  String get selectedCategory => _selectedCategory;
  String get searchQuery => _searchQuery;
  bool get isLoading => _isLoading;
  Object? get error => _error;
  GameSort get sort => _sort;
  int? get playerCount => _playerCount;
  int? get maxMinutes => _maxMinutes;
  bool get neverPlayedOnly => _neverPlayedOnly;
  bool get recentlyAddedOnly => _recentlyAddedOnly;
  double? get maxComplexity => _maxComplexity;
  int? get notPlayedMonths => _notPlayedMonths;
  bool get onlyOwned => _onlyOwned;
  String? get friendOwner => _friendOwner;

  /// Distinct owners of friends' games, for the owner filter.
  List<String> get friendOwners {
    final owners = <String>{};
    for (final g in outsideCollectionGames) {
      final owner = (g.ownerName ?? '').trim();
      if (owner.isNotEmpty) owners.add(owner);
    }
    return owners.toList()..sort();
  }

  void setFriendOwner(String? owner) {
    _friendOwner = owner;
    notifyListeners();
  }

  /// True when a search query or a category filter is narrowing the grid.
  bool get hasActiveFilter =>
      _searchQuery.isNotEmpty ||
      _selectedCategory != allCategories ||
      _playerCount != null ||
      _maxMinutes != null ||
      _neverPlayedOnly ||
      _recentlyAddedOnly ||
      _maxComplexity != null ||
      _notPlayedMonths != null ||
      _friendOwner != null;

  /// "What can we play right now?" constraints, applied on top of
  /// search/category. Unknown player/time data never matches a
  /// constraint (the shelf must not promise a fit it cannot prove).
  List<Game> _playNow(List<Game> games) {
    var result = games;
    if (_playerCount != null) {
      result = result.where((g) {
        final min = g.minPlayers, max = g.maxPlayers;
        if (min == null && max == null) return false;
        return (min == null || _playerCount! >= min) &&
            (max == null || _playerCount! <= max);
      }).toList();
    }
    if (_maxMinutes != null) {
      result = result
          .where((g) => g.playTime != null && g.playTime! <= _maxMinutes!)
          .toList();
    }
    if (_neverPlayedOnly) {
      result = result
          .where((g) => g.totalPlays == 0 && g.lastPlayed == null)
          .toList();
    }
    if (_maxComplexity != null) {
      result = result
          .where(
            (g) => g.complexity != null && g.complexity! <= _maxComplexity!,
          )
          .toList();
    }
    if (_notPlayedMonths != null) {
      final cutoff = DateTime.now().subtract(
        Duration(days: 30 * _notPlayedMonths!),
      );
      result = result
          .where((g) => g.lastPlayed == null || g.lastPlayed!.isBefore(cutoff))
          .toList();
    }
    if (_recentlyAddedOnly) {
      final cutoff = DateTime.now().subtract(const Duration(days: 30));
      result = result.where((g) => g.createdAt.isAfter(cutoff)).toList();
    }
    return result;
  }

  void setPlayerCount(int? value) {
    _playerCount = value;
    notifyListeners();
  }

  void setMaxMinutes(int? value) {
    _maxMinutes = value;
    notifyListeners();
  }

  void setNeverPlayedOnly(bool value) {
    _neverPlayedOnly = value;
    notifyListeners();
  }

  void setMaxComplexity(double? value) {
    _maxComplexity = value;
    notifyListeners();
  }

  void setNotPlayedMonths(int? value) {
    _notPlayedMonths = value;
    notifyListeners();
  }

  /// Play-now sheet toggle: when off, friends/outside games join
  /// the results; when on (default) only the owned shelf counts.
  void setOnlyOwned(bool value) {
    _onlyOwned = value;
    notifyListeners();
  }

  void setRecentlyAddedOnly(bool value) {
    _recentlyAddedOnly = value;
    notifyListeners();
  }

  /// Total recorded plays across every tracked game (header counter).
  int get totalPlays => _allGames.fold(0, (sum, g) => sum + g.totalPlays);

  /// Home shelf: owned games never played / dusty (3+ months).
  int get neverPlayedCount =>
      _games.where((g) => g.totalPlays == 0 && g.lastPlayed == null).length;
  int get dustyCount {
    final cutoff = DateTime.now().subtract(const Duration(days: 90));
    return _games
        .where((g) => g.lastPlayed != null && g.lastPlayed!.isBefore(cutoff))
        .length;
  }

  /// Most recently played games, newest first (max [limit]).
  List<Game> recentlyPlayed({int limit = 5}) {
    final played = _allGames.where((g) => g.lastPlayed != null).toList()
      ..sort((a, b) => b.lastPlayed!.compareTo(a.lastPlayed!));
    return played.take(limit).toList();
  }

  /// Recently played grouped by calendar day (Hoje, Ontem, dates),
  /// one aggregated entry per game per day, newest day first.
  List<RecentDayGroup> get recentByDay =>
      groupRecentByDay(_allGames, _playRecords);

  List<Game> get filteredGames {
    if (_selectedCategory == loanedCategory ||
        _selectedCategory == formerCategory) {
      var result = _selectedCategory == loanedCategory
          ? loanedGames
          : formerGames;
      if (_searchQuery.isNotEmpty) {
        result = result
            .where(
              (g) => g.title.toLowerCase().contains(_searchQuery.toLowerCase()),
            )
            .toList();
      }
      return _sorted(_playNow(result));
    }
    if (_selectedCategory == friendsCategory) {
      var friends = outsideCollectionGames;
      if (_searchQuery.isNotEmpty) {
        friends = friends
            .where(
              (g) =>
                  g.title.toLowerCase().contains(_searchQuery.toLowerCase()) ||
                  (g.ownerName ?? '').toLowerCase().contains(
                    _searchQuery.toLowerCase(),
                  ),
            )
            .toList();
      }
      if (_friendOwner != null) {
        friends = friends
            .where((g) => (g.ownerName ?? '').trim() == _friendOwner)
            .toList();
      }
      return _sorted(_playNow(friends));
    }
    var filtered = _onlyOwned ? _games : _allGames;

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

    return _sorted(_playNow(filtered));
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
    _playerCount = null;
    _maxMinutes = null;
    _neverPlayedOnly = false;
    _recentlyAddedOnly = false;
    _maxComplexity = null;
    _notPlayedMonths = null;
    _onlyOwned = true;
    _friendOwner = null;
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
      _allGames = games;
      _games = games.where((g) => g.isOwned && !g.isFormer).toList();
      try {
        _loanedGameIds = await (mesaRepository ?? MesaRepository())
            .loanedGameIds();
      } catch (_) {
        _loanedGameIds = {};
      }
      if (stale()) return;
      _playRecords = records;
      // P1-15: '' is the neutral "no category" value (catalog
      // games); it must not become an empty filter chip.
      // P2-13: case/accent/locale variants collapse to one chip.
      // Only collection categories are offered; tracked outside games
      // must not create filters for an empty collection.
      _categories = dedupeCategories([
        for (final category in categories)
          if (_games.any((g) => sameCategory(g.category, category))) category,
      ]);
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

  /// Copies a remote cover URL into durable app storage before the
  /// game is persisted, so the cover works offline and rides along in
  /// backups (native: relative `covers/...` path, web: data URI).
  /// Local/data covers pass through untouched; a failed download
  /// keeps the original URL instead of losing the cover or blocking
  /// the save.
  Future<Game> _cacheGameCover(Game game) async {
    final stored = await _coverStorage.cacheRemoteCover(game.imagePath);
    if (stored == game.imagePath) return game;
    return game.copyWith(imagePath: stored);
  }

  Future<void> addGame(Game game) async {
    final stored = await _cacheGameCover(game);
    await _repository.create(stored);
    await _seedExpansionsFor(stored);
    await loadGames();
  }

  Future<void> _seedExpansionsFor(Game game) async {
    final slug = game.catalogSlug;
    if (slug == null || slug.trim().isEmpty) return;
    if (_repository is! GameExpansionRepository) return;
    final expansions = seedExpansionsFor(
      gameId: game.id,
      catalogSlug: slug,
      languageCode: 'en',
      now: DateTime.now(),
      nextId: () =>
          'exp-${DateTime.now().microsecondsSinceEpoch}-${_expansionSequence++}',
    );
    final repo = _repository as GameExpansionRepository;
    for (final expansion in expansions) {
      await repo.createExpansion(expansion);
    }
  }

  Future<List<GameExpansion>> getExpansions(String gameId) async {
    if (_repository is! GameExpansionRepository) return const [];
    return (_repository as GameExpansionRepository).getExpansions(gameId);
  }

  Future<GameExpansion> addExpansion({
    required String gameId,
    required String name,
    String? description,
    bool isOwned = false,
  }) async {
    final now = DateTime.now();
    final expansion = GameExpansion(
      id: 'exp-${now.microsecondsSinceEpoch}-${_expansionSequence++}',
      gameId: gameId,
      name: name.trim(),
      description: (description?.trim().isEmpty ?? true)
          ? null
          : description!.trim(),
      isOwned: isOwned,
      createdAt: now,
    );
    if (_repository is GameExpansionRepository) {
      await (_repository as GameExpansionRepository).createExpansion(expansion);
    }
    return expansion;
  }

  Future<void> updateExpansion(GameExpansion expansion) async {
    if (_repository is GameExpansionRepository) {
      await (_repository as GameExpansionRepository).updateExpansion(expansion);
    }
  }

  Future<void> deleteExpansion(String id) async {
    if (_repository is GameExpansionRepository) {
      await (_repository as GameExpansionRepository).deleteExpansion(id);
    }
  }

  /// P1-17: batch add with a single reload at the end. Looping
  /// [addGame] reloaded the whole collection (games + history +
  /// categories) per item, making multi-select O(n²).
  Future<void> addGames(List<Game> games) async {
    if (games.isEmpty) return;
    final stored = <Game>[];
    for (final game in games) {
      stored.add(await _cacheGameCover(game));
    }
    if (_repository is BatchCreateRepository) {
      await (_repository as BatchCreateRepository).createAll(stored);
    } else {
      for (final game in stored) {
        await _repository.create(game);
      }
    }
    for (final game in stored) {
      await _seedExpansionsFor(game);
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
    _selectedCategory =
        category == allCategories ||
            category == friendsCategory ||
            category == loanedCategory ||
            category == formerCategory
        ? category
        : canonicalCategory(category);
    if (_selectedCategory != friendsCategory) _friendOwner = null;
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
    final playedAt = DateTime.now();
    await _repository.recordPlay(id, won, durationMs: durationMs);
    await loadGames();
    final game = await _repository.getById(id);
    _queuePlaySync(
      game: game,
      won: won,
      playedAt: playedAt,
      durationMs: durationMs,
    );
  }

  /// Records a completed score match. Resolves an existing game by id
  /// or title, otherwise creates an outside-collection game so it can
  /// be tracked without pretending the user owns it.
  ///
  /// [won] is null when the match has no owner player; the play is
  /// still counted but does not affect wins/losses.
  Future<Game?> recordScorePlay({
    String? gameId,
    required String title,
    bool? won,
    int? durationMs,
    String? catalogSlug,
    List<LudopediaPlayPlayer>? players,
  }) async {
    final playedAt = DateTime.now();
    Game? game;
    if (gameId != null) {
      game = await _repository.getById(gameId);
    }
    final cleanedTitle = title.trim();
    final cleanedSlug = (catalogSlug ?? '').trim();
    if (game == null && cleanedTitle.isNotEmpty) {
      final needle = cleanedTitle.toLowerCase();
      final all = _allGames.isNotEmpty ? _allGames : await _repository.getAll();
      for (final candidate in all) {
        if (candidate.title.trim().toLowerCase() == needle) {
          game = candidate;
          break;
        }
      }
    }
    if (game == null) {
      if (cleanedTitle.isEmpty) return null;
      final now = DateTime.now();
      game = Game(
        id: 'tracked-${now.microsecondsSinceEpoch}-${_trackedSequence++}',
        title: cleanedTitle,
        players: '',
        time: '',
        category: '',
        catalogSlug: cleanedSlug.isEmpty ? null : cleanedSlug,
        isOwned: false,
        createdAt: now,
        updatedAt: now,
      );
      await _repository.create(game);
    } else if (cleanedSlug.isNotEmpty &&
        (game.catalogSlug ?? '').trim().isEmpty) {
      game = game.copyWith(catalogSlug: cleanedSlug);
      await _repository.update(game);
    }
    if (_repository is TrackedPlayRepository) {
      await (_repository as TrackedPlayRepository).recordTrackedPlay(
        game.id,
        won,
        durationMs: durationMs,
      );
    } else if (won != null) {
      await _repository.recordPlay(game.id, won, durationMs: durationMs);
    } else {
      final now = DateTime.now();
      await _repository.update(
        game.copyWith(
          totalPlays: game.totalPlays + 1,
          lastPlayed: now,
          updatedAt: now,
        ),
      );
    }
    await loadGames();
    final recorded = await _repository.getById(game.id);
    _queuePlaySync(
      game: recorded,
      won: won,
      playedAt: playedAt,
      durationMs: durationMs,
      players: players,
    );
    return recorded;
  }

  void _queuePlaySync({
    required Game? game,
    required bool? won,
    required DateTime playedAt,
    int? durationMs,
    List<LudopediaPlayPlayer>? players,
  }) {
    final syncService = playSyncService;
    if (syncService == null || game == null) return;
    final future = () async {
      try {
        _lastPlaySyncResult = await syncService.syncPlay(
          game: game,
          won: won,
          playedAt: playedAt,
          durationMs: durationMs,
          players: players,
        );
      } catch (_) {
        _lastPlaySyncResult = const LudopediaPlaySyncResult(
          status: LudopediaStatus.networkError,
        );
      }
    }();
    _pendingPlaySync = future;
    unawaited(future);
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
    final stored = await _cacheGameCover(game);
    await _repository.update(stored);
    await loadGames();
  }

  /// Syncs the metadata (cover, players, time, complexity, category,
  /// description) of existing games with Ludopedia, persisting all
  /// matches in one go and preserving local plays/ownership.
  Future<LudopediaSyncResult> syncWithLudopedia({
    required LudopediaService service,
    required String token,
    void Function(int done, int total)? onProgress,
  }) async {
    final games = await _repository.getAll();
    final updates = <Game>[];
    final result = await LudopediaSyncService(service: service).syncGames(
      token: token,
      games: games,
      onUpdate: (game) async => updates.add(game),
      onProgress: onProgress,
    );
    if (updates.isNotEmpty) {
      for (final game in updates) {
        await _repository.update(await _cacheGameCover(game));
      }
      await loadGames();
    }
    return result;
  }

  /// Adds a tracked (outside-collection) game to the owned collection.
  Future<void> addToCollection(String id) async {
    final game = await _repository.getById(id);
    if (game == null || game.isOwned) return;
    await updateGame(
      game.copyWith(isOwned: true, ownerName: null, updatedAt: DateTime.now()),
    );
  }
}
