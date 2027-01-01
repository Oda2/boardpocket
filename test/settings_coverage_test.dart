import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:boardpocket/data/catalog/catalog_migrations.dart';
import 'package:boardpocket/data/catalog/catalog_snapshot.dart';
import 'package:boardpocket/data/repositories/settings_repository.dart';
import 'package:boardpocket/data/services/backup_service.dart';
import 'package:boardpocket/presentation/providers/game_provider.dart';
import 'package:boardpocket/presentation/providers/player_provider.dart';
import 'package:boardpocket/presentation/providers/settings_provider.dart';
import 'package:boardpocket/presentation/providers/wishlist_provider.dart';
import 'package:boardpocket/presentation/screens/settings_screen.dart';

import 'helpers/fake_repositories.dart';
import 'helpers/test_app.dart';

class _SettingsRepo implements SettingsRepository {
  String ludopediaToken = '';
  @override
  Future<String> getLudopediaToken() async => ludopediaToken;
  @override
  Future<void> setLudopediaToken(String value) async =>
      ludopediaToken = value.trim();
  _SettingsRepo({
    this.failTheme = false,
    this.failLanguage = false,
    this.userName = '',
  });
  bool failTheme;
  bool failLanguage;
  bool failName = false;
  String userName;
  String language = 'en';
  ThemeMode theme = ThemeMode.dark;

  @override
  Future<ThemeMode> getThemeMode() async => theme;
  @override
  Future<void> setThemeMode(ThemeMode value) async {
    if (failTheme) throw StateError('theme');
    theme = value;
  }

  @override
  Future<bool> getDarkMode() async => theme == ThemeMode.dark;
  @override
  Future<void> setDarkMode(bool value) async {
    theme = value ? ThemeMode.dark : ThemeMode.light;
  }

  @override
  Future<String> getLanguage() async => language;
  @override
  Future<void> setLanguage(String value) async {
    if (failLanguage) throw StateError('lang');
    language = value;
  }

  @override
  Future<String> getUserName() async => userName;
  @override
  Future<void> setUserName(String value) async {
    if (failName) throw StateError('name');
    userName = value;
  }

  bool ludopediaPlaySyncEnabled = false;
  @override
  Future<bool> getLudopediaPlaySyncEnabled() async => ludopediaPlaySyncEnabled;
  @override
  Future<void> setLudopediaPlaySyncEnabled(bool value) async =>
      ludopediaPlaySyncEnabled = value;
}

class _FakeSnapshotStore implements CatalogSnapshotStore {
  _FakeSnapshotStore([this.current]);
  CatalogSnapshotMeta? current;
  bool deleted = false;

  @override
  Future<CatalogSnapshotMeta?> meta() async => current;
  @override
  Future<List<int>?> readFullBase() async => null;
  @override
  Future<List<int>?> readIndex() async => null;
  @override
  Future<void> save({
    required List<int> fullBase,
    required List<int> index,
    required CatalogSnapshotMeta meta,
  }) async {
    current = meta;
  }

  @override
  Future<void> delete() async {
    deleted = true;
    current = null;
  }
}

class _FakeOverlayStore implements CatalogOverlayStore {
  _FakeOverlayStore([CatalogOverlay? overlay])
    : overlay = overlay ?? CatalogOverlay();
  CatalogOverlay overlay;

  @override
  Future<CatalogOverlay> load() async => overlay;
  @override
  Future<void> save(CatalogOverlay value) async => overlay = value;
}

class _FakeCatalogUpdate extends CatalogUpdateService {
  _FakeCatalogUpdate({
    this.manifest,
    this.plan,
    this.updated,
    this.error = false,
  }) : super(appVersion: '1.0.0');

  final CatalogManifest? manifest;
  final CatalogUpdatePlan? plan;
  final CatalogOverlay? updated;
  final bool error;
  int applied = 0;

