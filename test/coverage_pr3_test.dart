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
import 'package:boardpocket/data/repositories/settings_repository.dart';
import 'package:boardpocket/presentation/providers/player_provider.dart';
import 'package:boardpocket/presentation/providers/settings_provider.dart';
import 'package:boardpocket/presentation/providers/wishlist_provider.dart';
import 'package:boardpocket/presentation/screens/name_draw_screen.dart';
import 'package:boardpocket/presentation/screens/wishlist_screen.dart';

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
  _WishlistRepo(this.items, {this.failDelete = false});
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
  _PlayerRepo(this.players, {this.failDelete = false});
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

class _ThrowingSettingsRepo extends SettingsRepository {
  @override
  Future<ThemeMode> getThemeMode() async => throw Exception('boom');
  @override
  Future<void> setThemeMode(ThemeMode value) async => throw Exception('boom');
  @override
  Future<String> getLanguage() async => throw Exception('boom');
  @override
  Future<void> setLanguage(String value) async => throw Exception('boom');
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

      final failRepo = _WishlistRepo([_item('1', 'Catan')], failDelete: true);
      final failProvider = WishlistProvider(repository: failRepo);
      await tester.pumpWidget(
        _app(WishlistScreen(key: UniqueKey()), [
          ChangeNotifierProvider<WishlistProvider>.value(value: failProvider),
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
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('Catan'), findsOneWidget);
    });
  });

  group('NameDrawScreen flow (coverage)', () {
    testWidgets('add, draw winner and delete player', (tester) async {
      final repo = _PlayerRepo([
        Player(id: '1', name: 'Ana', createdAt: DateTime(2026)),
        Player(id: '2', name: 'Beto', createdAt: DateTime(2026)),
      ]);
      final provider = PlayerProvider(repository: repo);
      await tester.pumpWidget(
        _app(const NameDrawScreen(), [
          ChangeNotifierProvider<PlayerProvider>.value(value: provider),
        ]),
      );
      await tester.pumpAndSettle();
      expect(find.text('Ana'), findsOneWidget);
      expect(find.text('Beto'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'Caio');
      await tester.tap(find.byIcon(Icons.add).last);
      await tester.pumpAndSettle();
      expect(provider.players.map((p) => p.name), contains('Caio'));

      await tester.tap(find.text('DRAW WINNER'));
      await tester.pump(const Duration(milliseconds: 2500));
      await tester.pumpAndSettle();
      expect(find.text('Winner Selected!'), findsOneWidget);
    });

    testWidgets('delete failure shows snackbar', (tester) async {
      final repo = _PlayerRepo([
        Player(id: '1', name: 'Ana', createdAt: DateTime(2026)),
      ], failDelete: true);
      final provider = PlayerProvider(repository: repo);
      await tester.pumpWidget(
        _app(const NameDrawScreen(), [
          ChangeNotifierProvider<PlayerProvider>.value(value: provider),
        ]),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.delete_outline).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsOneWidget);
    });
  });

  group('SettingsProvider error paths (coverage)', () {
    test('loadSettings keeps defaults on error', () async {
      final provider = SettingsProvider(repository: _ThrowingSettingsRepo());
      await provider.loadSettings();
      expect(provider.isLoading, isFalse);
      expect(provider.error, isNotNull);
      expect(provider.isDarkMode, isFalse);
      expect(provider.language, 'en');
    });

    test('setDarkMode/setLanguage revert and rethrow on error', () async {
      final provider = SettingsProvider(repository: _ThrowingSettingsRepo());
      await expectLater(provider.setDarkMode(true), throwsException);
      expect(provider.isDarkMode, isFalse);
      await expectLater(provider.setLanguage('pt'), throwsException);
      expect(provider.language, 'en');
      await expectLater(provider.toggleDarkMode(), throwsException);
    });
  });
}
