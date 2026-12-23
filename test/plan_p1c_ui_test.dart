import 'package:boardpocket/core/components/components.dart';
import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/core/theme/app_theme.dart';
import 'package:boardpocket/data/catalog/catalog_service.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/repositories/interfaces/game_repository_interface.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/screens/catalog_search_screen.dart';
import 'package:boardpocket/presentation/widgets/bottom_tab_bar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'helpers/test_app.dart';

/// P1-29..P1-32: touch targets, FittedBox removal, visible ripple
/// and single text-field borders. Everything is pumped with the
/// real app theme so theme-driven regressions (P1-32) show up.
Widget _host(Widget child) {
  return MaterialApp(
    localizationsDelegates: testLocalizationsDelegates,
    supportedLocales: testSupportedLocales,
    locale: testLocale,
    theme: AppTheme.lightTheme,
    home: Scaffold(
      body: Align(alignment: Alignment.topLeft, child: child),
    ),
  );
}

const _delegates = [
  AppLocalizations.delegate,
  GlobalMaterialLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
  GlobalCupertinoLocalizations.delegate,
];

void _expectMinTarget(WidgetTester tester, Finder finder) {
  final size = tester.getSize(finder);
  expect(size.width, greaterThanOrEqualTo(48), reason: '$finder width');
  expect(size.height, greaterThanOrEqualTo(48), reason: '$finder height');
}

/// P1-31 structure: the InkWell's child is an [Ink] (border painted
/// on the Material layer) and the nearest Material carries the card
/// surface, so the splash is not hidden under an opaque Container.
void _expectVisibleRipple(WidgetTester tester, Finder inkWell) {
  final well = tester.widget<InkWell>(inkWell);
  expect(well.child, isA<Ink>());
  final material = tester.widget<Material>(
    find.ancestor(of: inkWell, matching: find.byType(Material)).first,
  );
  expect(material.color, AppTheme.lightTheme.colorScheme.surface);
}

class _EmptyRepo implements IGameRepository {
  @override
  Future<Game> create(Game game) async => game;
  @override
  Future<List<Game>> getAll() async => const [];
  @override
  Future<List<String>> getCategories() async => const [];
  @override
  Future<List<Game>> search(String query) async => const [];
  @override
  Future<List<Game>> getByCategory(String category) async => const [];
  @override
  Future<Game?> getById(String id) async => null;
  @override
  Future<void> update(Game game) async {}
  @override
  Future<void> delete(String id) async {}
  @override
  Future<void> recordPlay(String id, bool won, {int? durationMs}) async {}
}

