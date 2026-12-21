import 'package:boardpocket/data/models/models.dart';
import 'package:boardpocket/data/repositories/interfaces/player_repository_interface.dart';
import 'package:boardpocket/data/repositories/interfaces/wishlist_repository_interface.dart';
import 'package:boardpocket/presentation/providers/challenge_provider.dart';
import 'package:boardpocket/presentation/providers/player_provider.dart';
import 'package:boardpocket/presentation/providers/session_timer_provider.dart';
import 'package:boardpocket/presentation/providers/wishlist_provider.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeWishlistRepo implements IWishlistRepository {
  final List<WishlistItem> items;
  _FakeWishlistRepo(this.items);
  @override
  Future<WishlistItem> create(WishlistItem item) async => item;
  @override
  Future<List<WishlistItem>> getAll() async => List.of(items);
  @override
  Future<WishlistItem?> getById(String id) async => null;
  @override
  Future<void> update(WishlistItem item) async {}
  @override
  Future<void> delete(String id) async => items.removeWhere((i) => i.id == id);
}

class _FakePlayerRepo implements IPlayerRepository {
  final List<Player> players;
  _FakePlayerRepo(this.players);
  @override
  Future<Player> create(Player player) async => player;
  @override
  Future<List<Player>> getAll() async => List.of(players);
  @override
  Future<void> delete(String id) async =>
      players.removeWhere((p) => p.id == id);
}

WishlistItem _item(String id, {String? category, String? tag}) => WishlistItem(
  id: id,
  title: 'Game $id',
  category: category,
  tag: tag,
  createdAt: DateTime(2026),
);

void main() {
  group('Wishlist filter', () {
    test('categories come from items and filtering actually filters', () async {
      final provider = WishlistProvider(
        repository: _FakeWishlistRepo([
          _item('1', category: 'Strategy'),
          _item('2', category: 'Party'),
          _item('3', tag: 'Strategy'), // legacy tag fallback
          _item('4'),
        ]),
      );
      await provider.loadItems();
      expect(provider.categories, ['Party', 'Strategy']);
      expect(provider.filteredItems, hasLength(4));

      provider.setCategory('Strategy');
      expect(provider.filteredItems.map((i) => i.id), ['1', '3']);

      provider.clearFilter();
      expect(provider.selectedCategory, WishlistProvider.allCategories);
      expect(provider.filteredItems, hasLength(4));
    });

    test('stale filter resets when its category disappears', () async {
      final repo = _FakeWishlistRepo([_item('1', category: 'Party')]);
      final provider = WishlistProvider(repository: repo);
      await provider.loadItems();
      provider.setCategory('Party');
      await provider.deleteItem('1');
      expect(provider.selectedCategory, WishlistProvider.allCategories);
    });
  });

  group('PlayerProvider.drawWinner', () {
    test('deleting every player during the delay does not crash', () async {
      final repo = _FakePlayerRepo([
        Player(id: '1', name: 'Ana', createdAt: DateTime(2026)),
      ]);
      final provider = PlayerProvider(repository: repo);
      await provider.loadPlayers();
      provider.drawWinner();
      await provider.deletePlayer('1');
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      expect(provider.winner, isNull);
      expect(provider.isDrawing, isFalse);
    });
  });

  group('ChallengeProvider.shuffleChallenge', () {
    test('never repeats the current challenge immediately', () {
      final provider = ChallengeProvider();
      provider.shuffleChallenge();
      var previous = provider.currentChallenge!.id;
      for (var i = 0; i < 50; i++) {
        provider.shuffleChallenge();
        expect(provider.currentChallenge!.id, isNot(previous));
        previous = provider.currentChallenge!.id;
      }
    });
  });

  group('SessionTimerProvider', () {
    test('ticker notifies while running so elapsed advances', () async {
      final timer = SessionTimerProvider();
      var notifications = 0;
      timer.addListener(() => notifications++);
      timer.start(gameId: 'g1');
      // P1-10: ticker is 1s now (display shows whole seconds).
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      expect(notifications, greaterThan(1));
      expect(timer.elapsed, greaterThan(Duration.zero));
      timer.dispose();
    });

    test('session is bound to its game; starting elsewhere resets', () async {
      final timer = SessionTimerProvider();
      timer.start(gameId: 'g1');
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(timer.hasSessionFor('g1'), isTrue);
      expect(timer.hasSessionForOtherGame('g2'), isTrue);

      timer.start(gameId: 'g2');
      expect(timer.gameId, 'g2');
      expect(timer.elapsed, lessThan(const Duration(milliseconds: 300)));
      timer.dispose();
    });
  });
}
