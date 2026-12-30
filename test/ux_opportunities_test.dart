import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/models/wishlist_item.dart';
import 'package:boardpocket/data/repositories/interfaces/game_repository_interface.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/wishlist_provider.dart';
import 'package:boardpocket/data/repositories/interfaces/wishlist_repository_interface.dart';

class _Repo implements IGameRepository {
  _Repo(this.games);
  final List<Game> games;
  @override
  Future<List<Game>> getAll() async => games;
  @override
  Future<List<String>> getCategories() async => ['Family'];
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _WRepo implements IWishlistRepository {
  _WRepo(this.items);
  final List<WishlistItem> items;
  @override
  Future<List<WishlistItem>> getAll() async => items;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

Game _g(String id, {double? c, DateTime? last, int plays = 0}) => Game(
  id: id,
  title: id,
  players: '',
  time: '',
  category: 'Family',
  complexity: c,
  totalPlays: plays,
  lastPlayed: last,
  createdAt: DateTime(2020),
  updatedAt: DateTime(2020),
);
void main() {
  test('complexity and not-played filters + home counts', () async {
    final old = DateTime.now().subtract(const Duration(days: 200));
    final p = GameProvider(
      repository: _Repo([
        _g('lightOld', c: 1.5, last: old, plays: 2),
        _g('heavyOld', c: 4.5, last: old, plays: 2),
        _g('lightNew', c: 1.0, last: DateTime.now(), plays: 1),
        _g('never', c: 2.0),
        _g('unknown'),
      ]),
    );
    await p.loadGames();
    expect(p.neverPlayedCount, 2);
    expect(p.dustyCount, 2);
    p.setMaxComplexity(3);
    expect(
      p.filteredGames.map((g) => g.id),
      containsAll(['lightOld', 'lightNew', 'never']),
    );
    p.setNotPlayedMonths(3);
    expect(
      p.filteredGames.map((g) => g.id),
      containsAll(['lightOld', 'never']),
    );
    expect(p.filteredGames.length, 2);
    p.clearFilters();
    expect(p.hasActiveFilter, isFalse);
  });
  test('wishlist priority persists in map and sorts first', () async {
    final a = WishlistItem(
      id: 'a',
      title: 'A',
      createdAt: DateTime(2026),
      priority: 1,
    );
    expect(WishlistItem.fromMap(a.toMap()).priority, 1);
    expect(
      WishlistItem.fromMap({'id': 'x', 'title': 'X', 'created_at': 0}).priority,
      0,
    );
    final p = WishlistProvider(
      repository: _WRepo([
        WishlistItem(id: 'b', title: 'B', createdAt: DateTime(2026, 2)),
        a,
        WishlistItem(
          id: 'c',
          title: 'C',
          createdAt: DateTime(2026, 3),
          priority: -1,
        ),
      ]),
    );
    await p.loadItems();
    p.setSort(WishlistSort.priority);
    expect(p.filteredItems.map((i) => i.id), ['a', 'b', 'c']);
  });
  test('new strings pt/en/es', () {
    for (final code in ['pt', 'en', 'es']) {
      final l = AppLocalizations(Locale(code));
      expect(l.homeShelf, isNotEmpty);
      expect(l.homeHeroTitle, isNotEmpty);
      expect(l.homePlayNow, isNotEmpty);
      expect(l.priorityHigh, isNotEmpty);
      expect(l.monthsCount(3), contains('3'));
      expect(l.gridView, isNotEmpty);
    }
  });
}
