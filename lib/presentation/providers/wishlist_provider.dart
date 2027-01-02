import 'package:material_ui/material_ui.dart';

import '../../data/models/models.dart';
import '../../core/utils/category_normalize.dart';
import '../../data/repositories/interfaces/wishlist_repository_interface.dart';
import '../../data/services/cover_storage_service.dart';

/// Wishlist ordering: newest first, or best deal first (furthest
/// below the target price, proportionally).
enum WishlistSort { recent, bestDeal, priority }

class WishlistProvider extends ChangeNotifier {
  /// Sentinel for "no category filter" (same pattern as
  /// [GameProvider.allCategories]): the UI maps it to the localized
  /// label so pt/es don't store 'Todos'/'Todos' as a category.
  static const String allCategories = 'All';

  final IWishlistRepository _repository;
  final CoverStorageService _coverStorage;

  WishlistProvider({
    required this._repository,
    CoverStorageService? coverStorageService,
  }) : _coverStorage = coverStorageService ?? CoverStorageService();

  List<WishlistItem> _items = [];
  bool _isLoading = false;
  String _selectedCategory = allCategories;
  WishlistSort _sort = WishlistSort.recent;
  Object? _error;

  /// P1-02: stale loads are discarded; no notify after dispose.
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

  List<WishlistItem> get items => _items;
  bool get isLoading => _isLoading;
  String get selectedCategory => _selectedCategory;
  WishlistSort get sort => _sort;

  void setSort(WishlistSort sort) {
    _sort = sort;
    notifyListeners();
  }

  /// Real categories present in the wishlist (from `category`, falling
  /// back to the legacy `tag`), sorted, without blanks/duplicates.
  /// P2-13: case/accent/locale variants collapse to one chip.
  List<String> get categories => dedupeCategories([
    for (final item in _items) item.category ?? item.tag ?? '',
  ]);

  bool get hasActiveFilter => _selectedCategory != allCategories;

  List<WishlistItem> get filteredItems {
    final visible = hasActiveFilter
        ? _items
              .where(
                (i) =>
                    sameCategory(i.category ?? i.tag ?? '', _selectedCategory),
              )
              .toList()
        : [..._items];
    return _sorted(visible);
  }

  List<WishlistItem> _sorted(List<WishlistItem> items) {
    switch (_sort) {
      case WishlistSort.recent:
        items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      case WishlistSort.priority:
        items.sort((a, b) {
          final byPriority = b.priority.compareTo(a.priority);
          return byPriority != 0
              ? byPriority
              : b.createdAt.compareTo(a.createdAt);
        });
      case WishlistSort.bestDeal:
        // Items with both prices first, most below target first;
        // the rest (no target/current) keep recency order at the end.
        items.sort((a, b) {
          final ratioA = a.targetRatio;
          final ratioB = b.targetRatio;
          if (ratioA != null && ratioB != null) {
            final byRatio = ratioA.compareTo(ratioB);
            if (byRatio != 0) return byRatio;
          } else if (ratioA != null) {
            return -1;
          } else if (ratioB != null) {
            return 1;
          }
          return b.createdAt.compareTo(a.createdAt);
        });
    }
    return items;
  }

  void setCategory(String category) {
    // P2-13: canonical representative, as in GameProvider.
    _selectedCategory = category == allCategories
        ? category
        : canonicalCategory(category);
    notifyListeners();
  }

  void clearFilter() => setCategory(allCategories);

  Object? get error => _error;

  Future<void> loadItems() async {
    final generation = ++_loadGeneration;
    bool stale() => _disposed || generation != _loadGeneration;
    _isLoading = true;
    _error = null;
    _safeNotify();
    try {
      final items = await _repository.getAll();
      if (stale()) return;
      _items = items;
      // A filter for a category that no longer exists would hide everything.
      if (hasActiveFilter && !categories.contains(_selectedCategory)) {
        _selectedCategory = allCategories;
      }
    } catch (e) {
      if (!stale()) _error = e;
    } finally {
      if (!stale()) {
        _isLoading = false;
        _safeNotify();
      }
    }
  }

  /// Downloads a remote wishlist cover into durable local storage so
  /// it works offline and travels in backups. Reuses the stored file
  /// when the URL did not change; failed downloads keep the URL only.
  Future<WishlistItem> _cacheCover(
    WishlistItem item, {
    required WishlistItem? previous,
  }) async {
    final url = item.imageUrl?.trim();
    if (url == null || url.isEmpty) return item;
    final previousPath = previous?.imagePath;
    final alreadyCached =
        previous != null &&
        previous.imageUrl == item.imageUrl &&
        previousPath != null &&
        previousPath == item.imagePath &&
        (CoverStorageService.isRelativeCoverPath(previousPath) ||
            previousPath.startsWith('data:'));
    if (alreadyCached) return item;
    final stored = await _coverStorage.cacheRemoteCover(url);
    if (stored == null || stored == url) return item;
    return item.copyWith(imagePath: stored);
  }

  Future<void> addItem(WishlistItem item) async {
    final stored = await _cacheCover(item, previous: null);
    await _repository.create(_withPriceHistory(stored, previous: null));
    await loadItems();
  }

  Future<void> updateItem(WishlistItem item) async {
    final previous =
        _items.where((i) => i.id == item.id).firstOrNull ??
        await _repository.getById(item.id);
    final stored = await _cacheCover(item, previous: previous);
    await _repository.update(_withPriceHistory(stored, previous: previous));
    await loadItems();
  }

  /// Appends to the price history when the current price is set for
  /// the first time or changes. Clearing the price, or saving the
  /// same value again, records nothing. A history the caller already
  /// extended is kept as-is.
  WishlistItem _withPriceHistory(
    WishlistItem item, {
    required WishlistItem? previous,
  }) {
    final current = item.currentPriceCents;
    if (current == null) return item;
    final baseHistory = previous?.priceHistory ?? const [];
    if (item.priceHistory.length > baseHistory.length) return item;
    if (previous != null && previous.currentPriceCents == current) {
      return item.copyWith(priceHistory: baseHistory);
    }
    return item.copyWith(
      priceHistory: [
        ...baseHistory,
        WishlistPriceEntry(recordedAt: DateTime.now(), cents: current),
      ],
    );
  }

  /// Case-insensitive lookup by title, so "add to wishlist" does not create a
  /// duplicate of a game that is already there.
  WishlistItem? findByTitle(String title) {
    final needle = title.trim().toLowerCase();
    if (needle.isEmpty) return null;
    for (final item in _items) {
      if (item.title.trim().toLowerCase() == needle) return item;
    }
    return null;
  }

  Future<void> deleteItem(String id) async {
    await _repository.delete(id);
    await loadItems();
  }

  Future<WishlistItem?> getItemById(String id) async {
    return await _repository.getById(id);
  }
}
