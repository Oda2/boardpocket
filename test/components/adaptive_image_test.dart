import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:boardpocket/core/components/images/adaptive_image.dart';

import '../helpers/test_app.dart';

void main() {
  group('AdaptiveImage', () {
    testWidgets('shows placeholder when no image', (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          locale: testLocale,
          home: Scaffold(body: AdaptiveImage()),
        ),
      );

      expect(find.byType(CoverFallback), findsOneWidget);
    });

    testWidgets('shows placeholder when path is empty', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          locale: testLocale,
          home: Scaffold(body: AdaptiveImage(localPath: '')),
        ),
      );

      expect(find.byType(CoverFallback), findsOneWidget);
    });

    testWidgets('shows custom placeholder', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          locale: testLocale,
          home: Scaffold(
            body: AdaptiveImage(
              placeholder: Container(key: const Key('custom-placeholder')),
            ),
          ),
        ),
      );

      expect(find.byKey(const Key('custom-placeholder')), findsOneWidget);
    });

    testWidgets('shows error widget on load failure', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          locale: testLocale,
          home: Scaffold(body: AdaptiveImage(networkUrl: 'invalid-url')),
        ),
      );

      await tester.pump();
      expect(find.byType(CoverFallback), findsOneWidget);
    });

    testWidgets('applies border radius', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          locale: testLocale,
          home: Scaffold(
            body: AdaptiveImage(
              borderRadius: BorderRadius.all(Radius.circular(8)),
            ),
          ),
        ),
      );

      expect(find.byType(ClipRRect), findsOneWidget);
    });

    testWidgets('renders localPath as a network image when it is a url', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          locale: testLocale,
          home: Scaffold(
            body: AdaptiveImage(localPath: 'https://images.example/cover.jpg'),
          ),
        ),
      );

      // AdaptiveImage wraps the provider in a ResizeImage so huge photos are
      // decoded at display size rather than full resolution.
      final image = tester.widget<Image>(find.byType(Image));
      final resize = image.image as ResizeImage;
      expect(resize.imageProvider, isA<NetworkImage>());
      expect(
        (resize.imageProvider as NetworkImage).url,
        'https://images.example/cover.jpg',
      );
    });

    testWidgets('renders a local file path as a FileImage', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          locale: testLocale,
          home: Scaffold(body: AdaptiveImage(localPath: '/tmp/cover.jpg')),
        ),
      );

      final image = tester.widget<Image>(find.byType(Image));
      expect((image.image as ResizeImage).imageProvider, isA<FileImage>());
    });

    testWidgets('shows error widget when a remote url fails to load', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          locale: testLocale,
          home: Scaffold(
            body: AdaptiveImage(localPath: 'https://nope.invalid'),
          ),
        ),
      );

      await tester.pump();
      expect(find.byType(CoverFallback), findsOneWidget);
    });

    testWidgets('networkUrl takes precedence over localPath', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          locale: testLocale,
          home: Scaffold(
            body: AdaptiveImage(
              localPath: '/tmp/cover.jpg',
              networkUrl: 'https://images.example/preferred.jpg',
            ),
          ),
        ),
      );

      final image = tester.widget<Image>(find.byType(Image));
      final resize = image.image as ResizeImage;
      expect(resize.imageProvider, isA<NetworkImage>());
      expect(
        (resize.imageProvider as NetworkImage).url,
        'https://images.example/preferred.jpg',
      );
    });

    testWidgets('caps the decode width so huge photos stay cheap', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          locale: testLocale,
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 400,
              child: AdaptiveImage(
                localPath: 'https://images.example/huge.jpg',
              ),
            ),
          ),
        ),
      );

      final image = tester.widget<Image>(find.byType(Image));
      final resize = image.image as ResizeImage;
      final ratio = MediaQuery.of(tester.element(find.byType(Image)))
          .devicePixelRatio;
      final expected = (400 * ratio).ceil();

      expect(
        resize.width,
        expected > AdaptiveImage.kMaxDecodeWidth
            ? AdaptiveImage.kMaxDecodeWidth
            : expected,
      );
    });

    testWidgets(
      'inline data URI inside a dialog with Wrap lays out and stays tappable',
      (tester) async {
        // AlertDialog wraps its content in IntrinsicWidth. LayoutBuilder cannot
        // report dry layout/intrinsics, so a generated avatar (or any data URI
        // image) used to break dialog layout and then throw on hit test.
        const onePixelPng =
            'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk'
            '+A8AAQUBAScY42YAAAAASUVORK5CYII=';
        final dataUri = 'data:image/png;base64,$onePixelPng';
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            locale: testLocale,
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (dialogContext) => AlertDialog(
                        title: const Text('Tie'),
                        content: Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          children: [
                            AdaptiveImage(
                              localPath: dataUri,
                              width: 48,
                              height: 48,
                            ),
                            AdaptiveImage(
                              localPath: dataUri,
                              width: 48,
                              height: 48,
                            ),
                          ],
                        ),
                        actions: [
                          FilledButton(
                            onPressed: () => Navigator.of(dialogContext).pop(),
                            child: const Text('End'),
                          ),
                        ],
                      ),
                    ),
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Tie'), findsOneWidget);
        expect(find.byType(Image), findsNWidgets(2));
        expect(
          find.descendant(
            of: find.byType(AdaptiveImage),
            matching: find.byType(LayoutBuilder),
          ),
          findsNothing,
        );
        await tester.tap(find.text('End'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Tie'), findsNothing);
      },
    );

    testWidgets('explicitly sized image is dry-layout safe inside a dialog', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          locale: testLocale,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      title: const Text('Avatar'),
                      content: Wrap(
                        children: const [
                          AdaptiveImage(
                            localPath: '',
                            width: 48,
                            height: 48,
                            placeholder: SizedBox(width: 48, height: 48),
                          ),
                        ],
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(dialogContext).pop(),
                          child: const Text('Close'),
                        ),
                      ],
                    ),
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        find.descendant(
          of: find.byType(AdaptiveImage),
          matching: find.byType(LayoutBuilder),
        ),
        findsNothing,
      );
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'falls back to the incoming constraints when no width is given',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            locale: testLocale,
            home: Scaffold(
              body: SingleChildScrollView(
                child: AdaptiveImage(localPath: 'https://images.example/a.jpg'),
              ),
            ),
          ),
        );

        // A vertical scroll view leaves the WIDTH bounded (only the height is
        // unbounded), so the decode is capped instead of skipped.
        final image = tester.widget<Image>(find.byType(Image));
        final resize = image.image as ResizeImage;
        expect(resize.width, isNotNull);
        expect(resize.width, lessThanOrEqualTo(AdaptiveImage.kMaxDecodeWidth));
        expect(tester.takeException(), isNull);
      },
    );
  });
}
