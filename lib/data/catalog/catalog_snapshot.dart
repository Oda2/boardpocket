import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/platform_files.dart';
import 'catalog_migrations.dart';

/// Downloaded full catalog base (snapshot), the hybrid half of the
/// catalog: the APK bundles only the light index, and this base
/// (description + rules, ~5.4 MB with its index) arrives through an
/// explicit user tap — onboarding card, contextual invite, or
/// Settings → Catalog. Nothing here ever runs in background.
///
/// Native/desktop: snapshot files live in the app documents
/// directory (`catalog/games.json.br` + `catalog/index.json.br`),
/// promoted from staging names only after size + SHA-256 checks, with
/// the meta record written last as the commit point.
/// Web: there is no documents directory and browser storage is tight
/// for ~5.4 MB, so the base is kept in memory for the session only
/// (the browser HTTP cache makes re-download cheap); search/covers
/// keep working from the bundled index either way.

/// Approximate download size shown before the manifest is fetched
/// (the exact declared size comes from the manifest at download).
const catalogApproxBaseBytes = 5400000;

const _metaKey = 'catalog_snapshot_meta_v1';
const _maxSnapshotBytes = 32 * 1024 * 1024;

/// Local state of the full base, for Settings/onboarding copy.
enum CatalogBaseState {
  /// No snapshot on device: index-only (search/covers still work).
  notDownloaded,

  /// Snapshot present at the known catalog version.
  ready,

  /// Snapshot present, but the manifest knows a newer catalog.
  outdated,
}

/// What is downloaded on this device.
class CatalogSnapshotMeta {
  const CatalogSnapshotMeta({
    required this.version,
    required this.games,
    required this.bytes,
    this.downloadedAt,
  });

  /// Catalog version the snapshot represents.
  final int version;
  final int games;

  /// Total bytes on disk (full base + index, compressed).
  final int bytes;
  final DateTime? downloadedAt;

  Map<String, dynamic> toJson() => {
    'version': version,
    'games': games,
    'bytes': bytes,
    'downloaded_at': downloadedAt?.toIso8601String(),
  };

  static CatalogSnapshotMeta? fromJson(Map<String, dynamic> json) {
    final version = (json['version'] as num?)?.toInt();
    if (version == null) return null;
    return CatalogSnapshotMeta(
      version: version,
      games: (json['games'] as num?)?.toInt() ?? 0,
      bytes: (json['bytes'] as num?)?.toInt() ?? 0,
      downloadedAt: DateTime.tryParse(json['downloaded_at']?.toString() ?? ''),
    );
  }
}

/// Persistence for the downloaded snapshot. Injectable for tests.
abstract class CatalogSnapshotStore {
  Future<CatalogSnapshotMeta?> meta();
  Future<List<int>?> readFullBase();
  Future<List<int>?> readIndex();
  Future<void> save({
    required List<int> fullBase,
    required List<int> index,
    required CatalogSnapshotMeta meta,
  });
  Future<void> delete();
}

/// Real store: files under documents/catalog on native/desktop,
/// in-memory session cache on web.
class FileCatalogSnapshotStore implements CatalogSnapshotStore {
  FileCatalogSnapshotStore({Future<String> Function()? documentsDir})
    : _documentsDir =
          documentsDir ??
          (() async => (await getApplicationDocumentsDirectory()).path);

  final Future<String> Function() _documentsDir;

  // Web session cache (static so every CatalogService instance in
  // the session sees the same downloaded base).
  static List<int>? _webFullBase;
  static List<int>? _webIndex;
  static CatalogSnapshotMeta? _webMeta;

  Future<String> _path(String name) async =>
      p.join(await _documentsDir(), 'catalog', name);

  @override
  Future<CatalogSnapshotMeta?> meta() async {
    if (kIsWeb) return _webMeta;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_metaKey);
      if (raw == null || raw.isEmpty) return null;
      final meta = CatalogSnapshotMeta.fromJson(
        (jsonDecode(raw) as Map).cast<String, dynamic>(),
      );
      if (meta == null) return null;
      // Meta without its files (cleared storage) is not a base.
      if (!await platformFileExists(await _path('games.json.br'))) {
        return null;
      }
      return meta;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<int>?> readFullBase() async =>
      kIsWeb ? _webFullBase : readBytesFile(await _path('games.json.br'));

  @override
  Future<List<int>?> readIndex() async =>
      kIsWeb ? _webIndex : readBytesFile(await _path('index.json.br'));

  @override
  Future<void> save({
    required List<int> fullBase,
    required List<int> index,
    required CatalogSnapshotMeta meta,
  }) async {
    if (kIsWeb) {
      _webFullBase = fullBase;
      _webIndex = index;
      _webMeta = meta;
      return;
    }
    // Staging first, promote by rename, meta last = commit point.
    // A crash mid-save leaves either the old base or no meta, never
    // a half-written base presented as ready.
    final fullPath = await _path('games.json.br');
    final indexPath = await _path('index.json.br');
    await writeBytesFile('$fullPath.tmp', fullBase);
    await writeBytesFile('$indexPath.tmp', index);
    await renamePlatformFile('$fullPath.tmp', fullPath);
    await renamePlatformFile('$indexPath.tmp', indexPath);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_metaKey, jsonEncode(meta.toJson()));
  }

  @override
  Future<void> delete() async {
    if (kIsWeb) {
      _webFullBase = null;
      _webIndex = null;
      _webMeta = null;
      return;
    }
    await deletePlatformFile(await _path('games.json.br'));
    await deletePlatformFile(await _path('index.json.br'));
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_metaKey);
  }
}

