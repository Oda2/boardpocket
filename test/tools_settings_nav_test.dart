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
import 'package:boardpocket/presentation/screens/tools_screen.dart';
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

  testWidgets('Tools hub holds Score Keeper and Wishlist', (tester) async {
    final router = GoRouter(
      initialLocation: '/tools',
      routes: [
        GoRoute(path: '/tools', builder: (_, _) => const ToolsScreen()),
        GoRoute(
          path: '/randomizer-score',
          builder: (_, _) => const Scaffold(body: Text('score-page')),
        ),
        GoRoute(
          path: '/wishlist',
          builder: (_, _) => const Scaffold(body: Text('wishlist-page')),
        ),
      ],
    );
    await tester.pumpWidget(_app(router));
    await tester.pumpAndSettle();
    expect(find.text('Ferramentas'), findsWidgets);
    expect(find.text('Placar'), findsOneWidget);
    expect(find.text('Lista de Desejos'), findsOneWidget);
    expect(find.byType(BottomTabBar), findsOneWidget);

    await tester.tap(find.text('Placar'));
    await tester.pumpAndSettle();
    expect(find.text('score-page'), findsOneWidget);

    router.go('/tools');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lista de Desejos'));
    await tester.pumpAndSettle();
    expect(find.text('wishlist-page'), findsOneWidget);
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
    expect(find.text('Placar'), findsNothing);
    expect(find.text('Pessoas'), findsNothing);
  });
}
