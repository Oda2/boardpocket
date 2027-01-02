import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:boardpocket/core/components/components.dart';
import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/models/wishlist_item.dart';
import 'package:boardpocket/data/repositories/interfaces/game_repository_interface.dart';
import 'package:boardpocket/data/repositories/interfaces/wishlist_repository_interface.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/wishlist_provider.dart';
import 'package:boardpocket/presentation/screens/add_game_screen.dart';
import 'package:boardpocket/presentation/screens/add_wishlist_screen.dart';
import 'package:boardpocket/presentation/screens/cover_search_screen.dart';
import 'package:boardpocket/presentation/screens/privacy_policy_screen.dart';
import 'package:boardpocket/presentation/screens/ranking_screen.dart';

class _GameRepo implements IGameRepository {
  Game? created;
  @override
  Future<Game> create(Game game) async => created = game;
  @override
  Future<List<Game>> getAll() async => created == null ? [] : [created!];
  @override
  Future<List<Game>> search(String query) async => [];
  @override
  Future<List<Game>> getByCategory(String category) async => [];
  @override
  Future<List<String>> getCategories() async => ['Strategy'];
  @override
  Future<Game?> getById(String id) async => created;
  @override
  Future<void> update(Game game) async => created = game;
  @override
  Future<void> delete(String id) async {}
  @override
  Future<void> recordPlay(String id, bool won, {int? durationMs}) async {}
}

class _WishlistRepo implements IWishlistRepository {
  WishlistItem? created;
  @override
  Future<WishlistItem> create(WishlistItem item) async => created = item;
  @override
  Future<List<WishlistItem>> getAll() async =>
      created == null ? [] : [created!];
  @override
  Future<WishlistItem?> getById(String id) async => created;
  @override
  Future<void> update(WishlistItem item) async => created = item;
  @override
  Future<void> delete(String id) async {}
}

Widget _app(Widget child, {Locale locale = const Locale('pt')}) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: const [Locale('en'), Locale('pt'), Locale('es')],
    home: child,
  );
}

void main() {
  group('etapa 4 i18n', () {
    test('all locales expose the same keys', () {
      final en = AppLocalizations.availableKeys(const Locale('en'));
      expect(AppLocalizations.availableKeys(const Locale('pt')), en);
      expect(AppLocalizations.availableKeys(const Locale('es')), en);
    });

    test('category display translates but stored value is untouched', () {
      final pt = AppLocalizations(const Locale('pt'));
      expect(pt.categoryLabel('Strategy'), 'Estratégia');
      expect(pt.categoryLabel('Co-op'), 'Cooperativo');
      expect(pt.categoryLabel('Custom'), 'Custom');
      expect(
        AppLocalizations(const Locale('es')).categoryLabel('Party'),
        'Fiesta',
      );
    });

    test('ranking and form strings are localized', () {
      final pt = AppLocalizations(const Locale('pt'));
      expect(pt.rankingGameSubtitle(9, 56), '9 partidas • 56% de vitórias');
      expect(pt.rankLabel(0), '1º');
      expect(pt.rankLabel(5), '');
      expect(pt.addedOn('01/02/2026'), 'Adicionado em 01/02/2026');
      expect(pt.pleaseEnterGameName, 'Digite o nome do jogo');
    });
  });

  testWidgets('privacy policy is honest about cover search (pt)', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const PrivacyPolicyScreen()));
    await tester.pumpAndSettle();
    expect(find.byType(PaperBackground), findsOneWidget);
    expect(find.textContaining('completamente offline'), findsNothing);
    await tester.scrollUntilVisible(
      find.textContaining('Uso de Rede'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('Wikimedia Commons'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('Dezembro de 2026'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('Dezembro de 2026'), findsOneWidget);
  });

  testWidgets('cover search starts in idle state, not no-results', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const CoverSearchScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Busque uma capa'), findsOneWidget);
    expect(find.text('Nenhuma imagem encontrada'), findsNothing);
    expect(find.byType(AppHeaderWithBack), findsOneWidget);
  });

  testWidgets('ranking uses paper background and official header', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(RankingScreen(repository: _GameRepo()), locale: const Locale('en')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(PaperBackground), findsOneWidget);
    expect(find.byType(AppHeader), findsOneWidget);
    expect(find.text('Ranking'), findsWidgets);
  });

  testWidgets('add game validates title and shows translated categories', (
    tester,
  ) async {
    final repo = _GameRepo();
    await tester.pumpWidget(
      ChangeNotifierProvider<GameProvider>.value(
        value: GameProvider(repository: repo),
        child: _app(const AddGameScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(AppHeaderWithBack), findsOneWidget);
    expect(find.text('Estratégia'), findsOneWidget);
    await tester.tap(find.text('Adicionar à Coleção').last);
    await tester.pumpAndSettle();
    expect(find.text('Digite o título do jogo'), findsNWidgets(2));
    expect(repo.created, isNull);
    await tester.enterText(find.byType(TextField).first, '  Catan  ');
    await tester.pumpAndSettle();
    expect(find.text('Digite o título do jogo'), findsOneWidget);
    // Category is a searchable combo now: open it and pick Festa.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('category-combo')),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(find.byKey(const ValueKey('category-combo')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('category-combo')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('category-search-field')),
      'festa',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('category-option-Party')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Adicionar à Coleção').last);
    await tester.pumpAndSettle();
    // Stored category stays the canonical English value.
    expect(repo.created?.category, 'Party');
    expect(repo.created?.title, 'Catan');
  });

  testWidgets('add wishlist validates name, urls and price inline', (
    tester,
  ) async {
    final repo = _WishlistRepo();
    await tester.pumpWidget(
      ChangeNotifierProvider<WishlistProvider>.value(
        value: WishlistProvider(repository: repo),
        child: _app(const AddWishlistScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Nome do Jogo'), findsOneWidget);
    await tester.tap(find.text('Adicionar à wishlist').last);
    await tester.pumpAndSettle();
    expect(find.text('Digite o nome do jogo'), findsNWidgets(2));

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Wingspan');
    await tester.enterText(fields.at(1), 'not-a-url');
    await tester.enterText(fields.at(3), '-5');
    await tester.tap(find.text('Adicionar à wishlist').last);
    await tester.pumpAndSettle();
    expect(
      find.text('Digite um link válido começando com http:// ou https://'),
      findsOneWidget,
    );
    expect(find.text('Digite um preço válido'), findsOneWidget);
    expect(repo.created, isNull);

    await tester.enterText(fields.at(1), 'https://example.com/c.jpg');
    await tester.enterText(fields.at(3), '59,90');
    await tester.tap(find.text('Adicionar à wishlist').last);
    await tester.pumpAndSettle();
    expect(repo.created?.title, 'Wingspan');
  });
}
