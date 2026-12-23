import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:boardpocket/core/components/cards/list_item.dart';
import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/data/database/web_database.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/models/play_record.dart';
import 'package:boardpocket/data/models/wishlist_item.dart';
import 'package:boardpocket/data/repositories/game_repository.dart';
import 'package:boardpocket/data/repositories/interfaces/wishlist_repository_interface.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/session_timer_provider.dart';
import 'package:boardpocket/presentation/providers/wishlist_provider.dart';
import 'package:boardpocket/presentation/screens/game_detail_screen.dart';
import 'package:boardpocket/presentation/screens/wishlist_screen.dart';

import 'helpers/test_app.dart';

class _WishlistRepo implements IWishlistRepository {
  _WishlistRepo({this.items = const [], this.failCreate = false});

  final List<WishlistItem> items;
  final bool failCreate;

  @override
  Future<WishlistItem> create(WishlistItem item) async {
    if (failCreate) throw StateError('boom');
    return item;
  }

  @override
  Future<void> delete(String id) async {}
  @override
  Future<List<WishlistItem>> getAll() async => items;
  @override
  Future<WishlistItem?> getById(String id) async => null;
  @override
  Future<void> update(WishlistItem item) async {}
}

Game _game({String title = 'Catan'}) => Game(
  id: 'g1',
  title: title,
  players: '3-4',
  time: '60m',
  category: 'Family',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

const _delegates = [
  AppLocalizations.delegate,
  GlobalMaterialLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
  GlobalCupertinoLocalizations.delegate,
];

Widget _detailApp(WebDatabase db, _WishlistRepo repo) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<GameProvider>(
        create: (_) =>
            GameProvider(repository: GameRepository(databaseHelper: db)),
      ),
      ChangeNotifierProvider<SessionTimerProvider>(
        create: (_) => SessionTimerProvider(),
      ),
      ChangeNotifierProvider<WishlistProvider>(
        create: (_) => WishlistProvider(repository: repo),
      ),
    ],
    child: const MaterialApp(
      localizationsDelegates: _delegates,
      supportedLocales: [Locale('pt')],
      locale: Locale('pt'),
      home: GameDetailScreen(gameId: 'g1'),
    ),
  );
}

void main() {
  testWidgets('P1-18/19: ListItem actions wrap, badge unclipped, '
      'no overflow at 240px', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        locale: testLocale,
        home: Scaffold(
          body: SizedBox(
            width: 240,
            child: ListItem(
              title: 'Um título bem comprido de jogo de tabuleiro',
              subtitle: 'Adicionado em 1 de fev. de 2026',
              tag: 'Categoria muito longa',
              trailingText: 'R\$ 1.234,56',
              actions: [
                ListItemAction(
                  icon: Icons.shopping_cart,
                  tooltip: 'Buy',
                  onTap: () {},
                ),
                ListItemAction(icon: Icons.edit, tooltip: 'Edit', onTap: () {}),
                ListItemAction(
                  icon: Icons.delete,
                  tooltip: 'Delete',
                  onTap: () {},
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byIcon(Icons.shopping_cart), findsOneWidget);
    expect(find.byIcon(Icons.edit), findsOneWidget);
    expect(find.byIcon(Icons.delete), findsOneWidget);
    // Actions live in a Wrap (second line on narrow screens).
    expect(
      find.descendant(of: find.byType(ListItem), matching: find.byType(Wrap)),
      findsOneWidget,
    );
    // Badge stack does not clip the -4/-4 badge.
    final stack = tester.widget<Stack>(
      find
          .descendant(of: find.byType(ListItem), matching: find.byType(Stack))
          .first,
    );
    expect(stack.clipBehavior, Clip.none);
  });

  testWidgets('P1-19: wishlist legacy price formatted, locale date', (
    tester,
  ) async {
    final repo = _WishlistRepo(
      items: [
        WishlistItem(
          id: 'w1',
          title: 'Azul',
          price: '59.99',
          createdAt: DateTime(2026, 2, 1),
        ),
      ],
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<WishlistProvider>(
            create: (_) => WishlistProvider(repository: repo),
          ),
        ],
        child: const MaterialApp(
          localizationsDelegates: _delegates,
          supportedLocales: [Locale('pt')],
          locale: Locale('pt'),
          home: WishlistScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('R\$ 59,99'), findsOneWidget);
    expect(find.text('59.99'), findsNothing);
    expect(find.textContaining('Adicionado em'), findsOneWidget);
    expect(find.textContaining('01/02/2026'), findsNothing);
  });

  testWidgets('P1-20: detail reloads after returning from edit', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final db = WebDatabase();
    await db.insertGame(_game().toMap());
    final router = GoRouter(
      initialLocation: '/game-detail/g1',
      routes: [
        GoRoute(
          path: '/game-detail/:id',
          builder: (_, state) =>
              GameDetailScreen(gameId: state.pathParameters['id']!),
        ),
        GoRoute(
          path: '/edit-game/:id',
          builder: (context, _) => Scaffold(
            body: TextButton(
              onPressed: () async {
                await db.updateGame(
                  'g1',
                  _game(title: 'Catan Editado').toMap(),
                );
                if (context.mounted) context.pop();
              },
              child: const Text('salvar-e-voltar'),
            ),
          ),
        ),
      ],
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<GameProvider>(
            create: (_) =>
                GameProvider(repository: GameRepository(databaseHelper: db)),
          ),
          ChangeNotifierProvider<SessionTimerProvider>(
            create: (_) => SessionTimerProvider(),
          ),
          ChangeNotifierProvider<WishlistProvider>(
            create: (_) => WishlistProvider(repository: _WishlistRepo()),
          ),
        ],
        child: MaterialApp.router(
          localizationsDelegates: _delegates,
          supportedLocales: const [Locale('pt')],
          locale: const Locale('pt'),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Catan'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.edit));
    await tester.pumpAndSettle();
    await tester.tap(find.text('salvar-e-voltar'));
    await tester.pumpAndSettle();

    expect(find.text('Catan Editado'), findsOneWidget);
    expect(find.text('Catan'), findsNothing);
  });

  testWidgets('P1-21: add-to-wishlist failure shows save error', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final db = WebDatabase();
    await db.insertGame(_game().toMap());
    await tester.pumpWidget(_detailApp(db, _WishlistRepo(failCreate: true)));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Adicionar à wishlist'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(find.text('Adicionar à wishlist'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Adicionar à wishlist'));
    await tester.pumpAndSettle();

    expect(
      find.text('Não foi possível salvar. Tente novamente.'),
      findsOneWidget,
    );
    expect(find.textContaining('adicionado'), findsNothing);
  });

  testWidgets('P1-22: play history is lazy (ListView.builder)', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final db = WebDatabase();
    await db.insertGame(_game().toMap());
    for (var i = 0; i < 60; i++) {
      await db.insertPlayRecord(
        PlayRecord(
          id: 'p$i',
          gameId: 'g1',
          won: true,
          playedAt: DateTime(2026, 1, 1).add(Duration(days: i)),
        ).toMap(),
      );
    }
    await tester.pumpWidget(_detailApp(db, _WishlistRepo()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Partidas'));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView).last, const Offset(0, -800));
    await tester.pumpAndSettle();
    // Only the viewport (+ cache) rows are built, not all 60.
    final built = find.text('Vitória').evaluate().length;
    expect(built, greaterThan(0));
    expect(built, lessThan(60));
  });
}