  @override
  Future<CatalogManifest> fetchManifest() async {
    if (error) throw CatalogUpdateException('network');
    return manifest!;
  }

  @override
  CatalogUpdatePlan planFromManifest(CatalogManifest m, int fromVersion) =>
      plan ?? super.planFromManifest(m, fromVersion);

  @override
  Future<CatalogOverlay> applyUpdate(
    CatalogUpdatePlan plan, {
    void Function(int done, int total)? onProgress,
  }) async {
    applied++;
    return updated ?? CatalogOverlay(version: plan.toVersion);
  }
}

class _FakeBackupService extends BackupService {
  _FakeBackupService({
    this.importResult = BackupImportResult.imported,
    this.askConfirm = false,
    this.importThrow = false,
  });

  bool exportError = false;
  BackupImportResult importResult;
  bool askConfirm;
  bool importThrow;
  int exports = 0;
  int imports = 0;

  @override
  Future<void> shareBackup() async {
    exports++;
    if (exportError) throw StateError('export');
  }

  @override
  Future<BackupImportResult> importFromFile({
    Future<bool> Function(BackupSummary summary)? confirm,
  }) async {
    imports++;
    if (importThrow) throw StateError('import');
    if (askConfirm) {
      final ok =
          await confirm?.call(
            const BackupSummary(
              games: 2,
              wishlist: 1,
              players: 3,
              playRecords: 4,
            ),
          ) ??
          false;
      if (!ok) return BackupImportResult.cancelled;
    }
    return importResult;
  }
}

const _delegates = testLocalizationsDelegates;
const _locales = testSupportedLocales;

Future<Widget> _app({
  required _SettingsRepo repo,
  BackupService? backup,
  CatalogSnapshotStore? snapshotStore,
  CatalogOverlayStore? overlayStore,
  CatalogUpdateService Function()? catalogFactory,
}) async {
  final settings = SettingsProvider(repository: repo);
  await settings.loadSettings();
  final screenKey = UniqueKey();
  final games = GameProvider(repository: MockGameRepository());
  final wishlist = WishlistProvider(repository: MockWishlistRepository());
  final players = PlayerProvider(repository: MockPlayerRepository());
  final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => SettingsScreen(
          key: screenKey,
          backupService: backup,
          snapshotStore: snapshotStore,
          overlayStore: overlayStore,
          catalogUpdateServiceFactory: catalogFactory,
        ),
      ),
      GoRoute(
        path: '/privacy-policy',
        builder: (_, _) => const Scaffold(body: Text('privacy-page')),
      ),
      GoRoute(
        path: '/ranking',
        builder: (_, _) => const Scaffold(body: Text('ranking-page')),
      ),
      GoRoute(
        path: '/people',
        builder: (_, _) => const Scaffold(body: Text('people-page')),
      ),
    ],
  );
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<SettingsProvider>.value(value: settings),
      ChangeNotifierProvider<GameProvider>.value(value: games),
      ChangeNotifierProvider<WishlistProvider>.value(value: wishlist),
      ChangeNotifierProvider<PlayerProvider>.value(value: players),
    ],
    child: MaterialApp.router(
      routerConfig: router,
      locale: const Locale('en'),
      supportedLocales: _locales,
      localizationsDelegates: _delegates,
    ),
  );
}

CatalogManifest _manifest({
  int version = 5,
  List<ManifestMigration> migrations = const [],
  ManifestSnapshot? snapshot,
}) => CatalogManifest(
  catalogVersion: version,
  schema: 1,
  migrations: migrations,
  snapshot: snapshot,
);

ManifestSnapshot _snapshot({int version = 5}) => ManifestSnapshot(
  version: version,
  games: 100,
  fullBase: const ManifestSnapshotFile(
    file: 'snapshot/games.json.br',
    bytes: 1000,
    sha256: '',
  ),
  index: const ManifestSnapshotFile(
    file: 'snapshot/index.json.br',
    bytes: 100,
    sha256: '',
  ),
);