void main() {
  group('P1-29 touch targets >= 48dp', () {
    testWidgets('NumberInput buttons tap at the edge of 48dp', (tester) async {
      int? changed;
      await tester.pumpWidget(
        _host(
          NumberInput(value: 5, min: 1, max: 10, onChanged: (v) => changed = v),
        ),
      );
      final buttons = find.descendant(
        of: find.byType(NumberInput),
        matching: find.byType(GestureDetector),
      );
      expect(buttons, findsNWidgets(2));
      _expectMinTarget(tester, buttons.first);
      _expectMinTarget(tester, buttons.last);
      // 2dp inside the target, well outside the 36dp visual circle.
      await tester.tapAt(
        tester.getTopLeft(buttons.first) + const Offset(2, 24),
      );
      expect(changed, 4);
      await tester.tapAt(
        tester.getTopLeft(buttons.last) + const Offset(46, 24),
      );
      expect(changed, 6);
    });

    testWidgets('RatingStarsInput stars tap at the edge of 48dp', (
      tester,
    ) async {
      int? changed;
      await tester.pumpWidget(
        _host(RatingStarsInput(value: 2, onChanged: (v) => changed = v)),
      );
      final stars = find.descendant(
        of: find.byType(RatingStarsInput),
        matching: find.byType(GestureDetector),
      );
      expect(stars, findsNWidgets(5));
      for (var i = 0; i < 5; i++) {
        _expectMinTarget(tester, stars.at(i));
      }
      await tester.tapAt(tester.getTopLeft(stars.at(3)) + const Offset(2, 24));
      expect(changed, 4);
    });

    testWidgets('StarRating stars tap at the edge of 48dp', (tester) async {
      int? changed;
      await tester.pumpWidget(
        _host(
          SizedBox(
            width: 360,
            child: StarRating(value: 1, onChanged: (v) => changed = v),
          ),
        ),
      );
      final stars = find.descendant(
        of: find.byType(StarRating),
        matching: find.byType(GestureDetector),
      );
      expect(stars, findsNWidgets(5));
      for (var i = 0; i < 5; i++) {
        _expectMinTarget(tester, stars.at(i));
      }
      await tester.tapAt(tester.getTopLeft(stars.at(2)) + const Offset(2, 24));
      expect(changed, 3);
    });

    testWidgets('AppSearchBar action/filter buttons are 48dp', (tester) async {
      var filterTaps = 0;
      var actionTaps = 0;
      await tester.pumpWidget(
        _host(
          SizedBox(
            width: 360,
            child: AppSearchBar(
              hint: 'Search',
              onFilterTap: () => filterTaps++,
              actionKey: const ValueKey('scan-button'),
              onActionTap: () => actionTaps++,
            ),
          ),
        ),
      );
      final filter = find.byKey(const ValueKey('search-filter-button'));
      final action = find.byKey(const ValueKey('scan-button'));
      _expectMinTarget(tester, filter);
      _expectMinTarget(tester, action);
      expect(
        tester.getSize(find.byType(TextField)).height,
        greaterThanOrEqualTo(48),
      );
      await tester.tapAt(tester.getTopLeft(filter) + const Offset(4, 24));
      await tester.tapAt(tester.getTopLeft(action) + const Offset(4, 24));
      expect(filterTaps, 1);
      expect(actionTaps, 1);
    });

    testWidgets('SessionTimer buttons are at least 48dp tall', (tester) async {
      var started = 0;
      await tester.pumpWidget(
        _host(
          SizedBox(
            width: 360,
            child: SessionTimer(
              isRunning: false,
              elapsed: const Duration(minutes: 1),
              sessionLabel: 'Session',
              startLabel: 'Start',
              pauseLabel: 'Pause',
              resetLabel: 'Reset',
              finishLabel: 'Finish',
              onStart: () => started++,
              onPause: () {},
              onReset: () {},
              onFinish: () {},
            ),
          ),
        ),
      );
      final buttons = find.descendant(
        of: find.byType(SessionTimer),
        matching: find.byType(InkWell),
      );
      expect(buttons, findsNWidgets(3));
      for (var i = 0; i < 3; i++) {
        _expectMinTarget(tester, buttons.at(i));
      }
      await tester.tap(find.text('Start'));
      expect(started, 1);
    });
  });

  group('P1-30 no FittedBox text shrinking', () {
    testWidgets('AppButton wraps/ellipsizes and grows past 56dp', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          SizedBox(
            width: 140,
            child: AppButton(
              label: 'Jogar novamente agora',
              icon: Icons.casino,
              onPressed: () {},
            ),
          ),
        ),
      );
      expect(
        find.descendant(
          of: find.byType(AppButton),
          matching: find.byType(FittedBox),
        ),
        findsNothing,
      );
      final label = tester.widget<Text>(find.text('Jogar novamente agora'));
      expect(label.softWrap, isTrue);
      expect(label.maxLines, 2);
      expect(label.overflow, TextOverflow.ellipsis);
      expect(
        tester.getSize(find.byType(AppButton)).height,
        greaterThanOrEqualTo(56),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('AppButton normal label stays 56dp', (tester) async {
      await tester.pumpWidget(
        _host(
          SizedBox(
            width: 360,
            child: AppButton(label: 'Adicionar jogo', onPressed: () {}),
          ),
        ),
      );
      expect(tester.getSize(find.byType(AppButton)).height, 56);
    });

    testWidgets('BottomTabBar ellipsizes at 320dp with large fonts', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          locale: const Locale('pt'),
          supportedLocales: const [Locale('pt'), Locale('en')],
          localizationsDelegates: _delegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.6)),
            child: child!,
          ),
          home: const Scaffold(
            body: SizedBox(),
            bottomNavigationBar: BottomTabBar(activeRoute: '/'),
          ),
        ),
      );
      await tester.pump();
      expect(
        find.descendant(
          of: find.byType(BottomTabBar),
          matching: find.byType(FittedBox),
        ),
        findsNothing,
      );
      for (final text in tester.widgetList<Text>(
        find.descendant(
          of: find.byType(BottomTabBar),
          matching: find.byType(Text),
        ),
      )) {
        expect(text.maxLines, 1);
        expect(text.overflow, TextOverflow.ellipsis);
      }
      expect(tester.takeException(), isNull);
    });
  });

  group('P1-31 visible ripple', () {
    testWidgets('GameCard ripple paints on the card Material', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _host(
          SizedBox(
            width: 180,
            height: 240,
            child: GameCard(
              title: 'Catan',
              players: '3-4',
              time: '60m',
              onTap: () => taps++,
            ),
          ),
        ),
      );
      _expectVisibleRipple(
        tester,
        find
            .descendant(
              of: find.byType(GameCard),
              matching: find.byType(InkWell),
            )
            .first,
      );
      await tester.tap(find.byType(GameCard));
      expect(taps, 1);
    });

    testWidgets('OptionCard ripple paints on the card Material', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        _host(
          SizedBox(
            width: 360,
            child: OptionCard(
              icon: Icons.casino,
              title: 'Randomizer',
              description: 'Pick a game',
              onTap: () => taps++,
            ),
          ),
        ),
      );
      _expectVisibleRipple(
        tester,
        find.descendant(
          of: find.byType(OptionCard),
          matching: find.byType(InkWell),
        ),
      );
      await tester.tap(find.byType(OptionCard));
      expect(taps, 1);
    });

    testWidgets('catalog tile ripple paints on the tile Material', (
      tester,
    ) async {
      const catalogJson = '''
[
  {
    "nome": "Alpha Game",
    "slug": "alpha-game",
    "descricao": {"en": "Alpha."},
    "regras_markdown": {"en": "---\\nplayer_count: \\"2-4\\"\\n---\\n## Setup"},
    "link_capa": "",
    "verificacao": "verified"
  }
]
''';
      final service = CatalogService(loader: () async => catalogJson);
      await tester.runAsync(() => service.load());
      await tester.pumpWidget(
        ChangeNotifierProvider<GameProvider>.value(
          value: GameProvider(repository: _EmptyRepo()),
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            locale: const Locale('en'),
            supportedLocales: const [Locale('en'), Locale('pt')],
            localizationsDelegates: _delegates,
            home: CatalogSearchScreen(catalogService: service),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Alpha Game'), findsOneWidget);
      _expectVisibleRipple(
        tester,
        find.ancestor(
          of: find.text('Alpha Game'),
          matching: find.byType(InkWell),
        ),
      );
    });
  });

  group('P1-32 single text-field border', () {
    void expectNoInnerBorder(WidgetTester tester) {
      final decoration = tester
          .widget<TextField>(find.byType(TextField))
          .decoration!;
      expect(decoration.filled, isFalse);
      expect(decoration.border, InputBorder.none);
      expect(decoration.enabledBorder, InputBorder.none);
      expect(decoration.focusedBorder, InputBorder.none);
      expect(decoration.disabledBorder, InputBorder.none);
      expect(decoration.errorBorder, InputBorder.none);
      expect(decoration.focusedErrorBorder, InputBorder.none);
    }

    testWidgets('TextFieldInput clears every theme border slot', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const SizedBox(width: 360, child: TextFieldInput(hint: 'Name'))),
      );
      expectNoInnerBorder(tester);
      await tester.tap(find.byType(TextField));
      await tester.pump();
      expectNoInnerBorder(tester);
    });

    testWidgets('AppTextField clears every theme border slot', (tester) async {
      await tester.pumpWidget(
        _host(const SizedBox(width: 360, child: AppTextField(hint: 'Name'))),
      );
      expectNoInnerBorder(tester);
      await tester.tap(find.byType(TextField));
      await tester.pump();
      expectNoInnerBorder(tester);
    });

    testWidgets('AppSearchBar clears every theme border slot', (tester) async {
      await tester.pumpWidget(
        _host(
          SizedBox(
            width: 360,
            child: AppSearchBar(hint: 'Search', onFilterTap: () {}),
          ),
        ),
      );
      expectNoInnerBorder(tester);
      await tester.tap(find.byType(TextField));
      await tester.pump();
      expectNoInnerBorder(tester);
    });
  });
}