/// Cooperative cancellation for a base download in flight.
class CatalogDownloadCancel {
  bool _cancelled = false;
  bool get isCancelled => _cancelled;
  void cancel() => _cancelled = true;
}

class CatalogDownloadCancelled implements Exception {
  const CatalogDownloadCancelled();
  @override
  String toString() => 'catalog download cancelled';
}

/// Outcome of a base download: the snapshot landed; migrations after
/// it may have applied, been blocked by app version, or failed
/// (base stays valid at the snapshot version either way).
class CatalogBaseDownloadResult {
  const CatalogBaseDownloadResult({
    required this.meta,
    required this.catalogVersion,
    this.blockedByAppVersion,
    this.migrationsFailed = false,
  });
  final CatalogSnapshotMeta meta;

  /// Effective catalog version after snapshot + migrations.
  final int catalogVersion;
  final String? blockedByAppVersion;
  final bool migrationsFailed;
}

/// Explicit, user-triggered snapshot download. Fetches the manifest,
/// streams both snapshot files with progress, verifies size +
/// SHA-256, promotes from staging, reconciles the migrations
/// overlay (snapshot >= local discards it; never regresses), then
/// applies any migrations after the snapshot.
class CatalogBaseDownloadService {
  CatalogBaseDownloadService({
    http.Client? client,
    CatalogSnapshotStore? store,
    CatalogOverlayStore? overlayStore,
    this.appVersion = '0.0.0',
    this.baseUrl = catalogBaseUrl,
    this.fallbackBaseUrls = const [catalogFallbackBaseUrl],
    this._onRenames,
  }) : _client = client ?? http.Client(),
       _store = store ?? FileCatalogSnapshotStore(),
       _overlayStore = overlayStore ?? SharedPrefsOverlayStore();

  final http.Client _client;
  final CatalogSnapshotStore _store;
  final CatalogOverlayStore _overlayStore;
  final String appVersion;
  final String baseUrl;
  final List<String> fallbackBaseUrls;
  final Future<void> Function(Map<String, String>)? _onRenames;

  CatalogUpdateService _updatesFor(String base) => CatalogUpdateService(
    client: _client,
    store: _overlayStore,
    appVersion: appVersion,
    baseUrl: base,
    fallbackBaseUrls: const [],
    onRenames: _onRenames,
  );

  Iterable<String> get _baseUrls sync* {
    yield baseUrl;
    for (final fallback in fallbackBaseUrls) {
      if (fallback.isNotEmpty && fallback != baseUrl) yield fallback;
    }
  }

  /// Manifest snapshot entry (declared size/version), or `null`
  /// when the repo publishes no snapshot yet. Downloads only the
  /// manifest; call from an explicit user action.
  Future<ManifestSnapshot?> checkSnapshot() async {
    // Same mirror fallback as the download: if raw is blocked, the
    // check must not fail before the mirror gets a chance.
    Object? lastError;
    StackTrace? lastStack;
    for (final base in _baseUrls) {
      try {
        return (await _updatesFor(base).fetchManifest()).snapshot;
      } catch (e, stack) {
        lastError = e;
        lastStack = stack;
      }
    }
    Error.throwWithStackTrace(lastError!, lastStack!);
  }

  Future<CatalogBaseDownloadResult> download({
    void Function(int received, int total)? onProgress,
    CatalogDownloadCancel? cancel,
  }) async {
    Object? lastError;
    StackTrace? lastStack;
    for (final base in _baseUrls) {
      if (cancel?.isCancelled ?? false) {
        throw const CatalogDownloadCancelled();
      }
      try {
        return await _downloadFrom(
          base,
          onProgress: onProgress,
          cancel: cancel,
        );
      } on CatalogDownloadCancelled {
        rethrow;
      } on CatalogUpdateException catch (e, stack) {
        // Honest repository states do not get retried on a mirror.
        if (e.message == 'no snapshot published' ||
            e.message.contains('older than downloaded base')) {
          rethrow;
        }
        lastError = e;
        lastStack = stack;
      } catch (e, stack) {
        lastError = e;
        lastStack = stack;
      }
    }
    Error.throwWithStackTrace(lastError!, lastStack!);
  }

