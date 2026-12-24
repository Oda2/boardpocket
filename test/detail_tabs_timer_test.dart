import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:boardpocket/core/components/components.dart';
import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/data/database/web_database.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/models/play_record.dart';
import 'package:boardpocket/data/models/wishlist_item.dart';
import 'package:boardpocket/data/repositories/game_repository.dart';
import 'package:boardpocket/data/repositories/interfaces/wishlist_repository_interface.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/session_timer_provider.dart';
import 'package:boardpocket/presentation/providers/wishlist_provider.dart';
import 'package:boardpocket/presentation/screens/game_detail_screen.dart';

import 'helpers/test_app.dart';

class _WishlistRepo implements IWishlistRepository {
  @override
  Future<WishlistItem> create(WishlistItem item) async => item;
  @override
  Future<void> delete(String id) async {}
  @override
  Future<List<WishlistItem>> getAll() async => [];
  @override
  Future<WishlistItem?> getById(String id) async => null;
  @override
  Future<void> update(WishlistItem item) async {}
}

Game _game() => Game(
  id: 'g1',
  title: 'Catan',
  players: '3-4',
  time: '60m',
  category: 'Family',
  description: '{"en":"Trade and build.","ptbr":"Negocie e construa."}',
  rulesMarkdown:
      '{"en":"# Setup\\nRoll dice.","ptbr":"# Preparo\\nRole dados."}',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

Widget _app(WebDatabase db, SessionTimerProvider timer) {
  final provider = GameProvider(repository: GameRepository(databaseHelper: db));
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<GameProvider>.value(value: provider),
      ChangeNotifierProvider<SessionTimerProvider>.value(value: timer),
      ChangeNotifierProvider<WishlistProvider>(
        create: (_) => WishlistProvider(repository: _WishlistRepo()),
      ),
    ],
    child: const MaterialApp(
      localizationsDelegates: [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: [Locale('pt')],
      locale: Locale('pt'),
      home: GameDetailScreen(gameId: 'g1'),
    ),
  );
}

void main() {
  testWidgets('saving overlay blocks and closes', (tester) async {
    late VoidCallback close;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        locale: testLocale,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () =>
                  close = showSavingOverlay(context, label: 'Salvando...'),
              child: const Text('go'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pump();
    expect(find.text('Salvando...'), findsOneWidget);
    expect(find.byType(SavingOverlay), findsOneWidget);
    close();
    await tester.pumpAndSettle();
    expect(find.text('Salvando...'), findsNothing);
    close(); // idempotent
  });

  testWidgets('detail tabs: Geral, Partidas, Regras', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final db = WebDatabase();
    await db.insertGame(_game().toMap());
    await tester.pumpWidget(_app(db, SessionTimerProvider()));
    await tester.pumpAndSettle();

    expect(find.text('Geral'), findsOneWidget);
    expect(find.text('Partidas'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Negocie e construa.'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Negocie e construa.'), findsOneWidget);

    await tester.tap(find.text('Regras'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Role dados'), findsOneWidget);

    await tester.tap(find.text('Partidas'));
    await tester.pumpAndSettle();
    expect(find.text('Histórico de partidas'), findsOneWidget);
  });

  testWidgets('finish timer asks result and records duration', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final db = WebDatabase();
    await db.insertGame(_game().toMap());
    final timer = SessionTimerProvider();
    await tester.pumpWidget(_app(db, timer));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Partidas'));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView).last, const Offset(0, -400));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Iniciar'));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.ensureVisible(find.text('Finalizar'));
    await tester.pump();
    await tester.tap(find.text('Finalizar'));
    await tester.pumpAndSettle();

    expect(find.text('Como foi a partida?'), findsOneWidget);
    await tester.tap(find.text('Vitória'));
    await tester.pumpAndSettle();

    final records = await db.getPlayRecords('g1');
    expect(records, hasLength(1));
    expect(records.single['won'], 1);
    expect(records.single['duration_ms'], isNotNull);
    expect(records.single['duration_ms'] as int, greaterThan(0));
    expect(timer.hasSession, isFalse);
  });

  test('PlayRecord duration round-trips and old maps give null', () {
    final record = PlayRecord(
      id: 'r1',
      gameId: 'g1',
      won: false,
      playedAt: DateTime(2026, 12, 20),
      durationMs: 3725000,
    );
    expect(PlayRecord.fromMap(record.toMap()), record);
    final old = PlayRecord.fromMap({
      'id': 'r2',
      'game_id': 'g1',
      'won': 1,
      'played_at': 1000,
    });
    expect(old.durationMs, isNull);
  });

  test('new strings exist in en/pt/es', () {
    for (final locale in ['en', 'pt', 'es']) {
      final l10n = AppLocalizations(Locale(locale));
      expect(l10n.saving, isNotEmpty);
      expect(l10n.tabOverview, isNotEmpty);
      expect(l10n.tabPlays, isNotEmpty);
      expect(l10n.sessionResultTitle, isNotEmpty);
      expect(l10n.sessionResultBody('10:00'), contains('10:00'));
      expect(l10n.dontCount, isNotEmpty);
      expect(l10n.noRules, isNotEmpty);
    }
  });

  test('backup export/import keeps duration_ms', () async {
    SharedPreferences.setMockInitialValues({});
    final db = WebDatabase();
    await db.insertGame(_game().toMap());
    await db.insertPlayRecord({
      'id': 'r1',
      'game_id': 'g1',
      'won': 1,
      'played_at': 2000,
      'duration_ms': 5400000,
    });
    final exported = await db.exportAllData();
    final restored = WebDatabase();
    await restored.importAllData(exported);
    final records = await restored.getPlayRecords('g1');
    expect(records.single['duration_ms'], 5400000);
  });
}
