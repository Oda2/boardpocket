import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/core/utils/price_format.dart';
import 'package:boardpocket/data/database/native_database.dart';
import 'package:boardpocket/data/database/web_database.dart';
import 'package:boardpocket/data/models/wishlist_item.dart';
import 'package:boardpocket/data/repositories/interfaces/wishlist_repository_interface.dart';
import 'package:boardpocket/data/repositories/settings_repository.dart';
import 'package:boardpocket/presentation/providers/settings_provider.dart';
import 'package:boardpocket/presentation/providers/wishlist_provider.dart';
import 'package:boardpocket/presentation/screens/add_wishlist_screen.dart';
import 'package:boardpocket/presentation/screens/settings_screen.dart';
import 'package:boardpocket/presentation/screens/wishlist_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeWishlistRepo implements IWishlistRepository {
  final Map<String, WishlistItem> store = {};

  @override
  Future<WishlistItem> create(WishlistItem item) async => store[item.id] = item;
  @override
  Future<List<WishlistItem>> getAll() async => store.values.toList();
  @override
  Future<WishlistItem?> getById(String id) async => store[id];
  @override
  Future<void> update(WishlistItem item) async => store[item.id] = item;
  @override
  Future<void> delete(String id) async => store.remove(id);
}

WishlistItem _item(
  String id, {
  int? current,
  int? target,
  DateTime? createdAt,
  List<WishlistPriceEntry> history = const [],
}) => WishlistItem(
  id: id,
  title: 'Game $id',
  createdAt: createdAt ?? DateTime(2026, 12, 1),
  currentPriceCents: current,
  targetPriceCents: target,
  priceHistory: history,
);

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
      supportedLocales: const [Locale('en'), Locale('pt'), Locale('es')],
      home: home,
    ),
  );
}

