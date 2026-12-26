// Generates the downloadable catalog snapshot (make catalog-snapshot).
//
// Writes catalog/snapshot/games.json.br + index.json.br from
// assets/database/games.json + index.json and updates the `snapshot`
// entry in catalog/manifest.json (version, games, bytes, SHA-256).
// Commit all three files; merging to main publishes the base at
// raw.githubusercontent.com for the in-app manual download.
//
// Run this when: publishing the first snapshot, after crossing the
// 20-migration threshold (catalog_migration does it automatically),
// or whenever the base changed outside a migration. The ~5 MB
// binary is committed by hand on purpose: it is not generated in CI
// and never enters the APK bundle.
import 'dart:io';

import '_catalog_snapshot.dart';

void main() {
  try {
    stdout.writeln(generateCatalogSnapshot());
    stdout.writeln(
      'Commit: catalog/snapshot/games.json.br, '
      'catalog/snapshot/index.json.br, catalog/manifest.json',
    );
  } on StateError catch (e) {
    stderr.writeln('ERROR: ${e.message}');
    exitCode = 1;
  }
}
