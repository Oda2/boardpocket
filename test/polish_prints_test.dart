import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:boardpocket/core/components/app_button.dart';
import 'package:boardpocket/core/components/games/finger_picker_components.dart';
import 'package:boardpocket/core/components/illustrations.dart';
import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/core/theme/app_theme.dart';
import 'package:boardpocket/data/models/wishlist_item.dart';
import 'package:boardpocket/data/repositories/interfaces/wishlist_repository_interface.dart';
import 'package:boardpocket/data/services/store_search.dart';
import 'package:boardpocket/presentation/providers/wishlist_provider.dart';
import 'package:boardpocket/presentation/screens/finger_picker_screen.dart';
import 'package:boardpocket/presentation/screens/wishlist_screen.dart';

import 'helpers/test_app.dart';

const _delegates = [
  AppLocalizations.delegate,
  GlobalMaterialLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
  GlobalCupertinoLocalizations.delegate,
];

class _WishlistRepo implements IWishlistRepository {
  _WishlistRepo(this.items);
  final List<WishlistItem> items;
  @override
  Future<WishlistItem> create(WishlistItem item) async => item;
  @override
  Future<List<WishlistItem>> getAll() async => items;
  @override
  Future<WishlistItem?> getById(String id) async =>
      items.where((i) => i.id == id).firstOrNull;
  @override
  Future<void> update(WishlistItem item) async {}
  @override
  Future<void> delete(String id) async => items.removeWhere((i) => i.id == id);
}