void main() {
  group('parsePriceToCents', () {
    test('Brazilian formats', () {
      expect(parsePriceToCents('1.234,56'), 123456);
      expect(parsePriceToCents('1234,56'), 123456);
      expect(parsePriceToCents('59,9'), 5990);
      expect(parsePriceToCents('R\$ 1.234,56'), 123456);
      expect(parsePriceToCents('0,05'), 5);
      expect(parsePriceToCents('1.234'), 123400);
      expect(parsePriceToCents('1.234.567,89'), 123456789);
    });

    test('dot-decimal and bare integer (legacy forms)', () {
      expect(parsePriceToCents('59.99'), 5999);
      expect(parsePriceToCents('1234'), 123400);
      expect(parsePriceToCents('1,234.56'), 123456);
      expect(parsePriceToCents(',50'), 50);
    });

    test('rejects empty, negative and garbage', () {
      expect(parsePriceToCents(''), isNull);
      expect(parsePriceToCents('   '), isNull);
      expect(parsePriceToCents('-10,00'), isNull);
      expect(parsePriceToCents('abc'), isNull);
      expect(parsePriceToCents('1,234'), isNull); // 3 fraction digits
      expect(parsePriceToCents('1.2.3'), isNull);
      expect(parsePriceToCents('10,00,00'), isNull);
    });
  });

  group('formatBrl / formatPriceInput', () {
    test('formats with thousands grouping', () {
      expect(formatBrl(123456), 'R\$ 1.234,56');
      expect(formatBrl(5990), 'R\$ 59,90');
      expect(formatBrl(5), 'R\$ 0,05');
      expect(formatBrl(100000000), 'R\$ 1.000.000,00');
      expect(formatPriceInput(123456), '1.234,56');
      expect(parsePriceToCents(formatPriceInput(987654)), 987654);
    });
  });

  group('WishlistItem prices', () {
    test('map round-trip keeps cents and history', () {
      final item = _item(
        'a',
        current: 9000,
        target: 10000,
        history: [
          WishlistPriceEntry(recordedAt: DateTime(2026, 12, 1), cents: 12000),
          WishlistPriceEntry(recordedAt: DateTime(2026, 12, 10), cents: 9000),
        ],
      );
      final restored = WishlistItem.fromMap(item.toMap());
      expect(restored.currentPriceCents, 9000);
      expect(restored.targetPriceCents, 10000);
      expect(restored.priceHistory.map((e) => e.cents), [12000, 9000]);
      expect(restored.priceHistory.last.recordedAt, DateTime(2026, 12, 10));
      expect(restored.isAtOrBelowTarget, isTrue);
      expect(restored.targetRatio, closeTo(-0.1, 0.0001));
    });

    test('legacy text price is interpreted, garbage is not', () {
      final legacy = WishlistItem.fromMap({
        'id': 'x',
        'title': 'Catan',
        'price': 'R\$ 1.234,56',
        'created_at': 1,
      });
      expect(legacy.currentPriceCents, 123456);
      expect(legacy.price, 'R\$ 1.234,56');
      final garbage = WishlistItem.fromMap({
        'id': 'y',
        'title': 'Azul',
        'price': 'consultar',
        'created_at': 1,
      });
      expect(garbage.currentPriceCents, isNull);
      expect(garbage.isAtOrBelowTarget, isFalse);
      expect(garbage.targetRatio, isNull);
    });

    test('history accepts decoded list and malformed values', () {
      final fromList = WishlistItem.fromMap({
        'id': 'x',
        'title': 'Catan',
        'created_at': 1,
        'price_history': [
          {'at': 1000, 'cents': 5000},
        ],
      });
      expect(fromList.priceHistory.single.cents, 5000);
      final malformed = WishlistItem.fromMap({
        'id': 'x',
        'title': 'Catan',
        'created_at': 1,
        'price_history': 'not json',
      });
      expect(malformed.priceHistory, isEmpty);
    });

    test('copyWith can clear prices', () {
      final cleared = _item(
        'a',
        current: 100,
        target: 200,
      ).copyWith(currentPriceCents: null, targetPriceCents: null);
      expect(cleared.currentPriceCents, isNull);
      expect(cleared.targetPriceCents, isNull);
    });
  });

  group('WishlistProvider price history + sort', () {
    test('add seeds history, change appends, same value does not', () async {
      final repo = _FakeWishlistRepo();
      final provider = WishlistProvider(repository: repo);
      await provider.addItem(_item('a', current: 12000, target: 10000));
      expect(repo.store['a']!.priceHistory.map((e) => e.cents), [12000]);

      await provider.updateItem(repo.store['a']!.copyWith(title: 'Renamed'));
      expect(repo.store['a']!.priceHistory, hasLength(1));

      await provider.updateItem(
        repo.store['a']!.copyWith(currentPriceCents: 9900),
      );
      expect(repo.store['a']!.priceHistory.map((e) => e.cents), [12000, 9900]);

      // Clearing the price records nothing.
      await provider.updateItem(
        repo.store['a']!.copyWith(currentPriceCents: null),
      );
      expect(repo.store['a']!.priceHistory, hasLength(2));
    });

    test('bestDeal sorts by ratio to target, no-target last', () async {
      final repo = _FakeWishlistRepo();
      final provider = WishlistProvider(repository: repo);
      await provider.addItem(
        _item(
          'above',
          current: 15000,
          target: 10000,
          createdAt: DateTime(2026, 12, 3),
        ),
      );
      await provider.addItem(
        _item(
          'below',
          current: 8000,
          target: 10000,
          createdAt: DateTime(2026, 12, 1),
        ),
      );
      await provider.addItem(
        _item('none', current: 5000, createdAt: DateTime(2026, 12, 4)),
      );
      await provider.addItem(
        _item(
          'at',
          current: 10000,
          target: 10000,
          createdAt: DateTime(2026, 12, 2),
        ),
      );

      expect(provider.filteredItems.map((i) => i.id), [
        'none',
        'above',
        'at',
        'below',
      ]);
      provider.setSort(WishlistSort.bestDeal);
      expect(provider.filteredItems.map((i) => i.id), [
        'below',
        'at',
        'above',
        'none',
      ]);
    });
  });

  group('user name settings', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('repository: empty by default, persists, clear removes', () async {
      final repo = SettingsRepository();
      expect(await repo.getUserName(), '');
      await repo.setUserName('  Renato  ');
      expect(await repo.getUserName(), 'Renato');
      await repo.setUserName('   ');
      expect(await repo.getUserName(), '');
    });

    test('provider loads and saves the name', () async {
      final repo = SettingsRepository();
      await repo.setUserName('Renato');
      final provider = SettingsProvider(repository: repo);
      await provider.loadSettings();
      expect(provider.userName, 'Renato');
      await provider.setUserName('Baunilha');
      expect(provider.userName, 'Baunilha');
      expect(await repo.getUserName(), 'Baunilha');
      await provider.setUserName('');
      expect(provider.userName, '');
    });
  });

  group('schema v8 migration + backup filtering', () {
    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });

    test('v7 -> v8 adds columns and backfills legacy price', () async {
      final path = join(await getDatabasesPath(), 'wishlist_v8_test.db');
      await deleteDatabase(path);
      final old = await openDatabase(
        path,
        version: 7,
        onCreate: (db, _) async {
          await db.execute(
            'CREATE TABLE games (id TEXT PRIMARY KEY, title TEXT, '
            'created_at INTEGER, updated_at INTEGER)',
          );
          await db.execute('''
            CREATE TABLE wishlist (
              id TEXT PRIMARY KEY, title TEXT NOT NULL, image_path TEXT,
              image_url TEXT, price TEXT, purchase_url TEXT,
              players TEXT NOT NULL, time TEXT NOT NULL, tag TEXT,
              category TEXT, created_at INTEGER NOT NULL
            )
          ''');
          await db.execute(
            'CREATE TABLE players (id TEXT PRIMARY KEY, name TEXT, '
            'created_at INTEGER)',
          );
          await db.execute(
            'CREATE TABLE play_records (id TEXT PRIMARY KEY, '
            'game_id TEXT, won INTEGER, played_at INTEGER, '
            'duration_ms INTEGER)',
          );
          await db.execute(
            'CREATE TABLE settings (key TEXT PRIMARY KEY, value TEXT)',
          );
        },
      );
      await old.insert('wishlist', {
        'id': 'w1',
        'title': 'Catan',
        'price': '1.234,56',
        'players': '3-4',
        'time': '60m',
        'created_at': 1,
      });
      await old.insert('wishlist', {
        'id': 'w2',
        'title': 'Azul',
        'price': 'consultar',
        'players': '2-4',
        'time': '45m',
        'created_at': 2,
      });
      await old.close();

      final native = NativeDatabase(dbName: 'wishlist_v8_test.db');
      final db = await native.database;
      expect(await db.getVersion(), 14);
      final sessionColumns = await db.rawQuery(
        'PRAGMA table_info(score_sessions)',
      );
      expect(sessionColumns.map((c) => c['name']), contains('scoring_config'));
      final scorePlayerColumns = await db.rawQuery(
        'PRAGMA table_info(score_session_players)',
      );
      expect(scorePlayerColumns.map((c) => c['name']), contains('group_index'));
      final columns = await db.rawQuery('PRAGMA table_info(wishlist)');
      expect(
        columns.map((c) => c['name']),
        containsAll([
          'current_price_cents',
          'target_price_cents',
          'price_history',
        ]),
      );
      final rows = await db.query('wishlist', orderBy: 'id');
      expect(rows[0]['current_price_cents'], 123456);
      expect(rows[0]['price'], '1.234,56');
      expect(rows[1]['current_price_cents'], isNull);

      // Backup round-trip: unknown columns are filtered on import,
      // price fields survive export.
      await native.importAllData({
        'games': [],
        'wishlist': [
          {
            'id': 'w3',
            'title': 'Wingspan',
            'players': '1-5',
            'time': '70m',
            'created_at': 3,
            'current_price_cents': 45000,
            'target_price_cents': 39990,
            'price_history': '[{"at":1000,"cents":45000}]',
            'future_column': 'from a newer app',
          },
        ],
        'players': [],
        'play_records': [],
        'settings': [],
      });
      final exported = await native.exportAllData();
      final wishlist = exported['wishlist'] as List;
      expect(wishlist.single['current_price_cents'], 45000);
      expect(wishlist.single['target_price_cents'], 39990);
      expect(wishlist.single.containsKey('future_column'), isFalse);
      await db.close();
      await deleteDatabase(path);
    });

    test('fresh install creates v8 wishlist columns', () async {
      final path = join(await getDatabasesPath(), 'wishlist_v8_fresh.db');
      await deleteDatabase(path);
      final native = NativeDatabase(dbName: 'wishlist_v8_fresh.db');
      final db = await native.database;
      expect(await db.getVersion(), 14);
      final columns = await db.rawQuery('PRAGMA table_info(wishlist)');
      expect(
        columns.map((c) => c['name']),
        containsAll([
          'current_price_cents',
          'target_price_cents',
          'price_history',
        ]),
      );
      await db.close();
      await deleteDatabase(path);
    });
  });

  group('web database prices', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('round-trip and import column filtering', () async {
      final web = WebDatabase();
      await web.insertWishlistItem(
        _item('a', current: 123456, target: 100000).toMap(),
      );
      var items = await web.getAllWishlistItems();
      expect(items.single['current_price_cents'], 123456);
      expect(items.single['target_price_cents'], 100000);

      await web.importAllData({
        'wishlist': [
          {
            'id': 'b',
            'title': 'Azul',
            'created_at': 2,
            'current_price_cents': 9900,
            'unknown_future': true,
          },
        ],
      });
      items = await web.getAllWishlistItems();
      expect(items.single['id'], 'b');
      expect(items.single.containsKey('unknown_future'), isFalse);
      final exported = await web.exportAllData();
      expect(
        (exported['wishlist'] as List).single['current_price_cents'],
        9900,
      );
    });
  });

  test('new i18n keys exist in en/pt/es', () {
    for (final locale in ['en', 'pt', 'es']) {
      final l10n = AppLocalizations(Locale(locale));
      expect(l10n.currentPrice, isNotEmpty);
      expect(l10n.targetPrice, isNotEmpty);
      expect(l10n.priceAtTarget, isNotEmpty);
      expect(l10n.sortBestDeal, isNotEmpty);
      expect(l10n.priceHistory, isNotEmpty);
      expect(l10n.editUserName, isNotEmpty);
      expect(l10n.targetPriceValue('R\$ 1,00'), contains('R\$ 1,00'));
    }
    expect(AppLocalizations(const Locale('pt')).priceAtTarget, 'No alvo!');
  });

  group('widgets', () {
    testWidgets('wishlist shows price, target, badge; sort reorders; '
        'long-press shows history', (tester) async {
      final repo = _FakeWishlistRepo();
      final provider = WishlistProvider(repository: repo);
      repo.store['above'] = _item(
        'above',
        current: 15000,
        target: 10000,
        createdAt: DateTime(2026, 12, 3),
      ).copyWith(title: 'Above Game');
      repo.store['below'] = _item(
        'below',
        current: 8000,
        target: 10000,
        createdAt: DateTime(2026, 12, 1),
        history: [
          WishlistPriceEntry(recordedAt: DateTime(2026, 11, 1), cents: 12000),
          WishlistPriceEntry(recordedAt: DateTime(2026, 12, 1), cents: 8000),
        ],
      ).copyWith(title: 'Below Game');

      await tester.pumpWidget(
        _app(const WishlistScreen(), [
          ChangeNotifierProvider<WishlistProvider>.value(value: provider),
        ]),
      );
      await tester.pumpAndSettle();

      expect(find.text('R\$ 80,00'), findsOneWidget);
      expect(find.textContaining('Target: R\$ 100,00'), findsWidgets);
      expect(find.text('At target!'), findsOneWidget);

      // Recent first: Above (Dec 3) before Below (Dec 1).
      expect(
        tester.getTopLeft(find.text('Above Game')).dy,
        lessThan(tester.getTopLeft(find.text('Below Game')).dy),
      );
      await tester.tap(find.text('Best deal'));
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.text('Below Game')).dy,
        lessThan(tester.getTopLeft(find.text('Above Game')).dy),
      );

      await tester.longPress(find.text('Below Game'));
      await tester.pumpAndSettle();
      expect(find.text('Price history'), findsOneWidget);
      expect(find.textContaining('Nov 1'), findsOneWidget);
      expect(find.text('R\$ 120,00'), findsOneWidget);
    });

    testWidgets('settings: generic name, tap to edit, save and clear', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final provider = SettingsProvider(repository: SettingsRepository());
      await provider.loadSettings();
      await tester.pumpWidget(
        _app(const SettingsScreen(), [
          ChangeNotifierProvider<SettingsProvider>.value(value: provider),
        ]),
      );
      await tester.pumpAndSettle();
      expect(find.text('User'), findsOneWidget);

      await tester.tap(find.text('User'));
      await tester.pumpAndSettle();
      expect(find.text('Edit name'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Renato');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Renato'), findsOneWidget);
      expect(provider.userName, 'Renato');

      await tester.tap(find.text('Renato'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();
      expect(find.text('User'), findsOneWidget);
      expect(provider.userName, '');
    });

    testWidgets('add form saves current/target cents and seeds history', (
      tester,
    ) async {
      final repo = _FakeWishlistRepo();
      final provider = WishlistProvider(repository: repo);
      final router = GoRouter(
        initialLocation: '/add-wishlist',
        routes: [
          GoRoute(path: '/', builder: (_, _) => const SizedBox()),
          GoRoute(
            path: '/add-wishlist',
            builder: (_, _) => const AddWishlistScreen(),
          ),
        ],
      );
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<WishlistProvider>.value(value: provider),
          ],
          child: MaterialApp.router(
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: const [Locale('en')],
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Catan');
      await tester.ensureVisible(fields.at(3));
      await tester.enterText(fields.at(3), '1.234,56');
      await tester.ensureVisible(fields.at(4));
      await tester.enterText(fields.at(4), '999,90');
      await tester.tap(find.text('Add to wishlist').last);
      await tester.pumpAndSettle();

      final saved = repo.store.values.single;
      expect(saved.currentPriceCents, 123456);
      expect(saved.targetPriceCents, 99990);
      expect(saved.price, 'R\$ 1.234,56');
      expect(saved.priceHistory.single.cents, 123456);
    });

    testWidgets('edit form prefills prices and appends history on change', (
      tester,
    ) async {
      final repo = _FakeWishlistRepo();
      repo.store['a'] = _item(
        'a',
        current: 123456,
        target: 99990,
        history: [
          WishlistPriceEntry(recordedAt: DateTime(2026, 11, 1), cents: 130000),
        ],
      );
      final provider = WishlistProvider(repository: repo);
      final router = GoRouter(
        initialLocation: '/edit-wishlist/a',
        routes: [
          GoRoute(path: '/', builder: (_, _) => const SizedBox()),
          GoRoute(
            path: '/edit-wishlist/:id',
            builder: (_, state) =>
                AddWishlistScreen(itemId: state.pathParameters['id']),
          ),
        ],
      );
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<WishlistProvider>.value(value: provider),
          ],
          child: MaterialApp.router(
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: const [Locale('en')],
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('1.234,56'), findsWidgets);
      expect(find.text('999,90'), findsWidgets);

      final fields = find.byType(TextField);
      await tester.ensureVisible(fields.at(3));
      await tester.enterText(fields.at(3), '900,00');
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();

      final saved = repo.store['a']!;
      expect(saved.currentPriceCents, 90000);
      expect(saved.priceHistory.map((e) => e.cents), [130000, 90000]);
    });
  });
}
