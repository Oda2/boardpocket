import 'dart:convert';

import 'package:boardpocket/data/services/external_cover_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<ExternalCoverService> serviceWith(
    Future<http.Response> Function(http.Request) handler,
  ) async {
    SharedPreferences.setMockInitialValues({});
    return ExternalCoverService(
      client: MockClient(handler),
      prefs: await SharedPreferences.getInstance(),
    );
  }

  test('accepts only an exact slug match and absolutizes the URL', () async {
    final service = await serviceWith((request) async {
      expect(request.url.queryParameters['q'], 'Catan');
      return http.Response(
        jsonEncode({
          'data': [
            {'slug': 'catan-junior', 'image': '/v1/media/covers/wrong.jpg'},
            {'slug': 'catan', 'image': '/v1/media/covers/right.jpg'},
          ],
        }),
        200,
      );
    });
    expect(
      await service.resolve('catan', 'Catan'),
      'https://api.theboardgamedb.com/v1/media/covers/right.jpg',
    );
  });

  test('misses and failures resolve to null and misses are cached', () async {
    var calls = 0;
    final service = await serviceWith((request) async {
      calls++;
      return http.Response(jsonEncode({'data': []}), 200);
    });
    expect(await service.resolve('nope', 'Nope'), isNull);
    // Second resolve of another slug still calls; cached miss is
    // per slug and served without a new request via a fresh service
    // sharing the same preferences.
    final prefs = await SharedPreferences.getInstance();
    final again = ExternalCoverService(
      client: MockClient((_) async => http.Response('{}', 500)),
      prefs: prefs,
    );
    expect(await again.resolve('nope', 'Nope'), isNull);
    expect(calls, 1);
  });

  test('cached hit returns without a request', () async {
    SharedPreferences.setMockInitialValues({
      'external_cover_catan':
          'https://api.theboardgamedb.com/v1/media/covers/right.jpg',
    });
    final service = ExternalCoverService(
      client: MockClient((_) async => http.Response('{}', 500)),
      prefs: await SharedPreferences.getInstance(),
    );
    expect(
      await service.resolve('catan', 'Catan'),
      'https://api.theboardgamedb.com/v1/media/covers/right.jpg',
    );
  });

  test('network exception resolves to null', () async {
    final service = await serviceWith(
      (_) async => throw http.ClientException('offline'),
    );
    expect(await service.resolve('catan', 'Catan'), isNull);
  });

  test('rate limit and empty input resolve to null', () async {
    final service = await serviceWith(
      (_) async => http.Response('{"error":"weekly_limit"}', 429),
    );
    expect(await service.resolve('catan', 'Catan'), isNull);
    expect(await service.resolve('', 'Catan'), isNull);
    expect(await service.resolve('catan', '  '), isNull);
  });
}
