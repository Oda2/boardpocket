import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/presentation/providers/settings_provider.dart';
import 'package:boardpocket/presentation/screens/randomizer_screen.dart';
import 'package:boardpocket/presentation/screens/settings_screen.dart';
import 'package:boardpocket/presentation/widgets/bottom_tab_bar.dart';

import 'helpers/fake_repositories.dart';

Widget _app(GoRouter router) => MaterialApp.router(
  routerConfig: router,
  locale: const Locale('pt'),
  supportedLocales: const [Locale('en'), Locale('pt'), Locale('es')],
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Bottom bar: Coleção, Placar, Sorteador, Ajustes', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(
            bottomNavigationBar: BottomTabBar(activeRoute: '/'),
            body: Text('collection-page'),
          ),
        ),
        GoRoute(
          path: '/score',
          builder: (_, _) => const Scaffold(body: Text('score-page')),
        ),
        GoRoute(
          path: '/randomizer',
          builder: (_, _) => const Scaffold(body: Text('randomizer-page')),
        ),
        GoRoute(
          path: '/settings',
          builder: (_, _) => const Scaffold(body: Text('settings-page')),
        ),
      ],
    );
    await tester.pumpWidget(_app(router));
    await tester.pumpAndSettle();
    for (final label in ['Coleção', 'Placar', 'Sorteador', 'Ajustes']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('Ferramentas'), findsNothing);

    await tester.tap(find.text('Placar'));
    await tester.pumpAndSettle();
    expect(find.text('score-page'), findsOneWidget);

    router.go('/');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sorteador'));
    await tester.pumpAndSettle();
    expect(find.text('randomizer-page'), findsOneWidget);
  });

  testWidgets('Settings has the Manage people entry', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final router = GoRouter(
      initialLocation: '/settings',
      routes: [
        GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
        GoRoute(
          path: '/people',
          builder: (_, _) => const Scaffold(body: Text('people-page')),
        ),
        GoRoute(
          path: '/ranking',
          builder: (_, _) => const Scaffold(body: Text('ranking-page')),
        ),
      ],
    );
    await tester.pumpWidget(
      ChangeNotifierProvider<SettingsProvider>(
        create: (_) => SettingsProvider(repository: MockSettingsRepository()),
        child: _app(router),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Gerenciar pessoas'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Gerenciar pessoas'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Gerenciar pessoas'));
    await tester.pumpAndSettle();
    expect(find.text('people-page'), findsOneWidget);
  });

  testWidgets('Randomizer no longer lists Score Keeper or People', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: '/randomizer',
      routes: [
        GoRoute(
          path: '/randomizer',
          builder: (_, _) => const RandomizerScreen(),
        ),
      ],
    );
    await tester.pumpWidget(_app(router));
    await tester.pumpAndSettle();
    expect(find.byType(RandomizerScreen), findsOneWidget);
    // Placar is a bottom tab now, not a Randomizer card.
    expect(find.text('Placar'), findsOneWidget);
    expect(find.text('Pessoas'), findsNothing);
  });
}
