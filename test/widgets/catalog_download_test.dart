import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'package:boardpocket/core/i18n/i18n.dart';
import 'package:boardpocket/data/catalog/catalog_service.dart';
import 'package:boardpocket/presentation/widgets/catalog_download.dart';

import '../helpers/test_app.dart';

class _FakeStore implements CatalogSnapshotStore {
  CatalogSnapshotMeta? stored;
  List<int>? full;
  List<int>? index;

  @override
  Future<CatalogSnapshotMeta?> meta() async => stored;
  @override
  Future<List<int>?> readFullBase() async => full;
  @override
  Future<List<int>?> readIndex() async => index;
  @override
  Future<void> save({
    required List<int> fullBase,
    required List<int> index,
    required CatalogSnapshotMeta meta,
  }) async {
    full = fullBase;
    this.index = index;
    stored = meta;
  }

  @override
  Future<void> delete() async {
    stored = null;
    full = null;
    index = null;
  }
}

class _FakeOverlayStore implements CatalogOverlayStore {
  CatalogOverlay overlay = CatalogOverlay();
  @override
  Future<CatalogOverlay> load() async => overlay.copy();
  @override
  Future<void> save(CatalogOverlay o) async => overlay = o.copy();
}

class _FakeDownloadService extends CatalogBaseDownloadService {
  _FakeDownloadService({this.error, this.result, this.delay = false})
    : super(
        client: MockClient((_) async => http.Response('', 500)),
        store: _FakeStore(),
        overlayStore: _FakeOverlayStore(),
      );

  final Object? error;
  final CatalogBaseDownloadResult? result;
  final bool delay;
  void Function(int received, int total)? progress;
  CatalogDownloadCancel? cancel;
  Completer<CatalogBaseDownloadResult>? pending;

  @override
  Future<CatalogBaseDownloadResult> download({
    void Function(int received, int total)? onProgress,
    CatalogDownloadCancel? cancel,
  }) async {
    progress = onProgress;
    this.cancel = cancel;
    if (delay) {
      final completer = Completer<CatalogBaseDownloadResult>();
      pending = completer;
      return completer.future;
    }
    if (error != null) throw error!;
    return result!;
  }
}

CatalogBaseDownloadResult _ok({bool migrationsFailed = false}) =>
    CatalogBaseDownloadResult(
      meta: CatalogSnapshotMeta(
        version: 2,
        games: 2,
        bytes: 100,
        downloadedAt: DateTime(2026),
      ),
      catalogVersion: 2,
      migrationsFailed: migrationsFailed,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CatalogBaseDownloadCard', () {
    testWidgets('shows progress, cancel and done callbacks', (tester) async {
      final service = _FakeDownloadService(result: _ok(), delay: true);
      CatalogBaseDownloadResult? done;
      await pumpTestApp(
        tester,
        Scaffold(
          body: CatalogBaseDownloadCard(
            service: service,
            onLater: () {},
            onDone: (value) => done = value,
          ),
        ),
      );
      await tester.tap(find.text('Download now'));
      await tester.pump();
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      service.progress!(50, 100);
      await tester.pump();
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      expect(service.cancel!.isCancelled, isTrue);
      service.pending!.complete(_ok());
      await tester.pumpAndSettle();
      expect(done, isNotNull);
      expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
      expect(find.text('Download now'), findsNothing);
    });

    testWidgets('shows migrations failed message after download', (
      tester,
    ) async {
      final l10n = AppLocalizations(const Locale('en'));
      await pumpTestApp(
        tester,
        Scaffold(
          body: CatalogBaseDownloadCard(
            service: _FakeDownloadService(result: _ok(migrationsFailed: true)),
          ),
        ),
      );
      await tester.tap(find.text('Download now'));
      await tester.pumpAndSettle();
      expect(find.text(l10n.catalogBaseMigrationsFailed), findsOneWidget);
    });

    testWidgets('maps every download failure to honest copy', (tester) async {
      final l10n = AppLocalizations(const Locale('en'));
      final cases = <(Object, String)>[
        (const CatalogDownloadCancelled(), l10n.catalogBaseCancelled),
        (
          CatalogUpdateException('no snapshot published'),
          l10n.catalogBaseUnavailable,
        ),
        (CatalogUpdateException('other'), l10n.catalogBaseFailed),
        (TimeoutException('slow'), l10n.catalogBaseTimeout),
        (Exception('SocketException'), l10n.catalogBaseNoConnection),
        (Exception('weird'), l10n.catalogBaseFailed),
      ];
      for (final (error, expected) in cases) {
        await pumpTestApp(
          tester,
          Scaffold(
            body: CatalogBaseDownloadCard(
              service: _FakeDownloadService(error: error),
            ),
          ),
        );
        await tester.tap(find.text('Download now'));
        await tester.pumpAndSettle();
        expect(find.text(expected), findsOneWidget);
      }
    });

    testWidgets('later button invokes callback', (tester) async {
      var later = false;
      await pumpTestApp(
        tester,
        Scaffold(
          body: CatalogBaseDownloadCard(
            service: _FakeDownloadService(result: _ok()),
            onLater: () => later = true,
          ),
        ),
      );
      await tester.tap(find.text('Later'));
      expect(later, isTrue);
    });
  });

  group('CatalogInviteBanner and dialog', () {
    testWidgets('banner opens dialog and reports successful download', (
      tester,
    ) async {
      final store = _FakeStore();
      final service = _FakeDownloadService(result: _ok(), delay: true);
      var downloaded = false;
      await pumpTestApp(
        tester,
        Scaffold(
          body: CatalogInviteBanner(
            snapshotStore: store,
            service: service,
            onDownloaded: () => downloaded = true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(FilledButton), findsOneWidget);
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.text('Download now'));
      await tester.pump();
      service.progress!(100, 100);
      await tester.pump();
      service.pending!.complete(_ok());
      await tester.pumpAndSettle();
      // Dismiss the dialog after success; the banner flips to hidden.
      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      expect(downloaded, isTrue);
      expect(find.byType(FilledButton), findsNothing);
    });

    testWidgets('dialog returns false when dismissed before download', (
      tester,
    ) async {
      bool? result;
      await pumpTestApp(
        tester,
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await showCatalogBaseDownloadDialog(
                  context,
                  service: _FakeDownloadService(result: _ok()),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Later'));
      await tester.pumpAndSettle();
      expect(result, isFalse);
    });
  });
}
