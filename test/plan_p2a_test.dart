import 'dart:async';
import 'dart:convert';

import 'package:boardpocket/core/components/components.dart';
import 'package:boardpocket/core/i18n/app_localizations.dart';
import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/models/wishlist_item.dart';
import 'package:boardpocket/data/repositories/interfaces/wishlist_repository_interface.dart';
import 'package:boardpocket/data/repositories/settings_repository.dart';
import 'package:boardpocket/data/services/backup_service.dart';
import 'package:boardpocket/data/services/collection_share_service.dart';
import 'package:boardpocket/presentation/providers/settings_provider.dart';
import 'package:boardpocket/presentation/providers/wishlist_provider.dart';
import 'package:boardpocket/presentation/screens/settings_screen.dart';
import 'package:boardpocket/presentation/screens/wishlist_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/mock_database_interface.dart';

const _delegates = [
  AppLocalizations.delegate,
  GlobalMaterialLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
  GlobalCupertinoLocalizations.delegate,
];

Game _game(String id, String url) {
  final date = DateTime(2026, 12, 1);
  return Game(
    id: id,
    title: id,
    imagePath: url,
    players: '2-4',
    time: '60 min',
    category: 'Family',
    createdAt: date,
    updatedAt: date,
  );
}

class _TrackingClient extends http.BaseClient {
  int closeCount = 0;
  int requests = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests++;
    return http.StreamedResponse(Stream.value([1, 2, 3]), 200);
  }

  @override
  void close() => closeCount++;
}

class _WishlistRepo implements IWishlistRepository {
  @override
  Future<WishlistItem> create(WishlistItem item) async => item;
  @override
  Future<List<WishlistItem>> getAll() async => [
    WishlistItem(id: '1', title: 'Catan', createdAt: DateTime(2026, 12, 1)),
  ];
  @override
  Future<WishlistItem?> getById(String id) async => null;
  @override
  Future<void> update(WishlistItem item) async {}
  @override
  Future<void> delete(String id) async {}
}

class _SettingsRepo implements SettingsRepository {
  String ludopediaToken = '';
  @override
  Future<String> getLudopediaToken() async => ludopediaToken;
  @override
  Future<void> setLudopediaToken(String value) async =>
      ludopediaToken = value.trim();
  String userName = '';
  Completer<void>? gate;
  bool failSave = false;

  @override
  Future<ThemeMode> getThemeMode() async => ThemeMode.light;
  @override
  Future<void> setThemeMode(ThemeMode value) async {}
  @override
  Future<bool> getDarkMode() async => false;
  @override
  Future<void> setDarkMode(bool value) async {}
  @override
  Future<String> getLanguage() async => 'en';
  @override
  Future<void> setLanguage(String value) async {}
  @override
  Future<String> getUserName() async => userName;
  @override
  Future<void> setUserName(String value) async {
    if (gate != null) await gate!.future;
    if (failSave) throw StateError('disk full');
    userName = value.trim();
  }

  bool ludopediaPlaySyncEnabled = false;
  @override
  Future<bool> getLudopediaPlaySyncEnabled() async => ludopediaPlaySyncEnabled;
  @override
  Future<void> setLudopediaPlaySyncEnabled(bool value) async =>
      ludopediaPlaySyncEnabled = value;
}

