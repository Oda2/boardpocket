// Tests for the tool/ base64 + catalog scripts' pure parts.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../tool/_sha256.dart';
import '../tool/base64_assets.dart';

void main() {
  group('sha256Hex', () {
    test('matches known vectors', () {
      expect(
        sha256Hex(utf8.encode('')),
        'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
      );
      expect(
        sha256Hex(utf8.encode('abc')),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );
      expect(
        sha256Hex(List<int>.filled(1000000, 0x61)),
        'cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0',
      );
    });
  });

  group('discoverB64Groups', () {
    late Directory tmp;
    setUp(() => tmp = Directory.systemTemp.createTempSync('b64test'));
    tearDown(() => tmp.deleteSync(recursive: true));

    test('groups split parts in order and decodes gzip payloads', () {
      final payload = utf8.encode('hello catalog');
      final encoded = base64Encode(gzip.encode(payload));
      final half = encoded.length ~/ 2;
      File('${tmp.path}/base.json.gz.b64.part02')
          .writeAsStringSync(encoded.substring(half));
      File('${tmp.path}/base.json.gz.b64.part01')
          .writeAsStringSync(encoded.substring(0, half));
      File('${tmp.path}/pic.webp.b64')
          .writeAsStringSync(base64Encode([1, 2, 3]));

      final groups = discoverB64Groups([tmp.path]);
      expect(groups, hasLength(2));
      final catalog = groups.firstWhere((g) => g.isGzip);
      expect(catalog.isSplit, isTrue);
      expect(catalog.decode(), payload);
      final pic = groups.firstWhere((g) => !g.isGzip);
      expect(pic.decode(), [1, 2, 3]);
    });

    test('missing roots are skipped', () {
      expect(discoverB64Groups(['${tmp.path}/nope']), isEmpty);
    });
  });
}