CatalogUpdatePlan _plan({
  int from = 5,
  int to = 5,
  List<ManifestMigration> migrations = const [],
  String? blocked,
  int bytes = 0,
}) => CatalogUpdatePlan(
  fromVersion: from,
  toVersion: to,
  migrations: migrations,
  added: 1,
  updated: 2,
  deleted: 0,
  downloadBytes: bytes,
  blockedByAppVersion: blocked,
);

Future<void> _pumpDialog(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _pumpSnackAway(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
      appName: 'BoardPocket',
      packageName: 'com.oda2.boardpocket',
      version: '1.0.0',
      buildNumber: '42',
      buildSignature: '',
      installerStore: '',
    );
  });

  testWidgets('catalog base state, delete flow and ready/outdated copy', (
    tester,
  ) async {
    final snapshot = _FakeSnapshotStore(
      CatalogSnapshotMeta(version: 5, games: 100, bytes: 1100),
    );
    final overlay = _FakeOverlayStore(CatalogOverlay(version: 3));
    await tester.pumpWidget(
      await _app(
        repo: _SettingsRepo(),
        snapshotStore: snapshot,
        overlayStore: overlay,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('version 5'), findsWidgets);
    expect(find.text('Delete downloaded base'), findsOneWidget);

    final delete = find.text('Delete downloaded base');
    await tester.scrollUntilVisible(
      delete,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(delete);
    await tester.pumpAndSettle();
    expect(find.textContaining('Delete the downloaded base?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(snapshot.deleted, isFalse);

    await tester.tap(delete);
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(FilledButton, 'Delete downloaded base'),
    );
    await tester.pumpAndSettle();
    expect(snapshot.deleted, isTrue);
    expect(find.text('Downloaded base deleted.'), findsOneWidget);
    expect(find.text('Download now'), findsOneWidget);
  });

  testWidgets(
    'catalog check with snapshot opens base dialog and Later closes',
    (tester) async {
      final fake = _FakeCatalogUpdate(
        manifest: _manifest(version: 9, snapshot: _snapshot(version: 9)),
      );
      await tester.pumpWidget(
        await _app(
          repo: _SettingsRepo(),
          snapshotStore: _FakeSnapshotStore(),
          overlayStore: _FakeOverlayStore(),
          catalogFactory: () => fake,
        ),
      );
      await tester.pumpAndSettle();

      final check = find.text('Download now');
      await tester.scrollUntilVisible(
        check,
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(check);
      await _pumpDialog(tester);
      expect(find.text('Full catalog base'), findsWidgets);
      await tester.tap(find.text('Later'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
    },
  );

  testWidgets('catalog check handles unavailable, up-to-date and blocked', (
    tester,
  ) async {
    Future<void> run(
      _FakeCatalogUpdate fake, {
      CatalogSnapshotMeta? meta,
      required String snack,
    }) async {
      await tester.pumpWidget(
        await _app(
          repo: _SettingsRepo(),
          snapshotStore: _FakeSnapshotStore(meta),
          overlayStore: _FakeOverlayStore(CatalogOverlay(version: 5)),
          catalogFactory: () => fake,
        ),
      );
      await tester.pumpAndSettle();
      final label = meta == null ? 'Download now' : 'Check for updates';
      final button = find.text(label);
      await tester.scrollUntilVisible(
        button,
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.textContaining(snack), findsOneWidget);
      await _pumpSnackAway(tester);
    }

    await run(
      _FakeCatalogUpdate(manifest: _manifest(version: 5)),
      snack: 'not published yet',
    );

    await run(
      _FakeCatalogUpdate(manifest: _manifest(version: 5), plan: _plan()),
      meta: CatalogSnapshotMeta(version: 5, games: 1, bytes: 1),
      snack: 'already up to date',
    );

    await run(
      _FakeCatalogUpdate(
        manifest: _manifest(version: 5),
        plan: _plan(blocked: '9.0.0'),
      ),
      meta: CatalogSnapshotMeta(version: 5, games: 1, bytes: 1),
      snack: 'needs a newer app version',
    );
  });

  testWidgets('catalog update dialog cancel and apply paths', (tester) async {
    final migration = const ManifestMigration(
      version: 6,
      file: 'migrations/0006.json.br',
      bytes: 2048,
      sha256: '',
      added: 1,
      updated: 1,
      deleted: 0,
    );
    final fake = _FakeCatalogUpdate(
      manifest: _manifest(version: 6, migrations: [migration]),
      plan: _plan(from: 5, to: 6, migrations: [migration], bytes: 4096),
      updated: CatalogOverlay(version: 6),
    );
    await tester.pumpWidget(
      await _app(
        repo: _SettingsRepo(),
        snapshotStore: _FakeSnapshotStore(
          CatalogSnapshotMeta(version: 5, games: 1, bytes: 1),
        ),
        overlayStore: _FakeOverlayStore(CatalogOverlay(version: 5)),
        catalogFactory: () => fake,
      ),
    );
    await tester.pumpAndSettle();
    final check = find.text('Check for updates');
    await tester.scrollUntilVisible(
      check,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(check);
    await _pumpDialog(tester);
    expect(find.text('Catalog update available'), findsNothing);
    expect(find.text('Not now'), findsOneWidget);
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(fake.applied, 0);

    await tester.tap(check);
    await _pumpDialog(tester);
    await tester.tap(find.text('Update now'));
    await tester.pumpAndSettle();
    expect(fake.applied, 1);
    expect(find.textContaining('Catalog updated to version 6'), findsOneWidget);
  });

  testWidgets('catalog check failure shows honest error', (tester) async {
    final fake = _FakeCatalogUpdate(error: true);
    await tester.pumpWidget(
      await _app(
        repo: _SettingsRepo(),
        snapshotStore: _FakeSnapshotStore(),
        overlayStore: _FakeOverlayStore(),
        catalogFactory: () => fake,
      ),
    );
    await tester.pumpAndSettle();
    final check = find.text('Download now');
    await tester.scrollUntilVisible(
      check,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(check);
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not update the catalog'), findsOneWidget);
  });

  testWidgets('backup export success and failure', (tester) async {
    final backup = _FakeBackupService();
    await tester.pumpWidget(await _app(repo: _SettingsRepo(), backup: backup));
    await tester.pumpAndSettle();
    final export = find.text('Export JSON');
    await tester.scrollUntilVisible(
      export,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(export);
    await tester.pumpAndSettle();
    expect(backup.exports, 1);
    expect(find.text('Backup exported successfully!'), findsOneWidget);

    await _pumpSnackAway(tester);
    backup.exportError = true;
    await tester.tap(export);
    await tester.pumpAndSettle();
    expect(find.text('Error exporting backup'), findsOneWidget);
  });

  testWidgets('backup import approved refreshes providers', (tester) async {
    final backup = _FakeBackupService(askConfirm: true);
    await tester.pumpWidget(await _app(repo: _SettingsRepo(), backup: backup));
    await tester.pumpAndSettle();
    final import = find.text('Import JSON');
    await tester.scrollUntilVisible(
      import,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(import);
    await _pumpDialog(tester);
    expect(find.text('Replace all data?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Import JSON'));
    await tester.pumpAndSettle();
    expect(backup.imports, 1);
    expect(find.text('Backup imported successfully!'), findsOneWidget);
  });

  testWidgets('backup import cancelled, invalid, failed and exception', (
    tester,
  ) async {
    Future<void> openImport(
      _FakeBackupService backup, {
      bool approve = false,
    }) async {
      await tester.pumpWidget(
        await _app(repo: _SettingsRepo(), backup: backup),
      );
      await tester.pumpAndSettle();
      final import = find.text('Import JSON');
      await tester.scrollUntilVisible(
        import,
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(import);
      if (backup.askConfirm) {
        await _pumpDialog(tester);
        if (approve) {
          await tester.tap(find.widgetWithText(TextButton, 'Import JSON'));
        } else {
          await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
        }
        await tester.pumpAndSettle();
      } else {
        await tester.pumpAndSettle();
      }
    }

    await openImport(_FakeBackupService(askConfirm: true));
    expect(find.text('Import cancelled'), findsOneWidget);
    await _pumpSnackAway(tester);

    await openImport(
      _FakeBackupService(importResult: BackupImportResult.invalid),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.text('That file is not a valid BoardPocket backup.'),
      findsOneWidget,
    );
    await _pumpSnackAway(tester);

    await openImport(
      _FakeBackupService(importResult: BackupImportResult.failed),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Error importing backup'), findsOneWidget);
    await _pumpSnackAway(tester);

    await openImport(_FakeBackupService(importThrow: true));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Error importing backup'), findsOneWidget);
  });

  testWidgets('edit name dialog saves, submits, clears and shows failure', (
    tester,
  ) async {
    final repo = _SettingsRepo(userName: 'Ana');
    await tester.pumpWidget(await _app(repo: repo));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ana').first);
    await tester.pumpAndSettle();
    expect(find.text('Edit name'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Beto');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(repo.userName, 'Beto');

    await tester.tap(find.text('Beto').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Caio');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(repo.userName, 'Caio');

    await tester.tap(find.text('Caio').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Clear'));
    await tester.pumpAndSettle();
    expect(repo.userName, '');

    repo.failName = true;
    await tester.tap(find.text('User').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Duda');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Could not save. Please try again.'), findsWidgets);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
  });

  testWidgets('theme and language failure paths show save errors', (
    tester,
  ) async {
    final repo = _SettingsRepo(failTheme: true, failLanguage: true);
    await tester.pumpWidget(await _app(repo: repo));
    await tester.pumpAndSettle();
    final theme = find.text('Theme');
    await tester.scrollUntilVisible(
      theme,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(theme);
    await tester.pumpAndSettle();
    await tester.tap(find.text('System'));
    await tester.pumpAndSettle();
    expect(find.text('Could not save. Please try again.'), findsOneWidget);

    final language = find.text('Language');
    await tester.scrollUntilVisible(
      language,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    for (final option in ['English (US)', 'Portuguese', 'Spanish']) {
      await tester.tap(language);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text(option),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Could not save. Please try again.'), findsWidgets);
      await _pumpSnackAway(tester);
    }
  });

  testWidgets('language selection updates each locale', (tester) async {
    final repo = _SettingsRepo();
    await tester.pumpWidget(await _app(repo: repo));
    await tester.pumpAndSettle();
    final language = find.text('Language');
    await tester.scrollUntilVisible(
      language,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    for (final entry in {
      'English (US)': 'en',
      'Portuguese': 'pt',
      'Spanish': 'es',
    }.entries) {
      await tester.tap(language);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text(entry.key),
        ),
      );
      await tester.pumpAndSettle();
      expect(repo.language, entry.value);
    }
  });

  testWidgets('help, about version and privacy actions navigate', (
    tester,
  ) async {
    await tester.pumpWidget(await _app(repo: _SettingsRepo()));
    await tester.pumpAndSettle();

    final help = find.text('See the welcome tutorial again');
    await tester.scrollUntilVisible(
      help,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(help);
    await tester.pumpAndSettle();
    expect(find.text('Your collection, your plays'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    final version = find.text('Version');
    await tester.scrollUntilVisible(
      version,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(version);
    await tester.pumpAndSettle();
    expect(find.text('Build: 42'), findsOneWidget);

    final privacy = find.text('Privacy Policy');
    await tester.scrollUntilVisible(
      privacy,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(privacy);
    await tester.pumpAndSettle();
    expect(find.text('privacy-page'), findsOneWidget);
  });
}
