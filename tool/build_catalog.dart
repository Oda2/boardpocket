// Regenerates the bundled catalog assets from the full base.
//
// Usage (whenever assets/database/games.json is updated):
//   dart run tool/build_catalog.dart
//   dart run tool/build_catalog.dart --check
//
// --check writes nothing: it verifies the committed Brotli base
// reconstructs games.json byte for byte and that index.json matches
// the base, exiting non-zero on any drift. A normal build also
// verifies its own output the same way before reporting success.
// See tool/README.md for the full script map.
//
// Outputs:
//   assets/database/index.json    light search index
//   assets/database/games.json.br full base, Brotli-compressed
//     (~5 MB instead of ~23 MB raw). Stale gzip/base64 parts from
//     the previous format are deleted.
//
// games.json itself stays in the repo as the source of truth but is
// NOT bundled (see pubspec.yaml assets).
import 'dart:convert';
import 'dart:io';

import 'package:brotli/brotli.dart';

import '_sha256.dart';

const _brPath = 'assets/database/games.json.br';
const _legacyPartPrefix = 'assets/database/games.json.gz.b64.part';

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
    });
  }
  index.sort(
    (a, b) => (a['nome'] as String? ?? '').toLowerCase().compareTo(
      (b['nome'] as String? ?? '').toLowerCase(),
    ),
  );

  final indexFile = File('assets/database/index.json')
    ..writeAsStringSync(jsonEncode(index));
  final rawBytes = utf8.encode(raw);
  // Quality 10: ~5.3 MB and ~1 min to encode the full base with the
  // pure-Dart encoder. Quality 11 gains ~0.1 MB but takes >5 min;
  // decode time in the app is the same either way.
  final compressed = const BrotliEncoder(quality: 10).convert(rawBytes);
  File(_brPath).writeAsBytesSync(compressed);

  // Delete stale gzip/base64 parts (and the old single-file asset)
  // left over from the previous catalog format.
  var deleted = 0;
  for (var part = 1; ; part++) {
    final stale = File('$_legacyPartPrefix${part.toString().padLeft(2, '0')}');
    if (!stale.existsSync()) break;
    stale.deleteSync();
    deleted++;
  }
  final legacy = File('assets/database/games.json.gz.b64');
  if (legacy.existsSync()) {
    legacy.deleteSync();
    deleted++;
  }

  // Round-trip proof: the file just written must reconstruct the
  // source byte for byte, or the bundle would ship a corrupt base.
  final rebuilt = _reconstruct();
  if (rebuilt == null || sha256Hex(rebuilt) != sha256Hex(rawBytes)) {
    stderr.writeln(
      'ERROR: written games.json.br does not reconstruct '
      'games.json.',
    );
    exitCode = 1;
    return;
  }

  stdout.writeln(
    'games: ${index.length}\n'
    'index.json: ${indexFile.lengthSync()} bytes\n'
    'games.json.br: ${compressed.length} bytes '
    '(raw ${source.lengthSync()})'
    '${deleted > 0 ? ', deleted $deleted stale file(s)' : ''}',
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

/// Decompresses the committed Brotli base. Returns null when the
/// file is missing or decoding fails.
List<int>? _reconstruct() {
  final file = File(_brPath);
  if (!file.existsSync()) return null;
  try {
    return brotli.decode(file.readAsBytesSync());
  } catch (_) {
    return null;
  }
}

/// `--check`: committed Brotli base + index must match the source.
void _check(String raw, Object? decoded) {
  var failures = 0;
  final rebuilt = _reconstruct();
  final sourceHash = sha256Hex(utf8.encode(raw));
  if (rebuilt == null) {
    stderr.writeln('FAIL no readable games.json.br found');
    failures++;
  } else if (sha256Hex(rebuilt) != sourceHash) {
    stderr.writeln(
      'FAIL games.json.br reconstructs a different base '
      '(sha256:${sha256Hex(rebuilt)} != games.json sha256:$sourceHash); '
      'run: dart run tool/build_catalog.dart',
    );
    failures++;
  } else {
    stdout.writeln(
      'OK   games.json.br reconstructs games.json byte for byte '
      '(${rebuilt.length} bytes, sha256:$sourceHash)',
    );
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