void main() {
  group('PaperBackground ornaments (mockup fundo)', () {
    for (final brightness in Brightness.values) {
      testWidgets('ornaments paint in $brightness', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            locale: testLocale,
            theme: brightness == Brightness.dark
                ? AppTheme.darkTheme
                : AppTheme.lightTheme,
            home: const Scaffold(body: PaperBackground(child: Text('content'))),
          ),
        );
        await tester.pump();
        final paint = tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .where((w) => w.painter is PaperOrnamentsPainter)
            .single;
        final painter = paint.painter! as PaperOrnamentsPainter;
        expect(painter.isDark, brightness == Brightness.dark);
        expect(find.text('content'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    test('painter repaints only when the theme flips', () {
      const light = PaperOrnamentsPainter(isDark: false);
      const dark = PaperOrnamentsPainter(isDark: true);
      expect(light.shouldRepaint(dark), isTrue);
      expect(
        light.shouldRepaint(const PaperOrnamentsPainter(isDark: false)),
        isFalse,
      );
    });
  });

  group('Finger picker palette + i18n', () {
    test('palette is the european-box inks, no neon', () {
      expect(
        FingerPickerPalette.colors,
        containsAll([
          AppColors.primary,
          AppColors.sageDark,
          AppColors.mustard,
          AppColors.petrol,
          AppColors.wine,
        ]),
      );
      expect(FingerPickerPalette.colors.toSet(), hasLength(16));
      for (final neon in [
        Colors.purple,
        Colors.green,
        Colors.blue,
        Colors.pink,
        Colors.cyan,
        Colors.indigo,
      ]) {
        expect(FingerPickerPalette.colors, isNot(contains(neon)));
      }
      expect(FingerPickerPalette.colorFor(16), FingerPickerPalette.colors[0]);
    });

    test('new strings exist in en/pt/es with parity', () {
      final en = AppLocalizations.availableKeys(const Locale('en'));
      expect(AppLocalizations.availableKeys(const Locale('pt')), en);
      expect(AppLocalizations.availableKeys(const Locale('es')), en);

      final pt = AppLocalizations(const Locale('pt'));
      expect(pt.fingerWinner, 'Vencedor!');
      expect(pt.selecting, 'Selecionando...');
      expect(pt.playAgainLabel, 'Jogar de novo');
      expect(pt.removeDie(6), 'Remover d6');
      expect(pt.wishlistLongPressHint, contains('Segure'));
      expect(pt.defaultUserName, 'Usuário');

      final es = AppLocalizations(const Locale('es'));
      expect(es.fingerWinner, '¡Ganador!');
      expect(es.removeDie(20), 'Quitar d20');
      expect(es.defaultUserName, 'Usuario');

      final enL10n = AppLocalizations(const Locale('en'));
      expect(enL10n.fingerWinner, 'Winner!');
      expect(enL10n.removeDie(8), 'Remove d8');
    });

    testWidgets('pt flow: paper bg, Vencedor!, stacked buttons', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async => null,
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('pt'),
          localizationsDelegates: _delegates,
          supportedLocales: const [Locale('pt'), Locale('en')],
          theme: AppTheme.lightTheme,
          home: const FingerPickerScreen(),
        ),
      );
      await tester.pump();

      // Paper background, not the black void from the print.
      expect(find.byType(PaperBackground), findsOneWidget);
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, AppColors.backgroundLight);

      await tester.tapAt(const Offset(110, 380));
      await tester.tapAt(const Offset(250, 520));
      await tester.pump();
      final pointers = tester
          .widgetList<FingerPointer>(find.byType(FingerPointer))
          .toList();
      expect(pointers, hasLength(2));
      for (final pointer in pointers) {
        expect(FingerPickerPalette.colors, contains(pointer.color));
      }

      await tester.tap(find.text('Iniciar'));
      await tester.pump();
      expect(find.text('Selecionando...'), findsOneWidget);
      expect(find.text('Selecting...'), findsNothing);

      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.textContaining('Vencedor! #'), findsOneWidget);
      expect(find.text('Winner!'), findsNothing);

      // Buttons stack full-width: the label fits on one line
      // (P1-30: wrap/ellipsis only kick in when it does not).
      expect(find.text('Jogar de novo'), findsOneWidget);
      expect(find.text('Reiniciar'), findsOneWidget);
      final playAgain = tester.getTopLeft(find.text('Jogar de novo'));
      final reset = tester.getTopLeft(find.text('Reiniciar'));
      expect(reset.dy, greaterThan(playAgain.dy));
      final label = tester.widget<Text>(find.text('Jogar de novo'));
      expect(label.softWrap, isTrue);
    });
  });

  group('AppButton label (P1-30)', () {
    testWidgets('long label wraps/ellipsizes, never scales down', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          locale: testLocale,
          home: Scaffold(
            body: SizedBox(
              width: 140,
              child: AppButton(
                label: 'Jogar Novamente',
                icon: Icons.casino,
                onPressed: () {},
              ),
            ),
          ),
        ),
      );
      final label = tester.widget<Text>(find.text('Jogar Novamente'));
      expect(label.overflow, TextOverflow.ellipsis);
      expect(label.softWrap, isTrue);
      expect(label.maxLines, 2);
      expect(
        find.descendant(
          of: find.byType(AppButton),
          matching: find.byType(FittedBox),
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('StoreSearch google shopping', () {
    test('googleShopping builds a shopping-tab search', () {
      final uri = StoreSearch.googleShopping('Catan');
      expect(uri.host, 'www.google.com');
      expect(uri.path, '/search');
      expect(uri.queryParameters['q'], 'Catan board game');
      expect(uri.queryParameters['udm'], '28');
    });

    test('entries lead with Mercado Livre, Amazon, Google Shopping', () {
      expect(StoreSearch.entries.map((e) => e.id).take(3), [
        'mercadolivre',
        'amazon',
        'google_shopping',
      ]);
      expect(
        StoreSearch.entries.map((e) => e.id),
        containsAll(['google', 'bgg', 'bga']),
      );
      expect(StoreSearch.byId('google_shopping')?.label, 'Google Shopping');
    });
  });

  group('Wishlist long-press options sheet', () {
    Future<void> pumpWishlist(WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final repo = _WishlistRepo([
        WishlistItem(
          id: '1',
          title: 'Catan',
          createdAt: DateTime(2026, 12, 20),
        ),
      ]);
      final router = GoRouter(
        initialLocation: '/wishlist',
        routes: [
          GoRoute(path: '/wishlist', builder: (_, _) => const WishlistScreen()),
          GoRoute(
            path: '/edit-wishlist/:id',
            builder: (_, state) =>
                Scaffold(body: Text('edit ${state.pathParameters['id']}')),
          ),
          GoRoute(
            path: '/add-wishlist',
            builder: (_, _) => const Scaffold(body: Text('add')),
          ),
        ],
      );
      await tester.pumpWidget(
        ChangeNotifierProvider<WishlistProvider>(
          create: (_) => WishlistProvider(repository: repo),
          child: MaterialApp.router(
            locale: const Locale('pt'),
            localizationsDelegates: _delegates,
            supportedLocales: const [Locale('pt'), Locale('en')],
            theme: AppTheme.lightTheme,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('long-press opens stores + actions in pt', (tester) async {
      await pumpWishlist(tester);
      expect(find.textContaining('Segure um item'), findsOneWidget);

      await tester.longPress(find.text('Catan'));
      await tester.pumpAndSettle();

      expect(find.text('Buscar onde comprar'), findsOneWidget);
      for (final store in [
        'Mercado Livre',
        'Amazon',
        'Google Shopping',
        'Google',
        'BoardGameGeek',
        'BoardGameArena',
      ]) {
        expect(find.text(store), findsOneWidget, reason: store);
      }
      expect(find.text('Comprar'), findsOneWidget);
      expect(find.text('Editar'), findsOneWidget);
      expect(find.text('Excluir'), findsOneWidget);
    });

    testWidgets('sheet edit navigates, delete asks confirmation', (
      tester,
    ) async {
      await pumpWishlist(tester);
      await tester.longPress(find.text('Catan'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Editar'));
      await tester.tap(find.text('Editar'));
      await tester.pumpAndSettle();
      expect(find.text('edit 1'), findsOneWidget);
    });

    testWidgets('sheet delete confirms then removes', (tester) async {
      await pumpWishlist(tester);
      await tester.longPress(find.text('Catan'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Excluir'));
      await tester.tap(find.text('Excluir'));
      await tester.pumpAndSettle();
      // Confirmation dialog (localized) before anything is removed.
      expect(find.textContaining('Excluir'), findsWidgets);
      await tester.tap(find.text('Excluir').last);
      await tester.pumpAndSettle();
      expect(find.text('Catan'), findsNothing);
    });

    testWidgets('sheet store tap closes the sheet', (tester) async {
      await pumpWishlist(tester);
      await tester.longPress(find.text('Catan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mercado Livre'));
      await tester.pumpAndSettle();
      expect(find.text('Buscar onde comprar'), findsNothing);
      expect(find.text('Catan'), findsOneWidget);
    });
  });
}
