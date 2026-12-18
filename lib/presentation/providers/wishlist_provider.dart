import 'package:flutter/material.dart';

import '../../data/models/models.dart';
import '../../data/repositories/interfaces/wishlist_repository_interface.dart';

class WishlistProvider extends ChangeNotifier {
  /// Sentinel for "no category filter" (same pattern as
  /// [GameProvider.allCategories]): the UI maps it to the localized
  /// label so pt/es don't store 'Todos'/'Todos' as a category.
  static const String allCategories = 'All';

  final IWishlistRepository _repository;

  WishlistProvider({required IWishlistRepository repository})
    : _repository = repository;

  List<WishlistItem> _items = [];
  bool _isLoading = false;
  String _selectedCategory = allCategories;
  Object? _error;

  List<WishlistItem> get items => _items;
  bool get isLoading => _isLoading;
  String get selectedCategory => _selectedCategory;

  /// Real categories present in the wishlist (from `category`, falling
  /// back to the legacy `tag`), sorted, without blanks/duplicates.
  List<String> get categories {
    final values = <String>{};
    for (final item in _items) {
      final value = (item.category ?? item.tag)?.trim();
      if (value != null && value.isNotEmpty) values.add(value);
    }
    return values.toList()..sort();
  }

  bool get hasActiveFilter => _selectedCategory != allCategories;

  List<WishlistItem> get filteredItems {
    if (!hasActiveFilter) return _items;
    return _items
        .where((i) => (i.category ?? i.tag)?.trim() == _selectedCategory)
        .toList();
  }

  void setCategory(String category) {
    _selectedCategory = category;
    notifyListeners();
  }

  void clearFilter() => setCategory(allCategories);

  Object? get error => _error;

  Future<void> loadItems() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _items = await _repository.getAll();
      // A filter for a category that no longer exists would hide everything.
      if (hasActiveFilter && !categories.contains(_selectedCategory)) {
        _selectedCategory = allCategories;
      }
    } catch (e) {
      _error = e;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> addItem(WishlistItem item) async {
    await _repository.create(item);
    await loadItems();
  }

  Future<void> updateItem(WishlistItem item) async {
    await _repository.update(item);
    await loadItems();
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
