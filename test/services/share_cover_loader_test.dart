import 'dart:typed_data';

import 'package:boardpocket/data/models/game.dart';
import 'package:boardpocket/data/services/collection_share_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Game _game(String title, {String? imagePath, String? slug}) {
  final date = DateTime(2026, 12, 1);
  return Game(
    id: title,
    title: title,
    imagePath: imagePath,
    catalogSlug: slug,
    players: '2-4',
    time: '60 min',
    category: 'Family',
    createdAt: date,
    updatedAt: date,
  );
}

void main() {
  test('external cover bytes win over stored URL', () async {
    final requested = <String>[];
    final loader = ShareCoverLoader(
      client: MockClient((req) async {
        requested.add(req.url.toString());
        return http.Response.bytes([1, 2, 3], 200);
      }),
      resolveExternal: (slug, title) async => 'https://ext.example/c.jpg',
    );
    final bytes = await loader.load([
      _game('Catan', imagePath: 'https://cdn.example/micro.jpg'),
    ]);
    expect(bytes['Catan'], [1, 2, 3]);
    expect(requested, ['https://ext.example/c.jpg']);
  });

  test('falls back to stored URL, omits total failures', () async {
    final loader = ShareCoverLoader(
      client: MockClient((req) async {
        if (req.url.host == 'ext.example') return http.Response('', 404);
        if (req.url.host == 'cdn.example') {
          return http.Response.bytes([9], 200);
        }
        throw http.ClientException('offline');
      }),
      resolveExternal: (slug, title) async => 'https://ext.example/c.jpg',
    );
    final bytes = await loader.load([
      _game('Catan', imagePath: 'http://cdn.example/micro.jpg'),
      _game('Dixit', imagePath: 'https://down.example/x.jpg'),
      _game('Local', imagePath: '/data/cover.jpg'),
    ]);
    expect(bytes.keys, ['Catan']);
    expect(bytes['Catan'], Uint8List.fromList([9]));
  });

  test('data URI covers decode without network', () async {
    final loader = ShareCoverLoader(
      client: MockClient((_) async => http.Response('', 500)),
      resolveExternal: (slug, title) async => null,
    );
    final bytes = await loader.load([
      _game('Catan', imagePath: 'data:image/png;base64,AQID'),
    ]);
    expect(bytes['Catan'], [1, 2, 3]);
  });
}
