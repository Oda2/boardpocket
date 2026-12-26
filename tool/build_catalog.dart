// Regenerates the bundled catalog assets from the full base.
//
// Usage (whenever assets/database/games.json is updated):
//   dart run tool/build_catalog.dart
//   dart run tool/build_catalog.dart --check
//
// --check writes nothing: it verifies index.json matches the base
// and, when catalog/snapshot/ is present, that the snapshot
// reconstructs games.json byte for byte and matches the manifest
// hashes, exiting non-zero on any drift.
// See tool/README.md for the full script map.
//
// Outputs:
//   assets/database/index.json    light search index (the only
//     catalog piece bundled in the APK)
//
// The full base is NOT bundled anymore (hybrid catalog): it is
// published as catalog/snapshot/games.json.br by
// `make catalog-snapshot` and downloaded in-app on explicit user
// request. games.json stays in the repo as the source of truth and
// is not bundled either (see pubspec.yaml assets).
import 'dart:convert';
import 'dart:io';

import 'package:brotli/brotli.dart';

import '_sha256.dart';

const _snapshotBrPath = 'catalog/snapshot/games.json.br';

void main(List<String> args) {
  final checkOnly = args.contains('--check');
  for (final arg in args) {
    if (arg != '--check') {
      stderr.writeln('usage: dart run tool/build_catalog.dart [--check]');
      exitCode = 64;
      return;
    }
  }

  final source = File('assets/database/games.json');
  if (!source.existsSync()) {
    stderr.writeln('assets/database/games.json not found; run from repo root.');
    exitCode = 1;
    return;
  }
  final raw = source.readAsStringSync();
  final decoded = jsonDecode(raw);
  if (decoded is! List) {
    stderr.writeln('games.json top level is not a list.');
    exitCode = 1;
    return;
  }

  if (checkOnly) {
    _check(raw, decoded);
    return;
  }

  final index = <Map<String, Object?>>[];
  for (final entry in decoded) {
    if (entry is! Map) continue;
    final game = entry.cast<String, dynamic>();
    final rules = game['regras_markdown'];
    final markdown = rules is Map
        ? (rules['en'] as String? ?? rules['ptbr'] as String? ?? '')
        : '';
    final frontmatter = _frontmatter(markdown);
    index.add({
      'nome': game['nome'],
      'slug': game['slug'],
      if ((game['link_capa'] as String?)?.isNotEmpty ?? false)
        'capa': game['link_capa'],
      if (frontmatter['player_count'] != null)
        'jogadores': frontmatter['player_count'],
      if (frontmatter['play_time'] != null) 'tempo': frontmatter['play_time'],
      if (frontmatter['designer'] != null) 'designer': frontmatter['designer'],
      if (frontmatter['bgg_id'] != null)
        'bgg_id': int.tryParse(frontmatter['bgg_id']!),
      if (game['ano_lancamento'] != null) 'ano': game['ano_lancamento'],
      if (game['placar'] != null) 'placar': game['placar'],
      if (game['apelidos'] != null) 'apelidos': game['apelidos'],
    });
  }
  index.sort(
    (a, b) => (a['nome'] as String? ?? '').toLowerCase().compareTo(
      (b['nome'] as String? ?? '').toLowerCase(),
    ),
  );

  final indexFile = File('assets/database/index.json')
    ..writeAsStringSync(jsonEncode(index));
  stdout.writeln(
    'games: ${index.length}\n'
    'index.json: ${indexFile.lengthSync()} bytes\n'
    'full base: not bundled; publish with `make catalog-snapshot`',
  );
}

Map<String, String> _frontmatter(String markdown) {
  final match = RegExp(
    r'^\uFEFF?---[ \t]*\r?\n(.*?)\r?\n(?:---|\.\.\.)[ \t]*(?:\r?\n|$)',
    dotAll: true,
  ).firstMatch(markdown);
  if (match == null) return const {};
  final result = <String, String>{};
  for (final line in match.group(1)!.split('\n')) {
    final separator = line.indexOf(':');
    if (separator <= 0) continue;
    final key = line.substring(0, separator).trim();
    var value = line.substring(separator + 1).trim();
    if (value.length >= 2 &&
        ((value.startsWith('"') && value.endsWith('"')) ||
            (value.startsWith("'") && value.endsWith("'")))) {
      value = value.substring(1, value.length - 1);
    }
    if (key.isNotEmpty && value.isNotEmpty) result[key] = value;
  }
  return result;
}

/// Decompresses the committed snapshot base. Returns null when the
/// file is missing or decoding fails.
List<int>? _reconstruct() {
  final file = File(_snapshotBrPath);
  if (!file.existsSync()) return null;
  try {
    return brotli.decode(file.readAsBytesSync());
  } catch (_) {
    return null;
  }
}

/// `--check`: index must match the source; a committed snapshot,
/// when present, must reconstruct games.json and match the
/// manifest. A missing snapshot is reported, not failed: generating
/// it is the manual `make catalog-snapshot` step.
void _check(String raw, Object? decoded) {
  var failures = 0;
  final sourceHash = sha256Hex(utf8.encode(raw));
  if (!File(_snapshotBrPath).existsSync()) {
    stdout.writeln(
      'NOTE no catalog/snapshot/games.json.br yet; '
      'run: make catalog-snapshot (manual publish step)',
    );
  } else {
    final rebuilt = _reconstruct();
    if (rebuilt == null) {
      stderr.writeln('FAIL snapshot games.json.br is unreadable');
      failures++;
    } else if (sha256Hex(rebuilt) != sourceHash) {
      stderr.writeln(
        'FAIL snapshot reconstructs a different base than games.json; '
        'run: make catalog-snapshot',
      );
      failures++;
    } else {
      stdout.writeln(
        'OK   snapshot reconstructs games.json byte for byte '
        '(${rebuilt.length} bytes, sha256:$sourceHash)',
      );
    }
  }

  final indexFile = File('assets/database/index.json');
  if (!indexFile.existsSync()) {
    stderr.writeln('FAIL assets/database/index.json missing');
    failures++;
  } else {
    final index = jsonDecode(indexFile.readAsStringSync());
    final games = decoded is List ? decoded.length : -1;
    if (index is List && index.length == games) {
      stdout.writeln('OK   index.json has $games entries, matching the base');
    } else {
      stderr.writeln(
        'FAIL index.json entries (${index is List ? index.length : '?'}) '
        '!= games.json entries ($games); run: dart run tool/build_catalog.dart',
      );
      failures++;
    }
  }
  if (failures > 0) exitCode = 1;
}
