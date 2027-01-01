/// P1-33..P1-36: adaptive color tokens, chip label contrast,
/// seed-generated ColorScheme with identity overrides, and the
/// loading splash sharing the full app configuration.
///
/// The critical foreground/background pairs that carry text or icons
/// must clear WCAG AA 4.5:1 in BOTH brightnesses. The fixed inks
/// (sageDark/wine on dark, mustard on cream) did not, which is why
/// secondary/tertiary/error now adapt per brightness.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:boardpocket/core/i18n/i18n.dart';
import 'package:boardpocket/core/theme/app_theme.dart';
import 'package:boardpocket/data/repositories/settings_repository.dart';
import 'package:boardpocket/main.dart';
import 'package:boardpocket/presentation/providers/settings_provider.dart';

import 'helpers/test_app.dart';

double _luminance(Color color) {
  double channel(double value) => value <= 0.03928
      ? value / 12.92
      : math.pow((value + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(color.r) +
      0.7152 * channel(color.g) +
      0.0722 * channel(color.b);
}

double _contrast(Color foreground, Color background) {
  final a = _luminance(foreground);
  final b = _luminance(background);
  return (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05);
}

void _expectContrast(String label, Color foreground, Color background) {
  expect(
    _contrast(foreground, background),
    greaterThanOrEqualTo(4.5),
    reason:
        '$label must clear 4.5:1 (got '
        '${_contrast(foreground, background).toStringAsFixed(2)}:1)',
  );
}

/// Settings repository whose theme lookup never completes, so the
/// provider stays in its loading (splash) state.
class _HangingSettingsRepository implements SettingsRepository {
  String ludopediaToken = '';
  @override
  Future<String> getLudopediaToken() async => ludopediaToken;
  @override
  Future<void> setLudopediaToken(String value) async =>
      ludopediaToken = value.trim();
  @override
  Future<ThemeMode> getThemeMode() => Completer<ThemeMode>().future;

  @override
  Future<void> setThemeMode(ThemeMode value) async {}

  @override
  Future<bool> getDarkMode() async => false;

  @override
  Future<void> setDarkMode(bool value) async {}

  @override
  Future<String> getLanguage() async => 'pt';

  @override
  Future<void> setLanguage(String value) async {}

  @override
  Future<String> getUserName() async => '';

  @override
  Future<void> setUserName(String value) async {}

  bool ludopediaPlaySyncEnabled = false;
  @override
  Future<bool> getLudopediaPlaySyncEnabled() async => ludopediaPlaySyncEnabled;
  @override
  Future<void> setLudopediaPlaySyncEnabled(bool value) async =>
      ludopediaPlaySyncEnabled = value;
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  for (final (name, theme) in [
    ('light', AppTheme.lightTheme),
    ('dark', AppTheme.darkTheme),
  ]) {
    group('$name theme (P1-33/P1-35)', () {
      final scheme = theme.colorScheme;
      final background = theme.scaffoldBackgroundColor;

      test('identity is preserved', () {
        expect(scheme.primary, AppColors.primary);
        if (name == 'light') {
          expect(background, AppColors.backgroundLight); // cream paper
          expect(scheme.surface, AppColors.surfaceLight);
          expect(scheme.secondary, AppColors.sageDark);
          expect(scheme.error, AppColors.wine);
          expect(scheme.tertiary, AppColors.mustardDark);
        } else {
          expect(background, AppColors.backgroundDark); // green-brown
          expect(scheme.surface, AppColors.surfaceDark);
          expect(scheme.secondary, AppColors.sageLight);
          expect(scheme.error, AppColors.wineLight);
          expect(scheme.tertiary, AppColors.mustard);
        }
      });

      test('critical text/icon pairs clear 4.5:1', () {
        final pairs = <String, (Color, Color)>{
          'onSurface/surface': (scheme.onSurface, scheme.surface),
          'onSurface/background': (scheme.onSurface, background),
          'onSurfaceVariant/surface': (scheme.onSurfaceVariant, scheme.surface),
          'onSurfaceVariant/background': (scheme.onSurfaceVariant, background),
          // The P1-33 inks, as adaptive tokens, on both grounds.
          'secondary/surface': (scheme.secondary, scheme.surface),
          'secondary/background': (scheme.secondary, background),
          'tertiary/surface': (scheme.tertiary, scheme.surface),
          'tertiary/background': (scheme.tertiary, background),
          'error/surface': (scheme.error, scheme.surface),
          'error/background': (scheme.error, background),
          // Foregrounds on their own fills/containers.
          'onSecondary/secondary': (scheme.onSecondary, scheme.secondary),
          'onTertiary/tertiary': (scheme.onTertiary, scheme.tertiary),
          'onError/error': (scheme.onError, scheme.error),
          'onPrimaryContainer/primaryContainer': (
            scheme.onPrimaryContainer,
            scheme.primaryContainer,
          ),
          'onSecondaryContainer/secondaryContainer': (
            scheme.onSecondaryContainer,
            scheme.secondaryContainer,
          ),
          'onTertiaryContainer/tertiaryContainer': (
            scheme.onTertiaryContainer,
            scheme.tertiaryContainer,
          ),
          'onErrorContainer/errorContainer': (
            scheme.onErrorContainer,
            scheme.errorContainer,
          ),
          'onInverseSurface/inverseSurface': (
            scheme.onInverseSurface,
            scheme.inverseSurface,
          ),
          'inversePrimary/inverseSurface': (
            scheme.inversePrimary,
            scheme.inverseSurface,
          ),
        };
        for (final entry in pairs.entries) {
          _expectContrast(entry.key, entry.value.$1, entry.value.$2);
        }
      });

      test('snack bar content and action clear 4.5:1', () {
        final snack = theme.snackBarTheme;
        _expectContrast(
          'snackBar content',
          snack.contentTextStyle!.color!,
          snack.backgroundColor!,
        );
        _expectContrast(
          'snackBar action',
          snack.actionTextColor!,
          snack.backgroundColor!,
        );
      });

      test('chip labels are readable selected and unselected (P1-34)', () {
        final chip = theme.chipTheme;
        final labelColor = chip.labelStyle!.color!;
        final selectedLabel = WidgetStateProperty.resolveAs<Color?>(
          labelColor,
          {WidgetState.selected},
        )!;
        final unselectedLabel = WidgetStateProperty.resolveAs<Color?>(
          labelColor,
          <WidgetState>{},
        )!;
        _expectContrast(
          'selected chip label',
          selectedLabel,
          chip.selectedColor!,
        );
        _expectContrast(
          'unselected chip label',
          unselectedLabel,
          chip.backgroundColor!,
        );
        _expectContrast(
          'secondary chip label',
          chip.secondaryLabelStyle!.color!,
          chip.selectedColor!,
        );
        _expectContrast(
          'chip checkmark',
          chip.checkmarkColor!,
          chip.selectedColor!,
        );
      });
    });
  }

  testWidgets('selected ChoiceChip paints the readable label (P1-34)', (
    tester,
  ) async {
    for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          locale: testLocale,
          key: ValueKey(theme.brightness),
          theme: theme,
          home: Scaffold(
            body: ChoiceChip(
              label: const Text('Estratégia'),
              selected: true,
              onSelected: (_) {},
            ),
          ),
        ),
      );
      await tester.pump();
      final text = tester.widget<Text>(find.text('Estratégia'));
      final style = DefaultTextStyle.of(tester.element(find.text('Estratégia')))
          .style;
      expect(text.data, 'Estratégia');
      _expectContrast(
        'painted selected chip label',
        style.color!,
        theme.chipTheme.selectedColor!,
      );
    }
  });

  testWidgets('loading splash has dark theme, locale and delegates (P1-36)', (
    tester,
  ) async {
    final provider = SettingsProvider(repository: _HangingSettingsRepository());
    await provider.setThemeMode(ThemeMode.dark);
    await provider.setLanguage('pt');
    unawaited(provider.loadSettings());
    expect(provider.isLoading, isTrue);

    await tester.pumpWidget(
      ChangeNotifierProvider<SettingsProvider>.value(
        value: provider,
        child: const AppWithSettings(),
      ),
    );
    await tester.pump();

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.darkTheme, isNotNull);
    expect(app.darkTheme!.brightness, Brightness.dark);
    expect(app.themeMode, ThemeMode.dark);
    expect(app.locale, const Locale('pt'));
    expect(app.supportedLocales, contains(const Locale('pt')));
    expect(
      app.localizationsDelegates,
      containsAll([
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ]),
    );
    // The splash actually renders dark, not just carries the config.
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(
      scaffold.backgroundColor ?? app.darkTheme!.scaffoldBackgroundColor,
      AppColors.backgroundDark,
    );
    expect(
      Theme.of(tester.element(find.byType(Scaffold))).brightness,
      Brightness.dark,
    );

    // Dispose the loading animation controller.
    await tester.pumpWidget(const SizedBox());
  });
}
