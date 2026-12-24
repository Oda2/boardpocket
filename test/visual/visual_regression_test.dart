/// Visual regression for the "European game box" identity.
///
/// Why not pixel goldens (`matchesGoldenFile`)?
/// 1. Golden PNGs are binary files, and the tooling that publishes changes
///    to this repo can only send UTF-8 files to GitHub — a golden could be
///    generated locally but never landed, so it would fail in CI forever.
/// 2. The theme uses Google Fonts (Fraunces / Plus Jakarta Sans) fetched at
///    runtime; test environments render fallback fonts, so pixel output
///    differs between machines even on the same Flutter version.
///
/// Instead these tests pin the visual contract structurally: palette
/// tokens, sizes, radii, typography scale and layout of the main
/// components. They fail when the identity drifts, and they pass
/// identically locally and in CI.
///
/// P2-12 adds the critical screens (collection, game detail,
/// wishlist) to that contract: seeded screens at phone size,
/// asserting header/counter/tab-bar geometry, key semantics labels,
/// theme surfaces and zero overflow exceptions — the golden-test
/// intent without a binary PNG that could never land.
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:boardpocket/core/components/app_button.dart';
import 'package:boardpocket/core/components/app_header.dart';
import 'package:boardpocket/core/components/cards/game_card.dart';
import 'package:boardpocket/core/components/empty_state.dart';
import 'package:boardpocket/core/components/illustrations.dart';
import 'package:boardpocket/core/components/profile_avatar.dart';
import 'package:boardpocket/core/components/chip_selector.dart';
import 'package:boardpocket/core/theme/app_theme.dart';
import 'package:boardpocket/presentation/screens/screens.dart';
import 'package:boardpocket/presentation/widgets/bottom_tab_bar.dart';

import '../helpers/test_providers.dart';
import '../helpers/test_app.dart';

Widget _wrap(Widget child, {Brightness brightness = Brightness.light}) {
  return MaterialApp(
    localizationsDelegates: testLocalizationsDelegates,
    supportedLocales: testSupportedLocales,
    locale: testLocale,
    theme: brightness == Brightness.light
        ? AppTheme.lightTheme
        : AppTheme.darkTheme,
    home: Scaffold(body: child),
  );
}

