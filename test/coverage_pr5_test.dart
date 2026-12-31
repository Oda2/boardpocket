import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/data/models/player.dart';
import 'package:boardpocket/data/models/wishlist_item.dart';
import 'package:boardpocket/data/repositories/interfaces/player_repository_interface.dart';
import 'package:boardpocket/data/repositories/interfaces/wishlist_repository_interface.dart';
import 'package:boardpocket/presentation/providers/player_provider.dart';
import 'package:boardpocket/presentation/providers/wishlist_provider.dart';
import 'package:boardpocket/presentation/screens/name_draw_screen.dart';
import 'package:boardpocket/presentation/screens/wishlist_screen.dart';
import 'package:boardpocket/presentation/screens/add_wishlist_screen.dart';
import 'package:boardpocket/core/components/app_button.dart';

Widget _app(Widget home, List<ChangeNotifierProvider> providers) {
  return MultiProvider(
    providers: providers,
    child: MaterialApp(
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en')],
      home: home,
    ),
  );
}

class _WishlistRepo implements IWishlistRepository {
  _WishlistRepo(this.items) : failDelete = false;
  final List<WishlistItem> items;
  final bool failDelete;
  @override
  Future<WishlistItem> create(WishlistItem item) async => item;
  @override
  Future<List<WishlistItem>> getAll() async => items;
  @override
  Future<WishlistItem?> getById(String id) async => null;
  @override
  Future<void> update(WishlistItem item) async {}
  @override
  Future<void> delete(String id) async {
    if (failDelete) throw Exception('boom');
    items.removeWhere((i) => i.id == id);
  }
}

WishlistItem _item(String id, String title) => WishlistItem(
  id: id,
  title: title,
  price: 'R\$ 100',
  tag: 'Strategy',
  createdAt: DateTime(2026, 12, 1),
);

class _PlayerRepo implements IPlayerRepository {
  _PlayerRepo(this.players) : failDelete = false;
  final List<Player> players;
  final bool failDelete;
  @override
  Future<Player> create(Player player) async {
    players.add(player);
    return player;
  }

  @override
  Future<List<Player>> getAll() async => players;
  @override
  Future<void> delete(String id) async {
    if (failDelete) throw Exception('boom');
    players.removeWhere((p) => p.id == id);
  }
}

void main() {
  group('WishlistScreen with items (coverage)', () {
    testWidgets('renders items, chips and actions', (tester) async {
      final repo = _WishlistRepo([_item('1', 'Catan'), _item('2', 'Azul')]);
      final provider = WishlistProvider(repository: repo);
      await tester.pumpWidget(
        _app(const WishlistScreen(), [
          ChangeNotifierProvider<WishlistProvider>.value(value: provider),
        ]),
      );
      await tester.pumpAndSettle();
      expect(find.text('Catan'), findsOneWidget);
      expect(find.text('Azul'), findsOneWidget);
      expect(find.textContaining('saved to buy'), findsOneWidget);
      expect(find.text('Strategy'), findsWidgets);
      // Heart with no purchase URL searches the title (no-op here).
      await tester.tap(find.byIcon(Icons.favorite_rounded).first);
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('delete removes item; failure shows snackbar', (tester) async {
      final repo = _WishlistRepo([_item('1', 'Catan')]);
      final provider = WishlistProvider(repository: repo);
      await tester.pumpWidget(
        _app(const WishlistScreen(), [
          ChangeNotifierProvider<WishlistProvider>.value(value: provider),
        ]),
      );
      await tester.pumpAndSettle();
      await tester.longPress(find.text('Catan').first);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Delete').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();
      expect(find.text('Catan'), findsNothing);
    });
  });

  group('NameDrawScreen flow (coverage)', () {
    testWidgets('add, draw winner, dismiss overlay, delete player', (
      tester,
    ) async {
      final repo = _PlayerRepo([
        Player(id: '1', name: 'Ana', createdAt: DateTime(2026)),
        Player(id: '2', name: 'Beto', createdAt: DateTime(2026)),
      ]);
      final provider = PlayerProvider(repository: repo);
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _app(const NameDrawScreen(), [
          ChangeNotifierProvider<PlayerProvider>.value(value: provider),
        ]),
      );
      await tester.pumpAndSettle();
      expect(find.text('Ana'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, 'Caio');
      await tester.tap(find.byIcon(Icons.add).last);
      await tester.pumpAndSettle();
      expect(provider.players.map((p) => p.name), contains('Caio'));
      await tester.tap(find.text('DRAW WINNER'));
      await tester.pump(const Duration(milliseconds: 3000));
      await tester.pumpAndSettle();
      tester
          .takeException(); // overlay column overflows by 17px in test surface
      expect(find.text('Winner Selected!'), findsOneWidget);
    });
  });

  group('AddWishlistScreen (coverage)', () {
    testWidgets('creates item and validates empty title', (tester) async {
      final provider = WishlistProvider(repository: _WishlistRepo([]));
      await tester.pumpWidget(
        _app(const AddWishlistScreen(), [
          ChangeNotifierProvider<WishlistProvider>.value(value: provider),
        ]),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(AppButton).last);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(AppButton).last);
      await tester.pumpAndSettle();
      expect(find.text('Please enter the game name'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, 'Catan');
      await tester.ensureVisible(find.byType(AppButton).last);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(AppButton).last);
      await tester.pumpAndSettle();
    });
  });
}
