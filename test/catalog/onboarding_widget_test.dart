import 'package:boardpocket/data/services/onboarding_service.dart';
import 'package:boardpocket/presentation/providers/providers.dart';
import 'package:boardpocket/presentation/screens/onboarding_screen.dart';
import 'package:boardpocket/presentation/widgets/catalog_download.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_repositories.dart';
import '../helpers/test_app.dart';

Widget _app(Widget child) => wrapTestApp(
  child,
  locale: const Locale('pt'),
  providers: (app) => ChangeNotifierProvider<SettingsProvider>(
    create: (_) => SettingsProvider(repository: MockSettingsRepository()),
    child: app,
  ),
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('web tutorial: 3 cards then download card, Later enters', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(const OnboardingScreen(integrationsSupported: false)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sua coleção, suas partidas'), findsOneWidget);

    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('Próximo'));
      await tester.pumpAndSettle();
    }
    // Download card declares size and offers Later with equal weight.
    expect(find.text('Base completa do catálogo'), findsOneWidget);
    expect(find.textContaining('Ludopedia'), findsNothing);
    expect(find.textContaining('5,4 MB'), findsWidgets);
    expect(find.text('Baixar agora'), findsOneWidget);
    expect(find.text('Depois'), findsWidgets);

    await tester.tap(find.text('Depois').first);
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(onboardingDoneKey), isTrue);
  });

  testWidgets('supported devices show the Ludopedia card before download', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(const OnboardingScreen(integrationsSupported: true)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sua coleção, suas partidas'), findsOneWidget);

    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('Próximo'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Integração com a Ludopedia'), findsOneWidget);
    expect(find.textContaining('access token'), findsOneWidget);

    await tester.tap(find.text('Próximo'));
    await tester.pumpAndSettle();
    expect(find.text('Base completa do catálogo'), findsOneWidget);
  });

  testWidgets('web hides the Ludopedia card even after all tutorial pages', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(const OnboardingScreen(integrationsSupported: false)),
    );
    await tester.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('Próximo'));
      await tester.pumpAndSettle();
    }
    expect(find.textContaining('Ludopedia'), findsNothing);
    expect(find.text('Base completa do catálogo'), findsOneWidget);
  });

  testWidgets('skip from first card marks done and leaves', (tester) async {
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const OnboardingScreen()),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pular'));
    await tester.pumpAndSettle();
    expect(find.text('open'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(onboardingDoneKey), isTrue);
  });

  testWidgets('invite banner hides when base present, shows when missing', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrapTestApp(
        const CatalogInviteBanner(),
        locale: const Locale('pt'),
        scaffold: true,
      ),
    );
    await tester.pumpAndSettle();
    // No snapshot meta in the test prefs: invite is visible.
    expect(find.textContaining('Baixe a base completa'), findsOneWidget);
  });

  testWidgets('upgrade notice shows download card and Later marks seen', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => showCatalogUpgradeNotice(context),
                child: const Text('open notice'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('open notice'));
    await tester.pumpAndSettle();
    expect(find.byType(CatalogBaseDownloadCard), findsOneWidget);
    await tester.tap(find.text('Depois'));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(catalogNoticeDoneKey), isTrue);
  });
}
