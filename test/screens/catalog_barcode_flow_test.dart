import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/data/catalog/catalog_service.dart';
import 'package:boardpocket/data/services/barcode_lookup_service.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/screens/catalog_search_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../helpers/fake_repositories.dart';

const _catalogJson = r'''
[
  {
    "nome": "Catan",
    "slug": "catan",
    "descricao": {"en": "Trade and build.", "ptbr": "Negocie e construa."},
    "regras_markdown": {"en": "## Setup", "ptbr": "## Preparação"},
    "link_capa": "",
    "verificacao": "verified"
  },
  {
    "nome": "Dixit",
    "slug": "dixit",
    "descricao": {"en": "Dreamlike cards.", "ptbr": "Cartas oníricas."},
    "regras_markdown": {"en": "## Setup", "ptbr": "## Preparação"},
    "link_capa": "",
    "verificacao": "verified"
  }
]
''';

class _FakeLookup extends BarcodeLookupService {
  _FakeLookup(this.result);
  final BarcodeLookupResult result;
  String? askedCode;

  @override
  Future<BarcodeLookupResult> lookup(String rawCode) async {
    askedCode = rawCode;
    return result;
  }
}

Widget _app(GameProvider provider, CatalogService service, _FakeLookup lookup) {
  final router = GoRouter(
    initialLocation: '/add-game',
    routes: [
      GoRoute(
        path: '/add-game',
        builder: (_, _) => CatalogSearchScreen(
          catalogService: service,
          barcodeLookup: lookup,
          scannerCameraBuilder: (context, onCode) => Center(
            child: ElevatedButton(
              onPressed: () => onCode('4006381333931'),
              child: const Text('simular leitura'),
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/add-game/manual',
        builder: (_, _) => const Scaffold(body: Text('manual-form')),
      ),
    ],
  );
  return ChangeNotifierProvider<GameProvider>.value(
    value: provider,
    child: MaterialApp.router(
      routerConfig: router,
      locale: const Locale('pt'),
      supportedLocales: const [Locale('en'), Locale('pt'), Locale('es')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    ),
  );
}

Future<void> _pump(
  WidgetTester tester,
  CatalogService service,
  _FakeLookup lookup,
) async {
  final provider = GameProvider(repository: MockGameRepository());
  await tester.runAsync(() => service.load());
  await tester.pumpWidget(_app(provider, service, lookup));
  await tester.pump();
}

Future<void> _scan(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('scan-barcode-button')));
  await tester.pumpAndSettle();
  expect(find.text('Escaneie o código da caixa'), findsOneWidget);
  await tester.tap(find.text('simular leitura'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('lookup hit pre-fills catalog search with the name', (
    tester,
  ) async {
    final service = CatalogService(loader: () async => _catalogJson);
    final lookup = _FakeLookup(
      const BarcodeLookupResult(
        BarcodeLookupStatus.found,
        name: 'Catan',
        brand: 'Kosmos',
      ),
    );
    await _pump(tester, service, lookup);
    await _scan(tester);

    expect(lookup.askedCode, '4006381333931');
    expect(find.text('Encontrado: Catan'), findsOneWidget);
    // Search field pre-filled and results filtered to the game.
    final field = tester.widget<TextField>(find.byType(TextField).first);
    expect(field.controller?.text, 'Catan');
    expect(find.text('Catan'), findsWidgets);
    expect(find.text('Dixit'), findsNothing);
  });

  testWidgets('lookup miss searches by code and offers manual register', (
    tester,
  ) async {
    final service = CatalogService(loader: () async => _catalogJson);
    final lookup = _FakeLookup(
      const BarcodeLookupResult(BarcodeLookupStatus.notFound),
    );
    await _pump(tester, service, lookup);
    await _scan(tester);

    final field = tester.widget<TextField>(find.byType(TextField).first);
    expect(field.controller?.text, '4006381333931');
    expect(find.textContaining('Não conseguimos identificar'), findsOneWidget);
    expect(find.text('Cadastrar manualmente'), findsWidgets);

    await tester.tap(find.text('Cadastrar manualmente').first);
    await tester.pumpAndSettle();
    expect(find.text('manual-form'), findsOneWidget);
  });
}
