/// Real navigation tests (P2-09): the production router
/// (`buildAppRouter`) pumped with seeded providers, asserting the
/// screen that actually renders for every route and the flows a
/// user taps through — replacing the purely structural route-table
/// asserts in app_router_test.dart as the safety net.
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:boardpocket/presentation/screens/screens.dart';
import 'package:boardpocket/presentation/widgets/bottom_tab_bar.dart';

import '../helpers/test_providers.dart';

void _phone(WidgetTester tester, {double width = 360}) {
  tester.view.physicalSize = Size(width * 3, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

/// Wishlist sort row overflows at phone width (P2-01, another
/// block); until that lands, wishlist routes render at 600dp so
/// this block's navigation asserts are not blocked by it.
double _widthFor(String route) => route.startsWith('/wishlist') ? 600 : 360;

/// Pumps a few frames without `pumpAndSettle`: several screens run
/// looping animations (loading/owl) that never settle.
Future<void> _pumpFrames(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pump(const Duration(milliseconds: 350));
}

Future<void> _open(
  WidgetTester tester, {
  String initialLocation = '/',
  Locale locale = const Locale('en'),
}) async {
  _phone(tester, width: _widthFor(initialLocation));
  await tester.pumpWidget(
    await routerTestApp(initialLocation: initialLocation, locale: locale),
  );
  await _pumpFrames(tester);
}

void main() {
  group('every route renders its screen', () {
    // path → screen type that must be on stage.
    final routes = <String, Type>{
      '/': CollectionScreen,
      '/add-game': CatalogSearchScreen,
      '/add-game/manual': AddGameScreen,
      '/edit-game/g1': AddGameScreen,
      '/game-detail/g1': GameDetailScreen,
      '/randomizer': RandomizerScreen,
      '/score': ScoreScreen,
      '/score-history': ScoreHistoryScreen,
      '/randomizer-finger': FingerPickerScreen,
      '/randomizer-name': NameDrawScreen,
      '/ranking': RankingScreen,
      '/randomizer-challenge': ChallengeScreen,
      '/randomizer-game': RandomGamePickerScreen,
      '/randomizer-dice': DiceRollerScreen,
      '/search-cover': CoverSearchScreen,
      '/wishlist': WishlistScreen,
      '/add-wishlist': AddWishlistScreen,
      '/edit-wishlist/w1': AddWishlistScreen,
      '/settings': SettingsScreen,
      '/privacy-policy': PrivacyPolicyScreen,
    };

    for (final entry in routes.entries) {
      testWidgets('${entry.key} → ${entry.value}', (tester) async {
        await _open(tester, initialLocation: entry.key);
        expect(find.byType(entry.value), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('screen content asserts', () {
    testWidgets('collection shows seeded game, counter and tabs', (
      tester,
    ) async {
      await _open(tester);
      expect(find.text('Collection'), findsWidgets);
      expect(find.text('Catan'), findsOneWidget);
      expect(find.text('1 game on the shelf'), findsOneWidget);
      expect(find.byType(BottomTabBar), findsOneWidget);
      expect(find.byKey(const ValueKey('add-game-fab')), findsOneWidget);
    });

    testWidgets('game detail shows title and stats', (tester) async {
      await _open(tester, initialLocation: '/game-detail/g1');
      expect(find.text('Catan'), findsWidgets);
      // 5 wins / 12 plays through the single percent helper.
      expect(find.text('42%'), findsWidgets);
    });

    testWidgets('wishlist shows item with formatted price', (tester) async {
      await _open(tester, initialLocation: '/wishlist');
      expect(find.text('Wingspan'), findsOneWidget);
      expect(find.text('R\$ 249,90'), findsWidgets);
    });

    testWidgets('settings renders in pt when locale is pt', (tester) async {
      await _open(
        tester,
        initialLocation: '/settings',
        locale: const Locale('pt'),
      );
      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(find.text('Ajustes'), findsWidgets);
    });
  });

  group('tap-through flows', () {
    testWidgets('bottom tabs switch collection → score → settings', (
      tester,
    ) async {
      // Wide surface: see _widthFor (P2-01 wishlist overflow).
      _phone(tester, width: 600);
      await tester.pumpWidget(await routerTestApp());
      await _pumpFrames(tester);
      expect(find.byType(CollectionScreen), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byType(BottomTabBar),
          matching: find.text('Score'),
        ),
      );
      await _pumpFrames(tester);
      expect(find.byType(ScoreScreen), findsOneWidget);

      // Wishlist opens from the Collection header heart (mockup).
      await tester.tap(
        find.descendant(
          of: find.byType(BottomTabBar),
          matching: find.text('Collection'),
        ),
      );
      await _pumpFrames(tester);
      await tester.tap(
        find.byKey(const ValueKey('collection-wishlist-button')),
      );
      await _pumpFrames(tester);
      expect(find.byType(WishlistScreen), findsOneWidget);
      expect(find.text('Wingspan'), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byType(BottomTabBar),
          matching: find.text('Settings'),
        ),
      );
      await _pumpFrames(tester);
      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(find.text('People'), findsWidgets);

      await tester.tap(
        find.descendant(
          of: find.byType(BottomTabBar),
          matching: find.text('Collection'),
        ),
      );
      await _pumpFrames(tester);
      expect(find.byType(CollectionScreen), findsOneWidget);
      expect(find.text('Catan'), findsWidgets);
    });

    testWidgets('tapping a game card opens its detail', (tester) async {
      await _open(tester);
      await tester.tap(find.text('Catan').first);
      await _pumpFrames(tester);
      expect(find.byType(GameDetailScreen), findsOneWidget);
      expect(find.text('Catan'), findsWidgets);
    });

    testWidgets('add-game FAB opens the catalog search', (tester) async {
      await _open(tester);
      await tester.tap(find.byKey(const ValueKey('add-game-fab')));
      await _pumpFrames(tester);
      expect(find.byType(CatalogSearchScreen), findsOneWidget);
    });

    testWidgets('unknown route shows 404 and returns home', (tester) async {
      await _open(tester, initialLocation: '/no-such-route');
      expect(find.byType(NotFoundScreen), findsOneWidget);

      await tester.tap(find.byType(FilledButton));
      await _pumpFrames(tester);
      expect(find.byType(CollectionScreen), findsOneWidget);
    });

    testWidgets('trailing slash deep link redirects to the route', (
      tester,
    ) async {
      await _open(tester, initialLocation: '/wishlist/');
      expect(find.byType(WishlistScreen), findsOneWidget);
    });
  });
}