void main() {
  group('P2-01 wishlist mockup chips scroll', () {
    testWidgets('320dp with enlarged font does not overflow', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => WishlistProvider(repository: _WishlistRepo()),
          child: MaterialApp(
            localizationsDelegates: _delegates,
            supportedLocales: const [Locale('en')],
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(1.5)),
              child: child!,
            ),
            home: const WishlistScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // Mockup chips scroll horizontally instead of overflowing.
      expect(find.byType(ChoiceChip), findsNWidgets(4));
      expect(find.text('All'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('P2-02 ShareCoverLoader', () {
    test('limits concurrency', () async {
      var inFlight = 0;
      var maxInFlight = 0;
      final loader = ShareCoverLoader(
        maxConcurrency: 2,
        client: MockClient((req) async {
          inFlight++;
          maxInFlight = inFlight > maxInFlight ? inFlight : maxInFlight;
          await Future<void>.delayed(const Duration(milliseconds: 20));
          inFlight--;
          return http.Response.bytes([1], 200);
        }),
        resolveExternal: (slug, title) async => null,
      );
      final bytes = await loader.load([
        for (var i = 0; i < 6; i++) _game('g$i', 'https://cdn.example/$i.jpg'),
      ]);
      expect(bytes, hasLength(6));
      expect(maxInFlight, lessThanOrEqualTo(2));
      loader.close();
    });

    test('caches by URL across games and loads', () async {
      var requests = 0;
      final loader = ShareCoverLoader(
        client: MockClient((req) async {
          requests++;
          return http.Response.bytes([7], 200);
        }),
        resolveExternal: (slug, title) async => null,
      );
      final games = [
        _game('a', 'https://cdn.example/same.jpg'),
        _game('b', 'https://cdn.example/same.jpg'),
      ];
      expect(await loader.load(games), hasLength(2));
      expect(await loader.load(games), hasLength(2));
      expect(requests, 1);
      loader.close();
    });

    test('close() closes the client', () async {
      final client = _TrackingClient();
      final loader = ShareCoverLoader(
        client: client,
        resolveExternal: (slug, title) async => null,
      );
      await loader.load([_game('a', 'https://cdn.example/a.jpg')]);
      loader.close();
      expect(client.closeCount, 1);
    });
  });

  group('P2-03 user name in backup', () {
    test('export includes name, import restores it', () async {
      SharedPreferences.setMockInitialValues({'user_name': 'Renato'});
      final service = BackupService(db: MockDatabaseInterface());
      final exported = jsonDecode(await service.exportToJson()) as Map;
      expect(exported['user_name'], 'Renato');

      await SettingsRepository().setUserName('Outro');
      await service.importFromJson(
        jsonEncode({'version': 1, 'games': [], 'user_name': 'Baunilha'}),
      );
      expect(await SettingsRepository().getUserName(), 'Baunilha');
    });

    test('old backup without user_name keeps current name', () async {
      SharedPreferences.setMockInitialValues({'user_name': 'Renato'});
      final service = BackupService(db: MockDatabaseInterface());
      await service.importFromJson(jsonEncode({'version': 1, 'games': []}));
      expect(await SettingsRepository().getUserName(), 'Renato');
    });

    test('empty name round-trips (clears)', () async {
      SharedPreferences.setMockInitialValues({'user_name': 'Renato'});
      final service = BackupService(db: MockDatabaseInterface());
      await service.importFromJson(
        jsonEncode({'version': 1, 'games': [], 'user_name': ''}),
      );
      expect(await SettingsRepository().getUserName(), '');
    });

    test('non-string user_name is invalid', () {
      expect(
        () => BackupService.validateBackup({'version': 1, 'user_name': 42}),
        throwsA(isA<InvalidBackupException>()),
      );
    });
  });

  group('P2-04 edit name dialog', () {
    Future<_SettingsRepo> pumpSettings(WidgetTester tester) async {
      final repo = _SettingsRepo();
      final provider = SettingsProvider(repository: repo);
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: provider,
          child: const MaterialApp(
            localizationsDelegates: _delegates,
            supportedLocales: [Locale('en')],
            home: SettingsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(UserCard));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      return repo;
    }

    testWidgets('stays open while saving, closes after write', (tester) async {
      final repo = await pumpSettings(tester);
      repo.gate = Completer<void>();
      await tester.enterText(find.byType(TextField), 'Renato');
      await tester.tap(find.text('Save'));
      await tester.pump();
      // Write still pending: dialog must not have closed (P2-04).
      expect(find.byType(AlertDialog), findsOneWidget);
      repo.gate!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(repo.userName, 'Renato');
      expect(tester.takeException(), isNull);
    });

    testWidgets('failed write keeps dialog open with the typed name', (
      tester,
    ) async {
      final repo = await pumpSettings(tester);
      repo.failSave = true;
      await tester.enterText(find.byType(TextField), 'Renato');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text('Renato'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