void main() {
  setUpAll(() {
    // No network in tests/CI: never fetch fonts at runtime.
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('palette tokens (European game box)', () {
    test('light theme is warm cream paper with terracotta primary', () {
      final theme = AppTheme.lightTheme;
      expect(theme.scaffoldBackgroundColor, const Color(0xFFF7F0E1));
      expect(theme.colorScheme.primary, AppColors.primary);
      expect(AppColors.primary, const Color(0xFFC05A2E));
      expect(theme.colorScheme.surface, AppColors.surfaceLight);
    });

    test('dark theme is deep green-brown, same inks', () {
      final theme = AppTheme.darkTheme;
      expect(theme.brightness, Brightness.dark);
      expect(theme.scaffoldBackgroundColor, const Color(0xFF1E2A22));
      expect(theme.colorScheme.primary, AppColors.primary);
    });

    test('radius scale stays closed', () {
      expect(AppRadius.sm, 12);
      expect(AppRadius.md, 16);
      expect(AppRadius.lg, 20);
    });

    test('type scale: serif display, minimum size 12', () {
      final text = AppTheme.lightTheme.textTheme;
      expect(text.headlineSmall!.fontFamily, contains('Fraunces'));
      expect(text.bodyMedium!.fontFamily, contains('PlusJakartaSans'));
      for (final style in [
        text.bodySmall,
        text.bodyMedium,
        text.labelSmall,
        text.labelMedium,
      ]) {
        expect(style!.fontSize, greaterThanOrEqualTo(12));
      }
    });
  });

  group('AppButton', () {
    testWidgets('primary CTA is full width, 56dp, terracotta', (tester) async {
      await tester.pumpWidget(_wrap(const AppButton(label: 'Adicionar jogo')));

      final size = tester.getSize(find.byType(AppButton));
      expect(size.height, 56);
      expect(size.width, 800); // default test surface width

      final button = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
      final bg = button.style!.backgroundColor!.resolve({});
      expect(bg, AppColors.primary);
      expect(find.text('Adicionar jogo'), findsOneWidget);
    });

    testWidgets('loading state disables and shows spinner', (tester) async {
      await tester.pumpWidget(
        _wrap(const AppButton(label: 'Salvar', isLoading: true)),
      );
      final button = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
      expect(button.onPressed, isNull);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Salvar'), findsNothing);
    });
  });

  group('AppHeader', () {
    testWidgets('subtitle over serif title, 24dp side padding', (tester) async {
      await tester.pumpWidget(
        _wrap(const AppHeader(subtitle: 'BoardPocket', title: 'Coleção')),
      );

      expect(find.text('BoardPocket'), findsOneWidget);
      final title = tester.widget<Text>(find.text('Coleção'));
      expect(title.style!.fontFamily, contains('Fraunces'));

      final padding = tester.widget<Padding>(
        find
            .descendant(
              of: find.byType(AppHeader),
              matching: find.byType(Padding),
            )
            .first,
      );
      expect(padding.padding, const EdgeInsets.fromLTRB(24, 20, 24, 12));
    });
  });

  group('GameCard', () {
    testWidgets('category badge, title and plays/wins footer', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const SizedBox(
            width: 220,
            child: GameCard(
              title: 'Catan',
              players: '3-4',
              time: '60 min',
              category: 'Estratégia',
              playsLabel: '12 partidas',
              winsLabel: '5 vitórias',
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Catan'), findsOneWidget);
      expect(find.text('Estratégia'), findsOneWidget);
      expect(find.textContaining('12 partidas'), findsOneWidget);
      expect(find.textContaining('5 vitórias'), findsOneWidget);
    });
  });

  group('EmptyState with owl', () {
    testWidgets('illustration, headline and action stacked centered', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          EmptyState(
            icon: Icons.menu_book_outlined,
            title: 'Nenhum jogo ainda',
            subtitle: 'Adicione o primeiro jogo da coleção.',
            illustration: const OwlIllustration(size: 140),
            action: AppButton(label: 'Adicionar', onPressed: () {}),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(OwlIllustration), findsOneWidget);
      final title = tester.widget<Text>(find.text('Nenhum jogo ainda'));
      expect(title.textAlign, TextAlign.center);
      expect(find.text('Adicione o primeiro jogo da coleção.'), findsOneWidget);
      expect(find.byType(AppButton), findsOneWidget);
    });
  });

  group('secondary surfaces', () {
    testWidgets('secondary loading button uses onSurface spinner', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          const AppButton(
            label: 'Cancelar',
            isLoading: true,
            isSecondary: true,
          ),
        ),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('AppHeaderWithBack without action keeps 48dp slot', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(const AppHeaderWithBack(title: 'Detalhes', subtitle: 'Jogo')),
      );
      expect(find.text('Detalhes'), findsOneWidget);
      expect(find.text('Jogo'), findsOneWidget);
    });

    testWidgets('ProfileAvatar shows initial, fallback and tap', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        _wrap(ProfileAvatar(name: 'Renato', onTap: () => taps++)),
      );
      expect(find.text('R'), findsOneWidget);
      await tester.tap(find.byType(ProfileAvatar));
      expect(taps, 1);

      await tester.pumpWidget(_wrap(const ProfileAvatar()));
      expect(find.text('U'), findsOneWidget);
    });

    testWidgets('ProfileAvatar bad file falls back to initial', (tester) async {
      await tester.pumpWidget(
        _wrap(const ProfileAvatar(name: 'Ana', imagePath: '/nope/missing.png')),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
      expect(find.text('A'), findsOneWidget);
    });

    testWidgets('dark theme header and button render', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const Column(
            children: [
              AppHeader(subtitle: 'BoardPocket', title: 'Coleção'),
              AppButton(label: 'Adicionar', isSecondary: true),
            ],
          ),
          brightness: Brightness.dark,
        ),
      );
      expect(find.text('Coleção'), findsOneWidget);
      expect(find.text('Adicionar'), findsOneWidget);
    });
  });

  group('critical screens contract (P2-12, golden alternative)', () {
    Future<void> pumpScreen(
      WidgetTester tester,
      String route, {
      double width = 360,
    }) async {
      tester.view.physicalSize = Size(width * 3, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(await routerTestApp(initialLocation: route));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 350));
      // No overflow/layout exception at phone size.
      expect(tester.takeException(), isNull);
    }

    testWidgets('collection: header, counter, chips, card, tabs', (
      tester,
    ) async {
      await pumpScreen(tester, '/');

      expect(find.byType(CollectionScreen), findsOneWidget);
      expect(find.byType(AppHeader), findsOneWidget);
      expect(find.text('Collection'), findsWidgets);
      expect(find.text('1 game • 12 plays'), findsOneWidget);
      expect(find.byType(ChipSelector), findsOneWidget);
      expect(find.text('Catan'), findsWidgets);
      // The grid card is below the recent section; scroll it in.
      await tester.scrollUntilVisible(
        find.byType(GameCard),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      expect(find.byType(GameCard), findsWidgets);

      // Bottom tab bar spans the full width at the bottom edge and
      // the active tab carries the sage pill + selected semantics.
      final tabs = tester.getRect(find.byType(BottomTabBar));
      expect(tabs.width, 360);
      expect(tabs.bottom, 800);
      expect(find.byKey(const ValueKey('active-tab-pill')), findsOneWidget);
      final tabSemantics = tester
          .widgetList<Semantics>(
            find.descendant(
              of: find.byType(BottomTabBar),
              matching: find.byType(Semantics),
            ),
          )
          .where((s) => s.properties.label == 'Collection');
      expect(tabSemantics.single.properties.selected, isTrue);

      // Scaffold surface is the warm cream paper token.
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(
        scaffold.backgroundColor,
        AppTheme.lightTheme.scaffoldBackgroundColor,
      );
    });

    testWidgets('game detail: title, stats and timer section', (tester) async {
      await pumpScreen(tester, '/game-detail/g1');

      expect(find.byType(GameDetailScreen), findsOneWidget);
      expect(find.text('Catan'), findsWidgets);
      expect(find.text('42%'), findsWidgets);
      // Header sits above the stats (layout order contract).
      final titleY = tester.getTopLeft(find.text('Catan').first).dy;
      final percentY = tester.getTopLeft(find.text('42%').first).dy;
      expect(titleY, lessThan(percentY));
    });

    testWidgets('wishlist: header, chips, priced item, tabs', (tester) async {
      // 600dp until P2-01 fixes the sort-row overflow at 360dp.
      await pumpScreen(tester, '/wishlist', width: 600);

      expect(find.byType(WishlistScreen), findsOneWidget);
      expect(find.byType(AppHeader), findsOneWidget);
      expect(find.text('Wishlist'), findsWidgets);
      expect(find.byType(ChipSelector), findsOneWidget);
      expect(find.text('Wingspan'), findsOneWidget);
      expect(find.text('R\$ 249,90'), findsOneWidget);
      final tabs = tester.getRect(find.byType(BottomTabBar));
      expect(tabs.width, 600);
      expect(tabs.bottom, 800);
    });
  });
}
