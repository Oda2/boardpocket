import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/data/catalog/catalog_service.dart';
import 'package:boardpocket/data/models/wishlist_item.dart';
import 'package:boardpocket/data/repositories/interfaces/wishlist_repository_interface.dart';
import 'package:boardpocket/presentation/providers/wishlist_provider.dart';
import 'package:boardpocket/presentation/screens/add_wishlist_screen.dart';

class _Repo implements IWishlistRepository {
  @override
  Future<WishlistItem> create(WishlistItem item) async => item;
  @override
  Future<List<WishlistItem>> getAll() async => [];
  @override
  Future<WishlistItem?> getById(String id) async => null;
  @override
  Future<void> update(WishlistItem item) async {}
  @override
  Future<void> delete(String id) async {}
}

void main() {
  testWidgets('catalog suggestion fills title', (tester) async {
    final catalog = CatalogService(
      loader: () async => jsonEncode([
        {
          'nome': 'Catan',
          'slug': 'catan',
          'link_capa': '',
          'descricao': {'en': 'Trade and build.'},
          'regras_markdown': {
            'en':
                '---\nplayer_count: "3-4"\nplay_time: "60 min"\n---\n## Rules',
          },
        },
      ]),
    );
    await tester.runAsync(() => catalog.load());
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => WishlistProvider(repository: _Repo()),
        child: MaterialApp(
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('en')],
          home: AddWishlistScreen(catalogService: catalog),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(find.byType(TextField).first, 'cat');
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Catan'), findsOneWidget);
    await tester.tap(find.text('Catan'));
    await tester.pump(const Duration(milliseconds: 300));
    final fields = tester.widgetList<TextField>(find.byType(TextField));
    expect(fields.first.controller!.text, 'Catan');
  });
}
