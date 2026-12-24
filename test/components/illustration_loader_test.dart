import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:boardpocket/core/components/illustrations.dart';

import '../helpers/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('IllustrationLoader', () {
    setUp(IllustrationLoader.clearCache);

    test('decodes a bundled .webp.b64 asset into WebP bytes', () async {
      final bytes = await IllustrationLoader.load(
        'assets/illustrations/owl_empty_state.webp.b64',
      );

      expect(bytes, isNotNull);
      // RIFF....WEBP container signature.
      expect(ascii.decode(bytes!.sublist(0, 4)), 'RIFF');
      expect(ascii.decode(bytes.sublist(8, 12)), 'WEBP');
    });

    test('caches by asset path (same future, single decode)', () async {
      final first = IllustrationLoader.load(
        'assets/illustrations/meeples_banner.webp.b64',
      );
      final second = IllustrationLoader.load(
        'assets/illustrations/meeples_banner.webp.b64',
      );

      expect(identical(first, second), isTrue);
      expect(await first, isNotNull);

      IllustrationLoader.clearCache();
      final third = IllustrationLoader.load(
        'assets/illustrations/meeples_banner.webp.b64',
      );
      expect(identical(first, third), isFalse);
      expect(await third, isNotNull);
    });

    test('missing asset resolves to null instead of throwing', () async {
      final bytes = await IllustrationLoader.load(
        'assets/illustrations/does_not_exist.webp.b64',
      );
      expect(bytes, isNull);
    });
  });

  group('illustration widgets', () {
    testWidgets('OwlIllustration renders the decoded image', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          locale: testLocale,
          home: Scaffold(body: OwlIllustration(size: 120)),
        ),
      );
      // Asset loading is real async I/O; let it complete outside fake time.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();

      expect(find.byType(Image), findsOneWidget);
      final image = tester.widget<Image>(find.byType(Image));
      expect(image.width, 120);
      expect(image.height, 120);
    });

    testWidgets('MeeplesBanner clips to rounded corners at given height', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          locale: testLocale,
          home: Scaffold(body: MeeplesBanner(height: 80)),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();

      final clip = tester.widget<ClipRRect>(find.byType(ClipRRect));
      expect(clip.borderRadius, BorderRadius.circular(20));
      expect(tester.getSize(find.byType(MeeplesBanner)).height, 80);
    });

    testWidgets('PaperBackground keeps child above the texture', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          locale: testLocale,
          home: PaperBackground(child: Text('content')),
        ),
      );
      await tester.pump();
      expect(find.text('content'), findsOneWidget);
      expect(find.byType(Opacity), findsWidgets);
    });
  });
}