  Future<CatalogBaseDownloadResult> _downloadFrom(
    String base, {
    void Function(int received, int total)? onProgress,
    CatalogDownloadCancel? cancel,
  }) async {
    final updates = _updatesFor(base);
    final manifest = await updates.fetchManifest();
    final snapshot = manifest.snapshot;
    if (snapshot == null) {
      throw CatalogUpdateException('no snapshot published');
    }
    final existing = await _store.meta();
    if (existing != null && existing.version > snapshot.version) {
      // Never regress to an older snapshot.
      throw CatalogUpdateException('snapshot older than downloaded base');
    }
    final total = snapshot.totalBytes;
    var received = 0;
    Future<List<int>> fetch(ManifestSnapshotFile file) async {
      final bytes = await _streamFile(
        '$base${file.file}',
        cancel: cancel,
        onChunk: (chunk) {
          received += chunk;
          // Clamp: a mirror retry restarts from zero (fresh
          // _downloadFrom), and declared totals can drift.
          onProgress?.call(received > total ? total : received, total);
        },
      );
      if (bytes.length > _maxSnapshotBytes ||
          (file.bytes > 0 && bytes.length != file.bytes)) {
        throw CatalogUpdateException('${file.file} size mismatch');
      }
      if (file.sha256.isNotEmpty && sha256Hex(bytes) != file.sha256) {
        throw CatalogUpdateException('${file.file} hash mismatch');
      }
      return bytes;
    }

    // Both files verified in staging (memory) before anything on
    // disk changes; cancel/failure leaves the previous state intact.
    final fullBase = await fetch(snapshot.fullBase);
    final index = await fetch(snapshot.index);
    final meta = CatalogSnapshotMeta(
      version: snapshot.version,
      games: snapshot.games,
      bytes: fullBase.length + index.length,
      downloadedAt: DateTime.now(),
    );
    await _store.save(fullBase: fullBase, index: index, meta: meta);

    // Reconcile overlay: snapshot at/after the local version makes
    // the overlay redundant (discard, version = snapshot); a local
    // overlay ahead of the snapshot is preserved untouched.
    final overlay = await _overlayStore.load();
    var effective = overlay.version;
    if (snapshot.version >= overlay.version) {
      effective = snapshot.version;
      await _overlayStore.save(
        CatalogOverlay(version: snapshot.version, updatedAt: DateTime.now()),
      );
    }

    // Migrations after the snapshot (usually none right after a
    // snapshot bump). Failure here does not undo the base.
    var blocked = null as String?;
    var migrationsFailed = false;
    try {
      final plan = updates.planFromManifest(manifest, effective);
      blocked = plan.blockedByAppVersion;
      if (plan.migrations.isNotEmpty) {
        effective = (await updates.applyUpdate(plan)).version;
      }
    } catch (_) {
      migrationsFailed = true;
    }
    return CatalogBaseDownloadResult(
      meta: meta,
      catalogVersion: effective,
      blockedByAppVersion: blocked,
      migrationsFailed: migrationsFailed,
    );
  }

  Future<List<int>> _streamFile(
    String url, {
    CatalogDownloadCancel? cancel,
    void Function(int chunkBytes)? onChunk,
  }) async {
    final request = http.Request('GET', Uri.parse(url));
    // Web's BrowserClient resolves send() only after the whole body
    // arrives, so a short header timeout killed slow-but-working
    // connections and looked like "no internet". Allow a long transfer.
    final response = await _client
        .send(request)
        .timeout(const Duration(minutes: 5));
    if (response.statusCode != 200) {
      throw CatalogUpdateException('$url HTTP ${response.statusCode}');
    }
    final bytes = <int>[];
    final completer = Completer<List<int>>();
    late final StreamSubscription<List<int>> subscription;
    subscription = response.stream.listen(
      (chunk) {
        if (cancel?.isCancelled ?? false) {
          subscription.cancel();
          if (!completer.isCompleted) {
            completer.completeError(const CatalogDownloadCancelled());
          }
          return;
        }
        bytes.addAll(chunk);
        if (bytes.length > _maxSnapshotBytes) {
          subscription.cancel();
          if (!completer.isCompleted) {
            completer.completeError(
              CatalogUpdateException('snapshot too large'),
            );
          }
          return;
        }
        onChunk?.call(chunk.length);
      },
      onError: (Object e) {
        if (!completer.isCompleted) completer.completeError(e);
      },
      onDone: () {
        if (cancel?.isCancelled ?? false) {
          if (!completer.isCompleted) {
            completer.completeError(const CatalogDownloadCancelled());
          }
        } else if (!completer.isCompleted) {
          completer.complete(bytes);
        }
      },
      cancelOnError: true,
    );
    return completer.future.timeout(const Duration(minutes: 15));
  }
}

/// Derives the Settings state from local meta + (optionally) the
/// manifest's catalog version, when a manual check fetched it.
CatalogBaseState catalogBaseState(
  CatalogSnapshotMeta? meta, {
  int? manifestCatalogVersion,
  int overlayVersion = 0,
}) {
  if (meta == null) return CatalogBaseState.notDownloaded;
  final local = meta.version > overlayVersion ? meta.version : overlayVersion;
  if (manifestCatalogVersion != null && manifestCatalogVersion > local) {
    return CatalogBaseState.outdated;
  }
  return CatalogBaseState.ready;
}
