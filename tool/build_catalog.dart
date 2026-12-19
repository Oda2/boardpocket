// Regenerates the bundled catalog assets from the full base.
//
// Usage (whenever assets/database/games.json is updated):
//   dart run tool/build_catalog.dart
//
// Outputs:
//   assets/database/index.json                  light search index
//   assets/database/games.json.gz.b64.partNN    full base, gzip +
//     base64 text split into ~800 KB parts (~9 MB total instead of
//     ~22 MB raw; base64 parts stay pushable through text-only
//     tooling with per-file size limits). Stale parts from a
//     previous, larger base are deleted, and the part list in
//     pubspec.yaml (between the catalog-parts markers) is rewritten.
//
// games.json itself stays in the repo as the source of truth but is
// NOT bundled (see pubspec.yaml assets).
import 'dart:convert';
import 'dart:io';

void main() {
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
  final gz = gzip.encode(utf8.encode(raw));
  final encoded = base64Encode(gz);

  const partSize = 800 * 1024;
  const partPrefix = 'assets/database/games.json.gz.b64.part';
  String partPath(int part) => '$partPrefix${part.toString().padLeft(2, '0')}';
  final partCount = (encoded.length + partSize - 1) ~/ partSize;
  for (var part = 1; part <= partCount; part++) {
    final start = (part - 1) * partSize;
    final end = start + partSize > encoded.length
        ? encoded.length
        : start + partSize;
    File(partPath(part)).writeAsStringSync(encoded.substring(start, end));
  }
  // Delete stale parts (and the old single-file asset) left over
  // from a previous, larger base.
  var deleted = 0;
  for (var part = partCount + 1; ; part++) {
    final stale = File(partPath(part));
    if (!stale.existsSync()) break;
    stale.deleteSync();
    deleted++;
  }
  final legacy = File('assets/database/games.json.gz.b64');
  if (legacy.existsSync()) {
    legacy.deleteSync();
    deleted++;
  }
  _updatePubspecParts([for (var i = 1; i <= partCount; i++) partPath(i)]);

  stdout.writeln(
    'games: ${index.length}\n'
    'index.json: ${indexFile.lengthSync()} bytes\n'
    'games.json.gz.b64: ${encoded.length} bytes in $partCount parts '
    'of <= $partSize (raw ${source.lengthSync()}, gzip ${gz.length})'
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

/// Rewrites the generated part list in pubspec.yaml between the
/// catalog-parts markers, so every part is bundled explicitly and
/// the raw games.json never is.
void _updatePubspecParts(List<String> parts) {
  final pubspec = File('pubspec.yaml');
  if (!pubspec.existsSync()) return;
  final lines = pubspec.readAsLinesSync();
  final begin = lines.indexWhere((l) => l.contains('BEGIN catalog parts'));
  final end = lines.indexWhere((l) => l.contains('END catalog parts'));
  if (begin < 0 || end <= begin) {
    stderr.writeln(
      'pubspec.yaml: catalog-parts markers not found; '
      'declare the parts manually:\n${parts.map((p) => '    - $p').join('\n')}',
    );
    return;
  }
  final updated = [
    ...lines.sublist(0, begin + 1),
    for (final part in parts) '    - $part',
    ...lines.sublist(end),
  ].join('\n');
  pubspec.writeAsStringSync('$updated\n');
}
