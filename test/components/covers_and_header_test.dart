import 'package:boardpocket/core/components/app_header.dart';
import 'package:boardpocket/core/components/illustrations.dart';
import 'package:boardpocket/core/components/images/adaptive_image.dart';
import 'package:boardpocket/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child, {Brightness brightness = Brightness.light}) {
  return MaterialApp(
    theme: brightness == Brightness.dark
        ? AppTheme.darkTheme
        : AppTheme.lightTheme,
    home: Scaffold(body: child),
  );
}

void main() {
  group('cover URL handling', () {
    test('upgrades geekdo micro to large', () {
      const url =
          'https://cf.geekdo-images.com/abc__micro/img/x=/fit-in/64x64/filters:strip_icc()/pic1.jpg';
      expect(
        AdaptiveImage.upgradeGeekdoUrl(url),
        'https://cf.geekdo-images.com/abc__large/img/x=/fit-in/1024x1024/filters:strip_icc()/pic1.jpg',
      );
    });

    test('non-geekdo and non-micro URLs are not upgraded', () {
      expect(
        AdaptiveImage.upgradeGeekdoUrl('https://example.com/a.jpg'),
        isNull,
      );
      expect(
        AdaptiveImage.upgradeGeekdoUrl(
          'https://cf.geekdo-images.com/abc__large/img/x=/pic1.jpg',
        ),
        isNull,
      );
    });

    test('http covers normalize to https (mixed content)', () {
      expect(
        AdaptiveImage.normalizeCoverUrl('http://commons.wikimedia.org/a.jpg'),
        'https://commons.wikimedia.org/a.jpg',
      );
      expect(
        AdaptiveImage.normalizeCoverUrl('https://example.com/a.jpg'),
        'https://example.com/a.jpg',
      );
    });
  });

  group('CoverFallback', () {
    testWidgets('shows Fraunces initial, no generic icon', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const SizedBox(
            width: 160,
            height: 100,
            child: CoverFallback(title: 'Catan'),
          ),
        ),
      );
      expect(find.text('C'), findsOneWidget);
      expect(find.byIcon(Icons.broken_image), findsNothing);
      expect(find.byIcon(Icons.image_not_supported), findsNothing);
    });

    testWidgets('skips leading numbers, handles empty and dark', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          const SizedBox(
            width: 80,
            height: 52,
            child: CoverFallback(title: '13 Days'),
          ),
          brightness: Brightness.dark,
        ),
      );
      expect(find.text('D'), findsOneWidget);
      await tester.pumpWidget(
        _wrap(const SizedBox(width: 80, height: 52, child: CoverFallback())),
      );
      expect(find.text('?'), findsOneWidget);
    });

    testWidgets('AdaptiveImage without cover uses the fallback', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          const SizedBox(
            width: 160,
            height: 100,
            child: AdaptiveImage(title: 'Azul'),
          ),
        ),
      );
      expect(find.byType(CoverFallback), findsOneWidget);
      expect(find.text('A'), findsOneWidget);
    });
  });

  group('brand header', () {
    testWidgets('BrandLogo renders wordmark', (tester) async {
      await tester.pumpWidget(_wrap(const BrandLogo()));
      expect(find.byType(BrandLogo), findsOneWidget);
      expect(find.byType(CustomPaint), findsWidgets);
    });

    testWidgets('AppHeader showBrand shows logo and owl corner', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          const AppHeader(
            subtitle: 'BoardPocket',
            title: 'Coleção',
            showBrand: true,
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(BrandLogo), findsOneWidget);
      expect(find.byType(OwlCorner), findsOneWidget);
      expect(find.text('Coleção'), findsOneWidget);
    });

    testWidgets('remote cover failure falls back to initial', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const SizedBox(
            width: 160,
            height: 100,
            child: AdaptiveImage(
              networkUrl: 'https://cf.geekdo-images.com/abc__micro/img/x=/fit-in/64x64/pic1.jpg',
              title: 'Wingspan',
            ),
          ),
        ),
      );
      // Large, medium and original candidates each fail in turn.
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byType(CoverFallback), findsOneWidget);
      expect(find.text('W'), findsOneWidget);
    });

    testWidgets('OwlCorner renders masked in dark', (tester) async {
      await tester.pumpWidget(
        _wrap(const OwlCorner(size: 80), brightness: Brightness.dark),
      );
      await tester.pump();
      expect(find.byType(ShaderMask), findsOneWidget);
    });

    testWidgets('PaperBackground vignette renders in both themes', (
      tester,
    ) async {
      for (final b in Brightness.values) {
        await tester.pumpWidget(
          _wrap(const PaperBackground(child: Text('x')), brightness: b),
        );
        await tester.pump();
        expect(find.text('x'), findsOneWidget);
      }
    });
  });
}
