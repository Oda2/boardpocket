/// Plan P2 bloco C (P2-09..P2-14) unit/widget coverage:
/// category normalization, single format helpers and the localized
/// test-app helper. Navigation lives in
/// test/router/app_navigation_test.dart, the visual contract in
/// test/visual/visual_regression_test.dart, and the former backup
/// skips in test/services/backup_service_files_test.dart.
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:boardpocket/core/components/session_timer.dart';
import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/core/utils/category_normalize.dart';
import 'package:boardpocket/core/utils/display_format.dart';
import 'package:boardpocket/core/utils/price_format.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/models/wishlist_item.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/wishlist_provider.dart';

import 'helpers/fake_repositories.dart';
import 'helpers/test_app.dart';

Game _game(String id, String category) {
  final now = DateTime(2026, 12, 1);
  return Game(
    id: id,
    title: 'Game $id',
    players: '2-4',
    time: '60m',
    category: category,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  group('P2-13 category normalization', () {
    test('fold ignores case, accents and spacing', () {
      expect(foldCategory('  Estratégia '), 'estrategia');
      expect(foldCategory('ESTRATEGIA'), 'estrategia');
      expect(foldCategory('deck_building'), 'deck building');
      expect(foldCategory('Sci-Fi'), 'sci-fi');
    });

    test('locale variants share one key and canonical value', () {
      for (final variant in [
        'Strategy',
        'strategy',
        'Estratégia',
        'ESTRATÉGIA',
      ]) {
        expect(categoryKey(variant), 'strategy', reason: variant);
        expect(canonicalCategory(variant), 'Strategy', reason: variant);
      }
      expect(sameCategory('Festa', 'party'), isTrue);
      expect(sameCategory('COOP', 'Co-op'), isTrue);
      expect(sameCategory('Família', 'Family'), isTrue);
      expect(sameCategory('Strategy', 'Party'), isFalse);
    });

    test('custom categories keep first spelling, dedupe by fold', () {
      expect(
        dedupeCategories([
          'Estratégia',
          'strategy',
          'STRATEGY',
          'Sci-Fi',
          'sci-fi',
          '  ',
          '',
          'Festa',
          'Party',
        ]),
        ['Party', 'Sci-Fi', 'Strategy'],
      );
      expect(canonicalCategory('  Sci-Fi '), 'Sci-Fi');
    });

    test('localized label agrees with normalization', () {
      final pt = AppLocalizations(const Locale('pt'));
      expect(pt.categoryLabel('strategy'), 'Estratégia');
      expect(pt.categoryLabel('ESTRATÉGIA'), 'Estratégia');
      expect(pt.categoryLabel('coop'), 'Cooperativo');
      expect(pt.categoryLabel('deck_building'), 'Deck building');
      final en = AppLocalizations(const Locale('en'));
      expect(en.categoryLabel('Festa'), 'Party');
    });

    test('game provider: one chip, filter matches every variant', () async {
      final repo = MockGameRepository();
      await repo.create(_game('1', 'Estratégia'));
      await repo.create(_game('2', 'strategy'));
      await repo.create(_game('3', 'Party'));
      await repo.create(_game('4', ''));
      final provider = GameProvider(repository: repo);
      await provider.loadGames();

      expect(provider.categories, ['Party', 'Strategy']);

      provider.setCategory('ESTRATÉGIA');
      expect(provider.selectedCategory, 'Strategy');
      expect(provider.filteredGames.map((g) => g.id), containsAll(['1', '2']));
      expect(provider.filteredGames, hasLength(2));

      provider.setCategory(GameProvider.allCategories);
      expect(provider.filteredGames, hasLength(4));
    });

    test('wishlist provider: one chip, filter matches variants', () async {
      final repo = MockWishlistRepository();
      final now = DateTime(2026, 12, 1);
      await repo.create(
        WishlistItem(id: '1', title: 'A', category: 'Família', createdAt: now),
      );
      await repo.create(
        WishlistItem(id: '2', title: 'B', tag: 'family', createdAt: now),
      );
      await repo.create(
        WishlistItem(id: '3', title: 'C', category: 'Euro', createdAt: now),
      );
      final provider = WishlistProvider(repository: repo);
      await provider.loadItems();

      expect(provider.categories, ['Euro', 'Family']);
      provider.setCategory('FAMÍLIA');
      expect(provider.selectedCategory, 'Family');
      expect(provider.filteredItems.map((i) => i.id), containsAll(['1', '2']));
      expect(provider.filteredItems, hasLength(2));
    });
  });

  group('P2-14 single format helpers', () {
    test('clock duration', () {
      expect(formatClockDuration(Duration.zero), '00:00');
      expect(
        formatClockDuration(const Duration(minutes: 4, seconds: 32)),
        '04:32',
      );
      expect(
        formatClockDuration(const Duration(hours: 1, minutes: 4, seconds: 32)),
        '1:04:32',
      );
      expect(formatClockDuration(const Duration(seconds: -5)), '00:00');
      // SessionTimer.format is the same helper now.
      expect(
        SessionTimer.format(const Duration(minutes: 4, seconds: 32)),
        formatClockDuration(const Duration(minutes: 4, seconds: 32)),
      );
    });

    test('percent', () {
      expect(formatPercent(0), '0%');
      expect(formatPercent(41.666), '42%');
      expect(formatPercent(100), '100%');
    });

    test('price/date/counters stay on their single helpers', () {
      expect(formatBrl(24990), 'R\$ 249,90');
      final pt = AppLocalizations(const Locale('pt'));
      expect(pt.collectionCounter(1, 1), '1 jogo • 1 partida');
      expect(pt.fingerCountLabel(1), '1 dedo');
      expect(pt.fingerCountLabel(3), '3 dedos');
      final en = AppLocalizations(const Locale('en'));
      expect(en.fingerCountLabel(1), '1 finger');
      expect(en.fingerCountLabel(2), '2 fingers');
    });
  });

  group('P2-10 localized test helper', () {
    testWidgets('wrapTestApp installs delegates and explicit locale', (
      tester,
    ) async {
      late BuildContext captured;
      await pumpTestApp(
        tester,
        Builder(
          builder: (context) {
            captured = context;
            return Text(AppLocalizations.of(context).collection);
          },
        ),
        scaffold: true,
      );
      await tester.pump();
      expect(find.text('Collection'), findsOneWidget);
      expect(Localizations.localeOf(captured), const Locale('en'));
      final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.localizationsDelegates, testLocalizationsDelegates);
      expect(app.supportedLocales, testSupportedLocales);
      expect(app.locale, testLocale);
    });

    testWidgets('wrapTestApp honors a pt locale', (tester) async {
      await pumpTestApp(
        tester,
        Builder(
          builder: (context) => Text(AppLocalizations.of(context).collection),
        ),
        locale: const Locale('pt'),
        scaffold: true,
      );
      await tester.pump();
      expect(find.text('Coleção'), findsOneWidget);
    });
  });
}
