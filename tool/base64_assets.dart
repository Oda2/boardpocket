// Organizes every base64 asset in the repo: illustrations, catalog
// parts and (when present) icon mirrors under tool/icon-b64/.
//
// Binary files cannot travel through the text-only tooling used to
// push this repo, so some assets ship as base64 text:
//   assets/illustrations/<name>.webp.b64        wrapped at 76 cols
//   assets/database/games.json.gz.b64.partNN     split, unwrapped
//   tool/icon-b64/**/*.png.b64                  icon mirror (PR #24)
//
// Usage (from the repo root):
//   dart run tool/base64_assets.dart list
//   dart run tool/base64_assets.dart verify
//   dart run tool/base64_assets.dart encode <file> [--wrap=76]
//   dart run tool/base64_assets.dart decode <file.b64|part01> [--out=<path>]
//
// `verify` decodes every group (parts concatenated in order, gzip
// undone for `.gz` groups), checks the payload is well-formed and
// prints size + SHA-256 so changes are auditable. Exit code is
// non-zero if anything fails to decode.
import 'dart:convert';
import 'dart:io';

import '_sha256.dart';

/// One logical base64 asset: a single `.b64` file, or the ordered
/// `.b64.partNN` files that concatenate into one payload.
class B64Group {
  B64Group(this.basePath, this.files);

  /// Path without the `.b64` / `.b64.partNN` suffix, e.g.
  /// `assets/database/games.json.gz`.
  final String basePath;

  /// Files in decode order.
  final List<File> files;

  bool get isGzip => basePath.endsWith('.gz');
  bool get isSplit => files.length > 1;

  /// Decoded payload, gunzipped when the group is `.gz`.
  List<int> decode() {
    final encoded = files
        .map((f) => f.readAsStringSync().replaceAll(RegExp(r'\s'), ''))
        .join();
    final bytes = base64Decode(encoded);
    return isGzip ? gzip.decode(bytes) : bytes;
  }
}

final _partPattern = RegExp(r'^(.*\.b64)\.part(\d+)$');

/// Finds every base64 group under [roots] (missing roots are skipped).
List<B64Group> discoverB64Groups(List<String> roots) {
  final singles = <String, File>{};
  final parts = <String, Map<int, File>>{};
  for (final root in roots) {
    final dir = Directory(root);
    if (!dir.existsSync()) continue;
    for (final entity in dir.listSync(recursive: true)) {
      if (entity is! File) continue;
      final path = entity.path.replaceAll(r'\', '/');
      final part = _partPattern.firstMatch(path);
      if (part != null) {
        final base = part.group(1)!.replaceAll(RegExp(r'\.b64$'), '');
        parts.putIfAbsent(base, () => {})[int.parse(part.group(2)!)] = entity;
      } else if (path.endsWith('.b64')) {
        singles[path.replaceAll(RegExp(r'\.b64$'), '')] = entity;
      }
    }
  }
  final groups = <B64Group>[
    for (final entry in singles.entries) B64Group(entry.key, [entry.value]),
    for (final entry in parts.entries)
      B64Group(entry.key, [
        for (final n in entry.value.keys.toList()..sort()) entry.value[n]!,
      ]),
  ]..sort((a, b) => a.basePath.compareTo(b.basePath));
  return groups;
}

const _roots = ['assets', 'tool/icon-b64'];

void main(List<String> args) {
  final command = args.isEmpty ? 'list' : args.first;
  switch (command) {
    case 'list':
      _list();
    case 'verify':
      _verify();
    case 'encode':
      _encode(args.skip(1).toList());
    case 'decode':
      _decode(args.skip(1).toList());
    default:
      stderr.writeln(
        'usage: dart run tool/base64_assets.dart '
        'list|verify|encode <file> [--wrap=N]|decode <file.b64> [--out=<path>]',
      );
      exitCode = 64;
  }
}

void _list() {
  final groups = discoverB64Groups(_roots);
  if (groups.isEmpty) {
    stdout.writeln('no base64 assets found under ${_roots.join(', ')}');
    return;
  }
  for (final group in groups) {
    final textBytes = group.files.fold<int>(
      0,
      (sum, f) => sum + f.lengthSync(),
    );
    stdout.writeln(
      '${group.basePath}  '
      '${group.isSplit ? '${group.files.length} parts, ' : ''}'
      '$textBytes text bytes',
    );
  }
  stdout.writeln('${groups.length} group(s)');
}

void _verify() {
  final groups = discoverB64Groups(_roots);
  var failures = 0;
  for (final group in groups) {
    try {
      final payload = group.decode();
      stdout.writeln(
        'OK   ${group.basePath}  ${payload.length} bytes  '
        'sha256:${sha256Hex(payload)}',
      );
    } catch (error) {
      failures++;
      stderr.writeln('FAIL ${group.basePath}: $error');
    }
  }
  stdout.writeln(
    '${groups.length - failures}/${groups.length} group(s) verified',
  );
  if (failures > 0) exitCode = 1;
}

void _encode(List<String> args) {
  final wrapArg = args.where((a) => a.startsWith('--wrap=')).firstOrNull;
  final wrap = wrapArg == null
      ? 76
      : int.tryParse(wrapArg.substring('--wrap='.length)) ?? 76;
  final paths = args.where((a) => !a.startsWith('--')).toList();
  if (paths.length != 1) {
    stderr.writeln('usage: encode <file> [--wrap=N]  (wrap=0: single line)');
    exitCode = 64;
    return;
  }
  final source = File(paths.single);
  if (!source.existsSync()) {
    stderr.writeln('${source.path} not found');
    exitCode = 1;
    return;
  }
  var encoded = base64Encode(source.readAsBytesSync());
  if (wrap > 0) {
    final lines = <String>[
      for (var i = 0; i < encoded.length; i += wrap)
        encoded.substring(
          i,
          i + wrap > encoded.length ? encoded.length : i + wrap,
        ),
    ];
    encoded = '${lines.join('\n')}\n';
  }
  final out = File('${source.path}.b64')..writeAsStringSync(encoded);
  stdout.writeln(
    '${source.path} (${source.lengthSync()} bytes) -> '
    '${out.path} (${out.lengthSync()} bytes)',
  );
}

void _decode(List<String> args) {
  final outArg = args.where((a) => a.startsWith('--out=')).firstOrNull;
  final paths = args.where((a) => !a.startsWith('--')).toList();
  if (paths.length != 1) {
    stderr.writeln('usage: decode <file.b64|file.b64.part01> [--out=<path>]');
    exitCode = 64;
    return;
  }
  final given = paths.single.replaceAll(r'\', '/');
  final base = given
      .replaceAll(RegExp(r'\.b64\.part\d+$'), '')
      .replaceAll(RegExp(r'\.b64$'), '');
  final group = discoverB64Groups(_roots)
      .where((g) => g.basePath == base)
      .firstOrNull;
  if (group == null) {
    stderr.writeln('no base64 group found for $base');
    exitCode = 1;
    return;
  }
  final payload = group.decode();
  final outPath =
      outArg?.substring('--out='.length) ??
      base.replaceAll(RegExp(r'\.gz$'), '');
  File(outPath).writeAsBytesSync(payload);
  stdout.writeln(
    '$base -> $outPath (${payload.length} bytes, '
    'sha256:${sha256Hex(payload)})',
  );
}
