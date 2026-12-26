// Shared snapshot generation for tool/catalog_snapshot.dart and the
// threshold hook in tool/catalog_migration.dart.
//
// The snapshot is the downloadable full base (hybrid catalog): the
// APK bundles only index.json, and a fresh install downloads
// catalog/snapshot/games.json.br + index.json.br plus any migrations
// after the snapshot version. Regenerated at a threshold (every 20
// migrations), never per migration, so git history does not collect
// a ~5 MB binary per commit.
import 'dart:convert';
import 'dart:io';

import 'package:brotli/brotli.dart';

import '_sha256.dart';

/// Migrations allowed to accumulate after a snapshot before
/// `make catalog-migration` regenerates it.
const catalogSnapshotThreshold = 20;

const _gamesPath = 'assets/database/games.json';
const _indexPath = 'assets/database/index.json';
const _manifestPath = 'catalog/manifest.json';
const _snapshotDir = 'catalog/snapshot';

/// Compresses the current base + index into catalog/snapshot/ and
/// rewrites the manifest `snapshot` entry (version = current
/// catalog_version, games, bytes, SHA-256 per file). Verifies both
/// files round-trip byte for byte before reporting success.
/// Returns a human summary. Throws [StateError] on any mismatch,
/// leaving the manifest untouched in that case.
String generateCatalogSnapshot() {
  final gamesFile = File(_gamesPath);
  final indexFile = File(_indexPath);
  if (!gamesFile.existsSync() || !indexFile.existsSync()) {
    throw StateError(
      '$_gamesPath / $_indexPath not found; run from repo root '
      '(and `make catalog` first for the index).',
    );
  }
  final gamesRaw = gamesFile.readAsBytesSync();
  final indexRaw = indexFile.readAsBytesSync();
  final decoded = jsonDecode(utf8.decode(gamesRaw));
  if (decoded is! List) {
    throw StateError('games.json top level is not a list.');
  }
  // Quality 10, same as the former bundled base: ~5.3 MB, ~1 min
  // with the pure-Dart encoder; decode time in the app is identical.
  const encoder = BrotliEncoder(quality: 10);
  final gamesBr = encoder.convert(gamesRaw);
  final indexBr = encoder.convert(indexRaw);
  if (sha256Hex(brotli.decode(gamesBr)) != sha256Hex(gamesRaw) ||
      sha256Hex(brotli.decode(indexBr)) != sha256Hex(indexRaw)) {
    throw StateError('snapshot does not round-trip; nothing written.');
  }

  final manifestFile = File(_manifestPath);
  final manifest = manifestFile.existsSync()
      ? (jsonDecode(manifestFile.readAsStringSync()) as Map)
            .cast<String, dynamic>()
      : <String, dynamic>{
          'catalog_version': 0,
          'schema': 1,
          'migrations': <dynamic>[],
        };
  final version = (manifest['catalog_version'] as num?)?.toInt() ?? 0;

  Directory(_snapshotDir).createSync(recursive: true);
  File('$_snapshotDir/games.json.br').writeAsBytesSync(gamesBr, flush: true);
  File('$_snapshotDir/index.json.br').writeAsBytesSync(indexBr, flush: true);
  manifest['snapshot'] = {
    'version': version,
    'games': decoded.length,
    'full_base': {
      'file': 'snapshot/games.json.br',
      'bytes': gamesBr.length,
      'sha256': sha256Hex(gamesBr),
    },
    'index': {
      'file': 'snapshot/index.json.br',
      'bytes': indexBr.length,
      'sha256': sha256Hex(indexBr),
    },
  };
  manifestFile.writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert(manifest),
  );
  return 'snapshot v$version: ${decoded.length} games, '
      'games.json.br ${gamesBr.length} bytes, '
      'index.json.br ${indexBr.length} bytes '
      '(total ${gamesBr.length + indexBr.length}); '
      'manifest snapshot entry updated';
}
