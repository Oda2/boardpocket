import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:boardpocket/core/di/dependency_injection.dart';
import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/main.dart';
import 'package:boardpocket/presentation/screens/startup_error_screen.dart';
import 'package:boardpocket/router/app_router.dart';

import 'helpers/fake_repositories.dart';

Widget localized(Widget child, {Locale locale = const Locale('pt')}) {
  return MaterialApp(
    locale: locale,
    supportedLocales: AppWithSettings.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: child,
  );
}

void main() {
  group('P1-43 startup failure is early and recoverable', () {
    testWidgets('bootstrap returns error app when DI throws', (tester) async {
      final app = await bootstrapApp(
        initDependencies: () async => throw StateError('boom'),
      );
      expect(app, isA<StartupErrorApp>());
      await tester.pumpWidget(app);
      await tester.pump();
      expect(find.byType(StartupErrorScreen), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });

    testWidgets('bootstrap returns the app when DI is ready', (tester) async {
      DependencyInjection().overrideRepositories(
        game: MockGameRepository(),
        wishlist: MockWishlistRepository(),
        player: MockPlayerRepository(),
        settings: MockSettingsRepository(),
      );
      final app = await bootstrapApp(initDependencies: () async {});
      expect(app, isA<MyApp>());
    });

    test('getProviders fails with StateError, not a null check', () {
      DependencyInjection().overrideRepositories();
      expect(DependencyInjection().isReady, isFalse);
      expect(getProviders, throwsStateError);
    });

    testWidgets('startup error screen retry fires', (tester) async {
      var retried = false;
      await tester.pumpWidget(
        localized(StartupErrorScreen(onRetry: () => retried = true)),
      );
      await tester.pump();
      expect(find.text('Não foi possível iniciar o BoardPocket'), findsOne);
      await tester.tap(find.text('Tentar novamente'));
      expect(retried, isTrue);
    });
  });

  group('P1-44 router 404 and guards', () {
    testWidgets('unknown route shows localized 404', (tester) async {
      final router = buildAppRouter(initialLocation: '/nao-existe');
      await tester.pumpWidget(
        MaterialApp.router(
          locale: const Locale('pt'),
          supportedLocales: AppWithSettings.supportedLocales,
          localizationsDelegates: AppWithSettings.localizationsDelegates,
          routerConfig: router,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(NotFoundScreen), findsOneWidget);
      expect(find.text('Página não encontrada'), findsOneWidget);
      expect(find.text('Voltar para a coleção'), findsOneWidget);
    });

    testWidgets('not found back button fires', (tester) async {
      var back = false;
      await tester.pumpWidget(
        localized(NotFoundScreen(onBackHome: () => back = true)),
      );
      await tester.pump();
      await tester.tap(find.text('Voltar para a coleção'));
      expect(back, isTrue);
    });
  });

  group('P1-45/46/47/48 infra guards', () {
    String read(String path) => File(path).readAsStringSync();

    test('coverage aligned at 90 everywhere', () {
      expect(read('Makefile'), contains('COVERAGE_MIN ?= 90'));
      expect(
        read('Makefile'),
        contains('ci: format-check analyze coverage-check'),
      );
      expect(read('tool/check_coverage.sh'), contains(r'MIN="${1:-90}"'));
    });

    test('google-services plugin and secret are gone', () {
      expect(
        read('android/settings.gradle.kts'),
        isNot(contains('id("com.google.gms.google-services")')),
      );
      final ci = File('.github/workflows/ci.yml');
      if (ci.existsSync()) {
        final content = ci.readAsStringSync();
        // The updated ci.yml is applied manually (no workflows permission
        // on the connection), so the secret decode only disappears once
        // it lands. Enforce its absence from then on, using the same
        // marker as the workflows guard below.
        if (content.contains('continue-on-error: true')) {
          expect(content, isNot(contains('GOOGLE_SERVICES')));
        }
      }
    });

    test('mlkit optional scripts are dontwarned for R8', () {
      // google_mlkit_text_recognition bundles only Latin but references
      // the optional per-script recognizers; without these rules the
      // release APK build fails in R8 (minifyReleaseWithR8) while debug
      // and tests stay green, so guard them here.
      if (!read('pubspec.yaml').contains('google_mlkit_text_recognition')) {
        return;
      }
      final rules = read('android/app/proguard-rules.pro');
      for (final script in ['chinese', 'devanagari', 'japanese', 'korean']) {
        expect(
          rules,
          contains('-dontwarn com.google.mlkit.vision.text.$script.**'),
          reason: 'missing R8 dontwarn for ML Kit $script recognizer',
        );
      }
    });

    test('play notes script writes per-locale files', () async {
      final dir = await Directory.systemTemp.createTemp('whatsnew');
      addTearDown(() => dir.delete(recursive: true));
      final result = await Process.run('python3', [
        'tool/play_release_notes.py',
        dir.path,
      ]);
      expect(result.exitCode, 0, reason: '${result.stderr}');
      for (final locale in ['pt-BR', 'en-US', 'es-ES']) {
        final file = File('${dir.path}/whatsnew-$locale');
        expect(file.existsSync(), isTrue, reason: locale);
        expect(file.readAsStringSync().trim().length, lessThanOrEqualTo(500));
      }
      // en-US must not be the Portuguese changelog text anymore.
      expect(
        File('${dir.path}/whatsnew-en-US').readAsStringSync(),
        isNot(contains('Coleção')),
      );
    });

    test('workflows: coveralls non-blocking, release builds, no macOS job', () {
      // Workflows are applied manually (no workflows permission on the
      // connection); skip until the updated files land, then enforce.
      final ci = read('.github/workflows/ci.yml');
      if (!ci.contains('continue-on-error: true')) {
        markTestSkipped('ci.yml manual update (P1-45/47) not applied yet');
        return;
      }
      expect(ci, contains('flutter build apk --release'));
      expect(ci, contains('flutter build web --release'));
      // macOS/iOS builds were intentionally dropped from CI to avoid scarce
      // macos-latest runners (see #51); guard against re-adding that job.
      expect(ci, isNot(contains('runs-on: macos-latest')));
      expect(ci, isNot(contains('flutter build ios --release --no-codesign')));
      expect(ci, isNot(contains('GOOGLE_SERVICES')));
      final release = read('.github/workflows/release.yml');
      if (release.contains('tool/play_release_notes.py')) {
        expect(release, contains('distribution/whatsnew'));
      }
    });
  });
}
